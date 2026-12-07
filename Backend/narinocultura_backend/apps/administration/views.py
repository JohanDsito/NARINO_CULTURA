import logging
import secrets
from datetime import timedelta

from django.db import transaction
from django.db.models import Q, Sum
from django.shortcuts import get_object_or_404
from django.utils import timezone
from django.utils.dateparse import parse_datetime
from rest_framework import generics, status
from rest_framework.exceptions import APIException, ValidationError
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.administration.models import AuditLog
from apps.administration.serializers import (
    AdminCreateUserSerializer,
    AdminUserSerializer,
    ArtworkModerationSerializer,
    AuditLogSerializer,
)
from apps.artists.models import ArtistProfile
from apps.artworks.models import Artwork
from apps.auctions.models import Auction
from apps.events.models import Event
from apps.marketplace.models import Order
from apps.notifications.models import NotificationLog
from apps.payments.models import Transaction
from apps.users.models import UNPAID_AUCTION_WINS_LIMIT, User
from services import auditoria, datos_para_vender
from services.auction_service import AuctionService
from services.email_service import EmailService
from services.notification_service import NotificationService
from services.payment_service import PaymentService
from services.pilot_service import PilotService
from utils.pagination import DefaultPagination
from utils.permissions import IsAdmin

logger = logging.getLogger(__name__)


class AdminCreateUserAPIView(APIView):
    """List all users (GET) or create a user with any role (POST). Admin only."""

    permission_classes = [IsAdmin]

    def get(self, request):
        """Lista paginada de usuarios (#152: 20 por página, `?page=` y `?page_size=` hasta 100) con búsqueda
        (`?search=` en correo y nombre) y filtros `?role=`, `?is_active=`, `?is_verified=` y `?bids_blocked=`
        (true/false)."""
        users = User.objects.all().order_by("-created_at")
        params = request.query_params
        # Cada palabra debe aparecer en el correo, el nombre o el apellido: así "Ana Pérez" encuentra a Ana Pérez
        for word in params.get("search", "").split():
            users = users.filter(Q(email__icontains=word) | Q(first_name__icontains=word) | Q(last_name__icontains=word))
        if params.get("role"):
            users = users.filter(role=params["role"].upper())
        for flag in ("is_active", "is_verified"):
            value = params.get(flag, "").lower()
            if value in {"true", "false"}:
                users = users.filter(**{flag: value == "true"})
        # Pujas bloqueadas por subastas ganadas sin pagar (#508)
        blocked = params.get("bids_blocked", "").lower()
        if blocked in {"true", "false"}:
            limit = Q(unpaid_auction_wins__gte=UNPAID_AUCTION_WINS_LIMIT)
            users = users.filter(limit) if blocked == "true" else users.exclude(limit)
        paginator = DefaultPagination()
        page = paginator.paginate_queryset(users, request, view=self)
        serializer = AdminUserSerializer(page, many=True, context={"request": request})
        return paginator.get_paginated_response(serializer.data)

    def post(self, request):
        serializer = AdminCreateUserSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        data = serializer.validated_data

        temp_password = secrets.token_urlsafe(12)
        user = User.objects.create_user(
            email=data["email"],
            password=temp_password,
            first_name=data["first_name"],
            last_name=data["last_name"],
            role=data["role"],
            phone=data.get("phone", ""),
            is_verified=True,
        )
        auditoria.registrar(request.user, auditoria.Accion.USUARIO_CREADO, user, cambios={"role": [None, user.role]})

        full_name = f"{user.first_name} {user.last_name}".strip() or user.email
        result = EmailService.send_admin_created_account_email(
            user_email=user.email,
            user_name=full_name,
            temp_password=temp_password,
            role_display=user.get_role_display(),
        )
        if not result.ok:
            logger.warning(f"No se pudo enviar email de credenciales a {user.email}: {result.error_message}")

        return Response(
            {
                "id": str(user.id),
                "email": user.email,
                "first_name": user.first_name,
                "last_name": user.last_name,
                "role": user.role,
                "is_verified": user.is_verified,
            },
            status=status.HTTP_201_CREATED,
        )


class AdminEnableBidsAPIView(APIView):
    """POST: «Habilitar pujas» (#508). Reinicia el conteo de subastas ganadas sin pagar de la cuenta."""

    permission_classes = [IsAdmin]

    def post(self, request, pk):
        with transaction.atomic():
            user = AuctionService.enable_bids(user=get_object_or_404(User, pk=pk))
            auditoria.registrar(request.user, auditoria.Accion.PUJAS_HABILITADAS, user)
        return Response(AdminUserSerializer(user, context={"request": request}).data)


class AdminSafetyError(APIException):
    """400 con `detail` legible y `code` estable para las reglas de autoprotección del admin."""

    status_code = status.HTTP_400_BAD_REQUEST

    def __init__(self, detail, code):
        super().__init__({"detail": detail, "code": code})


class AdminUserDetailAPIView(generics.RetrieveUpdateDestroyAPIView):
    serializer_class = AdminUserSerializer
    permission_classes = [IsAdmin]
    queryset = User.objects.all()

    @staticmethod
    def _lock_active_admins():
        """Bloquea las filas de administradores activos y devuelve sus ids (evita carreras).

        Se bloquean siempre en orden de pk y antes que el usuario objetivo: así dos peticiones
        simultáneas toman los candados en el mismo orden y no se produce un deadlock en Postgres.
        """
        return set(
            User.objects.select_for_update()
            .filter(role=User.Role.ADMINISTRADOR, is_active=True)
            .order_by("pk")
            .values_list("pk", flat=True)
        )

    def _lock_target(self, pk):
        """Bloquea primero a los administradores activos y luego al usuario objetivo (fila fresca)."""
        admins = self._lock_active_admins()
        target = get_object_or_404(User.objects.select_for_update(), pk=pk)
        return target, admins

    def _check_safety(self, target, admins, new_role, new_active, deleting=False):
        """Impide que un admin se degrade, suspenda o elimine, y que no quede ningún admin activo."""
        is_self = target.pk == self.request.user.pk
        if is_self and deleting:
            raise AdminSafetyError("No puedes eliminar tu propia cuenta.", "admin_self_change")
        if is_self and (new_role != User.Role.ADMINISTRADOR or not new_active):
            raise AdminSafetyError(
                "No puedes quitarte el rol de administrador ni suspender tu propia cuenta.", "admin_self_change"
            )
        stays_admin = not deleting and new_role == User.Role.ADMINISTRADOR and new_active
        if target.pk in admins and not stays_admin and len(admins) <= 1:
            raise AdminSafetyError("Debe quedar al menos un administrador activo.", "last_admin")

    def perform_update(self, serializer):
        with transaction.atomic():
            target, admins = self._lock_target(serializer.instance.pk)
            data = serializer.validated_data
            nuevo_rol = data.get("role", target.role)
            self._check_safety(target, admins, nuevo_rol, data.get("is_active", target.is_active))
            # Guarda sobre la fila bloqueada: la instancia de get_object() puede estar desactualizada
            serializer.instance = target
            # Quien deja de ser administrador pierde también el acceso al panel de Django
            permisos = {} if nuevo_rol == User.Role.ADMINISTRADOR else {"is_staff": False, "is_superuser": False}
            # Con la fila bloqueada: dos suspensiones a la vez mandan un solo correo
            suspende = serializer.suspende(data)
            razon = data.pop("suspension_reason")
            antes = {campo: getattr(target, campo) for campo in data}
            serializer.save(**permisos)
            # HU-07: los cambios de rol, de estado y de datos quedan en el registro de auditoría
            cambios = auditoria.cambios(antes, {campo: getattr(target, campo) for campo in antes})
            if cambios:
                auditoria.registrar(
                    self.request.user, auditoria.Accion.USUARIO_EDITADO, target, cambios=cambios,
                    detalle=razon if suspende else "",
                )
            if suspende:
                # V-0037 (G): por correo, porque la persona ya no puede entrar a ver la bandeja
                NotificationService.send(
                    "CUENTA_SUSPENDIDA",
                    {"user_email": target.email, "user_name": target.first_name, "reason": razon},
                    user=target,
                )

    def perform_destroy(self, instance):
        with transaction.atomic():
            target, admins = self._lock_target(instance.pk)
            self._check_safety(target, admins, target.role, target.is_active, deleting=True)
            auditoria.registrar(self.request.user, auditoria.Accion.USUARIO_ELIMINADO, target,
                                cambios={"role": [target.role, None]})
            target.delete()



class SellersMissingDataAPIView(APIView):
    """GET /admin/sellers/missing-data/ (V-0037): los artistas con obras a la venta o en subasta a los que les faltan
    los datos de pago o los envíos. Sus compradores no pueden pagarles hasta que los completen."""

    permission_classes = [IsAdmin]

    def get(self, request):
        return Response([
            {
                "artist_id": str(p.id),
                "slug": p.slug,
                "artistic_name": p.artistic_name,
                "email": p.user.email,
                "for_sale_count": p.for_sale,
                "missing": list(p.faltan),
            }
            for p in datos_para_vender.vendedores_sin_datos()
        ])


class PendingArtworksAPIView(generics.ListAPIView):
    permission_classes = [IsAdmin]

    def get_queryset(self):
        return Artwork.objects.select_related("artist", "artist__user", "category").filter(status=Artwork.Status.INACTIVA).exclude(
            id__in=_reserved_artworks().values("id")
        )

    def list(self, request, *args, **kwargs):
        qs = self.get_queryset()
        data = [
            {
                "id": str(a.id),
                "title": a.title,
                "artist_slug": a.artist.slug,
                "price": str(a.price),
                "created_at": a.created_at,
            }
            for a in qs
        ]
        return Response(data)


# Transiciones que permite la moderación (estado actual, estado nuevo)
MODERATION_TRANSITIONS = {
    (Artwork.Status.INACTIVA, Artwork.Status.DISPONIBLE),
    (Artwork.Status.DISPONIBLE, Artwork.Status.INACTIVA),
}


def _reserved_artworks():
    """Obras con una orden PENDIENTE (compra directa o subasta ganada sin pagar): su INACTIVA es una reserva."""
    return Artwork.objects.filter(orderitem__order__status=Order.Status.PENDIENTE)


def _is_reserved(artwork) -> bool:
    return _reserved_artworks().filter(pk=artwork.pk).exists()


class ModerateArtworkAPIView(APIView):
    permission_classes = [IsAdmin]

    def patch(self, request, pk=None):
        serializer = ArtworkModerationSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        new_status = serializer.validated_data["status"]
        with transaction.atomic():
            artwork = Artwork.objects.select_for_update().select_related("artist").filter(id=pk).first()
            if not artwork:
                return Response({"detail": "Obra no encontrada."}, status=404)
            # INACTIVA también significa "reservada en una orden por pagar": no se publica mientras dure la reserva
            if artwork.status == Artwork.Status.INACTIVA and _is_reserved(artwork):
                return Response(
                    {"detail": "La obra está reservada en una orden por pagar."}, status=status.HTTP_409_CONFLICT
                )
            if (artwork.status, new_status) == (Artwork.Status.INACTIVA, Artwork.Status.INACTIVA):
                # Rechazo: la obra sigue inactiva y el artista se entera, con el motivo
                auditoria.registrar(request.user, auditoria.Accion.OBRA_RECHAZADA, artwork,
                                    detalle=serializer.validated_data.get("reason", ""))
                NotificationService.send(
                    "ARTWORK_REJECTED",
                    {"artwork_id": str(artwork.id), "reason": serializer.validated_data.get("reason", "")},
                    user=request.user,
                )
                return Response({"detail": "Obra moderada correctamente."})
            # Solo se alterna entre INACTIVA y DISPONIBLE: una obra vendida o en subasta no se puede "volver disponible"
            if (artwork.status, new_status) not in MODERATION_TRANSITIONS:
                return Response(
                    {"detail": f"No se puede pasar una obra de {artwork.get_status_display()} a "
                               f"{Artwork.Status(new_status).label}. La moderación solo alterna entre Inactiva y Disponible."},
                    status=status.HTTP_400_BAD_REQUEST,
                )
            # V-0037: una obra a la venta de un artista sin datos de pago o sin envíos no se podría comprar
            faltan = (
                datos_para_vender.faltantes(artwork.artist, de_prueba=artwork.is_pilot_test)
                if new_status == Artwork.Status.DISPONIBLE else ()
            )
            if faltan:
                raise datos_para_vender.FaltanDatosParaVender(
                    faltan,
                    detail=f"{artwork.artist.artistic_name} aún no completa {datos_para_vender.texto_para_el_admin(faltan)}: "
                           "su obra no se puede publicar a la venta. Ya le avisamos qué le falta.",
                    status_code=status.HTTP_409_CONFLICT,
                )
            auditoria.registrar(
                request.user,
                auditoria.Accion.OBRA_APROBADA if new_status == Artwork.Status.DISPONIBLE else auditoria.Accion.OBRA_RETIRADA,
                artwork, cambios={"status": [artwork.status, new_status]},
                detalle=serializer.validated_data.get("reason", ""),
            )
            artwork.status = new_status
            artwork.save(update_fields=["status", "updated_at"])
            if new_status == Artwork.Status.DISPONIBLE:
                NotificationService.send(
                    "ARTWORK_APPROVED",
                    {"artwork_id": str(artwork.id), "artwork_title": artwork.title},
                    user=request.user,
                )
        return Response({"detail": "Obra moderada correctamente."})

    post = patch

    def delete(self, request, pk=None):
        artwork = Artwork.objects.filter(id=pk).first()
        if not artwork:
            return Response({"detail": "Obra no encontrada."}, status=404)
        # Con su propio savepoint: si un pago en curso lo impide (409), la transacción de fuera sigue utilizable
        # y el registro de auditoría se deshace con el borrado
        with transaction.atomic():
            auditoria.registrar(request.user, auditoria.Accion.OBRA_ELIMINADA, artwork)
            artwork.delete()
        return Response(status=204)


class AdminTransactionsAPIView(generics.ListAPIView):
    """Todas las transacciones, la más reciente primero. `?status=` filtra por estado; `?status=POR_DEVOLVER` junta los
    cobros que hay que devolver al comprador (monto distinto y sin pedido por pagar)."""

    serializer_class = None
    permission_classes = [IsAdmin]
    POR_DEVOLVER = "POR_DEVOLVER"

    def list(self, request, *args, **kwargs):
        qs = Transaction.objects.select_related("order", "order__buyer", "refunded_by").order_by("-created_at")
        estado = request.query_params.get("status", "")
        if estado == self.POR_DEVOLVER:
            qs = qs.filter(status__in=[Transaction.Status.MONTO_DISTINTO, Transaction.Status.POR_REEMBOLSAR])
        elif estado:
            if estado not in Transaction.Status.values:
                raise ValidationError({"status": "Estado de transacción desconocido."})
            qs = qs.filter(status=estado)
        return Response([_transaccion_admin(t) for t in qs])


def _transaccion_admin(t):
    return {
        "id": str(t.id),
        "order_id": str(t.order_id),
        "buyer_email": t.order.buyer_email,
        "amount": str(t.amount),
        "currency": t.currency,
        "status": t.status,
        "total_amount": str(t.order.total_amount),
        "order_type": t.order.order_type,
        "order_status": t.order.status,
        "wompi_transaction_id": t.wompi_transaction_id,
        "refund_reason": t.refund_reason,
        "refund_reference": t.refund_reference,
        "refunded_at": t.refunded_at,
        "refunded_by": t.refunded_by.email if t.refunded_by else "",
        "created_at": t.created_at,
    }


class AdminTransactionRefundAPIView(APIView):
    """POST: la administración ya devolvió un cobro que no pagó el pedido (monto distinto o sin pedido por pagar) y lo
    registra con la referencia del reembolso. Solo esos cobros: el reembolso de un pedido pagado lo avisa Wompi."""

    permission_classes = [IsAdmin]

    @transaction.atomic
    def post(self, request, pk=None):
        tx = Transaction.objects.select_for_update().select_related("order", "order__buyer", "refunded_by")
        tx = get_object_or_404(tx, id=pk)
        reference = str(request.data.get("reference") or "").strip()
        if not reference:
            raise ValidationError({"reference": "Escribe la referencia del reembolso."})
        if len(reference) > 120:
            raise ValidationError({"reference": "La referencia no puede pasar de 120 caracteres."})
        if tx.status not in (Transaction.Status.MONTO_DISTINTO, Transaction.Status.POR_REEMBOLSAR):
            return Response({"detail": "Este cobro no está por devolver."}, status=status.HTTP_409_CONFLICT)
        antes = tx.status
        PaymentService.mark_refunded(tx=tx, reference=reference, admin=request.user)
        auditoria.registrar(request.user, auditoria.Accion.COBRO_REEMBOLSADO, tx,
                            cambios={"status": [antes, tx.status]}, detalle=reference)
        return Response(_transaccion_admin(tx))


class AdminAuditLogAPIView(generics.ListAPIView):
    """GET: el registro de auditoría (HU-07, HU-31, HU-42), lo más reciente primero. Filtros: `?action=`,
    `?target_type=` (cuenta, obra, subasta, evento, reclamo, cobro, pago a artista) y `?target_id=`. Solo se lee."""

    permission_classes = [IsAdmin]
    serializer_class = AuditLogSerializer
    pagination_class = DefaultPagination

    def get_queryset(self):
        qs = AuditLog.objects.all()
        params = self.request.query_params
        accion = params.get("action", "")
        if accion:
            if accion not in AuditLog.Action.values:
                raise ValidationError({"action": "Esa acción no existe."})
            qs = qs.filter(action=accion)
        for campo in ("target_type", "target_id"):
            if params.get(campo):
                qs = qs.filter(**{campo: params[campo]})
        return qs


class AdminNotificationLogAPIView(generics.ListAPIView):
    permission_classes = [IsAdmin]

    def list(self, request, *args, **kwargs):
        qs = NotificationLog.objects.select_related("user").order_by("-sent_at")
        data = [
            {
                "id": str(n.id),
                "notification_type": n.notification_type,
                "status": n.status,
                "user_email": n.user.email if n.user_id else None,
                "sent_at": n.sent_at,
            }
            for n in qs
        ]
        return Response(data)


class AdminMetricsAPIView(APIView):
    permission_classes = [IsAdmin]

    def get(self, request):
        since = timezone.now() - timedelta(days=30)
        users_total = User.objects.count()
        # Las obras y las compras de prueba del piloto (V-0036) no cuentan
        artworks_total = Artwork.objects.reales().count()
        transacciones = Transaction.objects.filter(order__is_pilot_test=False)
        transactions_total = transacciones.count()
        revenue_last_30_days = (
            transacciones.filter(status=Transaction.Status.APROBADO, created_at__gte=since)
            .aggregate(total=Sum("amount"))["total"]
            or 0
        )
        return Response(
            {
                # Campos que consume el dashboard del frontend
                "total_users": users_total,
                "total_artworks": artworks_total,
                "total_transactions": transactions_total,
                "new_users_last_30_days": User.objects.filter(created_at__gte=since).count(),
                "revenue_last_30_days": str(revenue_last_30_days),
                # Campos originales (se mantienen por compatibilidad con Postman/clientes existentes)
                "users": users_total,
                "artists": User.objects.filter(role=User.Role.ARTISTA).count(),
                "artworks_total": artworks_total,
                # Las mismas de la cola de moderación: una INACTIVA reservada en una orden por pagar no está pendiente
                "artworks_pending": Artwork.objects.reales()
                .filter(status=Artwork.Status.INACTIVA)
                .exclude(id__in=_reserved_artworks().values("id"))
                .count(),
                "orders_total": Order.objects.filter(is_pilot_test=False).count(),
                "transactions_total": transactions_total,
                "auctions_active": Auction.objects.filter(status=Auction.Status.ACTIVA).count(),
                "events_total": Event.objects.count(),
                "events_published": Event.objects.filter(is_published=True).count(),
            }
        )



OBRA_RESERVADA = "La obra está reservada en una orden por pagar: espera a que se pague o venza."
OBRA_CON_PUJAS = "La obra está en una subasta activa con pujas: no se puede cambiar."


class PilotTestArtworkAPIView(APIView):
    """Marca o desmarca una obra de prueba del piloto (V-0036). No se cambia mientras la reserva una orden por pagar
    (la orden ya quedó marcada como de prueba o como real) ni si su subasta activa ya tiene pujas."""

    permission_classes = [IsAdmin]

    def patch(self, request, pk=None):
        valor = request.data.get("is_pilot_test")
        if not isinstance(valor, bool):
            return Response({"is_pilot_test": "Indica si es una obra de prueba del piloto."}, status=400)
        with transaction.atomic():
            artwork = Artwork.objects.select_for_update().filter(id=pk).first()
            if not artwork:
                return Response({"detail": "Obra no encontrada."}, status=404)
            if _is_reserved(artwork):
                return Response({"detail": OBRA_RESERVADA}, status=status.HTTP_409_CONFLICT)
            if Auction.objects.filter(artwork=artwork, status=Auction.Status.ACTIVA, bids__isnull=False).exists():
                return Response({"detail": OBRA_CON_PUJAS}, status=status.HTTP_409_CONFLICT)
            artwork.is_pilot_test = valor
            artwork.save(update_fields=["is_pilot_test", "updated_at"])
        return Response({"id": str(artwork.id), "is_pilot_test": artwork.is_pilot_test})


class ArtistEndorsementAPIView(APIView):
    """RF43: el administrador marca o quita el respaldo de Corpocarnaval de un perfil de artista.

    PUT {"endorsed": true|false} → el perfil, con is_endorsed y endorsed_at."""

    permission_classes = [IsAdmin]

    def put(self, request, slug=None):
        endorsed = request.data.get("endorsed")
        if not isinstance(endorsed, bool):
            return Response({"endorsed": ["Indica true o false."]}, status=status.HTTP_400_BAD_REQUEST)
        profile = get_object_or_404(ArtistProfile, slug=slug)
        if profile.is_endorsed != endorsed:
            profile.is_endorsed = endorsed
            profile.endorsed_at = timezone.now() if endorsed else None
            # save() y no update(): invalida la caché del directorio (register_list_cache_invalidation). Sin
            # updated_at, que mide la actividad del artista para sus recordatorios (RF40)
            profile.save(update_fields=["is_endorsed", "endorsed_at"])
        return Response({"slug": profile.slug, "is_endorsed": profile.is_endorsed, "endorsed_at": profile.endorsed_at})


class AdminPilotEvidenceAPIView(APIView):
    """Consola de monitoreo de la prueba piloto: si la cuenta del participante cumplió el criterio de cada tarea
    (T1 a T7) y a qué hora. `email` es el de su cuenta; `since` (ISO 8601), el inicio de la sesión."""

    permission_classes = [IsAdmin]

    def get(self, request):
        email = request.query_params.get("email", "").strip()
        if not email:
            raise ValidationError({"email": "Escribe el correo de la cuenta del participante."})
        since = None
        if request.query_params.get("since"):
            since = parse_datetime(request.query_params["since"])
            if since is None:
                raise ValidationError({"since": "Usa una fecha y hora ISO 8601, como 2026-12-02T09:30:00-05:00."})
        return Response(PilotService.evidence_for(email=email, since=since))
