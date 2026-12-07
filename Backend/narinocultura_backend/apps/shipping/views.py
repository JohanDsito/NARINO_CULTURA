from django.db import transaction
from django.utils.decorators import method_decorator
from django.views.decorators.cache import cache_control
from rest_framework import generics
from rest_framework.exceptions import NotFound, ValidationError
from rest_framework.permissions import AllowAny
from rest_framework.response import Response
from rest_framework.throttling import ScopedRateThrottle, UserRateThrottle
from rest_framework.views import APIView

from apps.artists.models import ArtistProfile
from apps.shipping import divipola
from apps.shipping.models import Address, Claim, Shipment, ShippingSettings
from apps.shipping.serializers import (
    AddressSerializer,
    AdminClaimDetailSerializer,
    AdminClaimSerializer,
    ArtistResponseSerializer,
    DeliveryCodeSerializer,
    MarkShippedSerializer,
    OpenClaimSerializer,
    RefundAccountSerializer,
    RegisterRefundSerializer,
    ResolveClaimSerializer,
    ReturnAddressSerializer,
    SellerShipmentSerializer,
    ShipmentSerializer,
    ShippingSettingsSerializer,
)
from services import aceptacion_legal, auditoria, reclamo_service, shipment_service
from utils.permissions import IsAdmin, IsArtist, NotAdmin


@method_decorator(cache_control(public=True, max_age=86400), name="get")
class DivipolaAPIView(APIView):
    """GET /shipping/divipola/: departamentos y municipios (DANE), ordenados por nombre para los selectores."""

    permission_classes = [AllowAny]
    authentication_classes = []

    def get(self, request):
        datos = divipola.datos()
        departamentos = [
            {
                "code": d["codigo"],
                "name": d["nombre"],
                "municipalities": [
                    {"code": m["codigo"], "name": m["nombre"]} for m in sorted(d["municipios"], key=lambda m: m["nombre"])
                ],
            }
            for d in sorted(datos["departamentos"], key=lambda d: d["nombre"])
        ]
        return Response({"source": datos["fuente"], "updated": datos["actualizado"], "departments": departamentos})


class MyShippingSettingsAPIView(APIView):
    """«Envíos» del artista autenticado (V-0037). Si aún no los configura, 404; otro rol, 403."""

    permission_classes = [IsArtist]

    def _artist(self, request):
        artist = ArtistProfile.objects.filter(user=request.user).first()
        if artist is None:
            raise NotFound("No tienes perfil de artista.")
        return artist

    def get(self, request):
        config = ShippingSettings.objects.filter(artist=self._artist(request)).first()
        if config is None:
            raise NotFound("Aún no configuras tus envíos.")
        return Response(ShippingSettingsSerializer(config).data)

    def put(self, request):
        artist = self._artist(request)
        serializer = ShippingSettingsSerializer(ShippingSettings.objects.filter(artist=artist).first(), data=request.data)
        serializer.is_valid(raise_exception=True)
        serializer.save(artist=artist)
        return Response(serializer.data)


def _quitar_predeterminada(user, salvo=None) -> None:
    """Desmarca la predeterminada actual antes de guardar otra: solo puede haber una (restricción de la tabla)."""
    Address.objects.filter(user=user, is_default=True).exclude(id=salvo).update(is_default=False)


MAX_DIRECCIONES = 10


class AddressListAPIView(generics.ListCreateAPIView):
    """«Mis direcciones»: la primera queda como predeterminada."""

    permission_classes = [NotAdmin]
    serializer_class = AddressSerializer
    pagination_class = None

    def get_queryset(self):
        return Address.objects.filter(user=self.request.user)

    @transaction.atomic
    def perform_create(self, serializer):
        user = self.request.user
        if Address.objects.filter(user=user).count() >= MAX_DIRECCIONES:
            raise ValidationError(
                {"detail": f"Puedes guardar hasta {MAX_DIRECCIONES} direcciones. Borra una que ya no uses para agregar otra."}
            )
        predeterminada = not Address.objects.filter(user=user).exists() or serializer.validated_data.get("is_default", False)
        if predeterminada:
            _quitar_predeterminada(user)
        serializer.save(user=user, is_default=predeterminada)


class AddressDetailAPIView(generics.RetrieveUpdateDestroyAPIView):
    permission_classes = [NotAdmin]
    serializer_class = AddressSerializer

    def get_queryset(self):
        return Address.objects.filter(user=self.request.user)

    @transaction.atomic
    def perform_update(self, serializer):
        antes = serializer.instance.is_default
        if antes and serializer.validated_data.get("is_default") is False:
            # Siempre hay una predeterminada mientras haya direcciones: se cambia eligiendo otra
            serializer.validated_data["is_default"] = True
        if serializer.validated_data.get("is_default") and not antes:
            _quitar_predeterminada(serializer.instance.user, salvo=serializer.instance.id)
        serializer.save()

    @transaction.atomic
    def perform_destroy(self, instance):
        era_predeterminada = instance.is_default
        user = instance.user
        instance.delete()
        siguiente = Address.objects.filter(user=user).first() if era_predeterminada else None
        if siguiente is not None:
            siguiente.is_default = True
            siguiente.save(update_fields=["is_default", "updated_at"])


class _ShipmentActionAPIView(APIView):
    """Un paso del envío: el servicio decide si se puede; un estado que no lo permite responde 400 con el motivo."""

    def _responder(self, accion, serializer_class, **kwargs):
        try:
            envio = accion(**kwargs)
        except shipment_service.ShipmentStateError as e:
            return Response({"detail": str(e)}, status=400)
        return Response(serializer_class(envio).data)


class MarkShippedAPIView(_ShipmentActionAPIView):
    """POST /shipping/shipments/{id}/ship/: el artista lo despacha con la transportadora y la guía."""

    permission_classes = [IsArtist]

    def post(self, request, pk):
        # V-0037 (G): el artista acepta las versiones vigentes de los Términos y la privacidad antes de dar un paso del
        # envío. Quien compra confirma que recibió su obra sin ese paso: no se le frena la entrega
        aceptacion_legal.exigir(request.user)
        serializer = MarkShippedSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        return self._responder(
            shipment_service.marcar_enviado, SellerShipmentSerializer, shipment_id=pk, user=request.user,
            **serializer.validated_data,
        )


class MarkReadyAPIView(_ShipmentActionAPIView):
    """POST /shipping/shipments/{id}/ready/: el artista lo deja listo para recoger; el comprador recibe el aviso."""

    permission_classes = [IsArtist]

    def post(self, request, pk):
        aceptacion_legal.exigir(request.user)
        return self._responder(shipment_service.marcar_listo, SellerShipmentSerializer, shipment_id=pk, user=request.user)


class ConfirmWithCodeAPIView(_ShipmentActionAPIView):
    """POST /shipping/shipments/{id}/deliver/: el artista entrega en persona con el código del comprador."""

    permission_classes = [IsArtist]
    throttle_classes = [ScopedRateThrottle, UserRateThrottle]
    throttle_scope = "delivery_code"

    def post(self, request, pk):
        aceptacion_legal.exigir(request.user)
        serializer = DeliveryCodeSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        return self._responder(
            shipment_service.confirmar_con_codigo, SellerShipmentSerializer, shipment_id=pk, user=request.user,
            code=serializer.validated_data["code"],
        )


class ConfirmReceivedAPIView(_ShipmentActionAPIView):
    """POST /shipping/shipments/{id}/received/: «Recibí mi obra»."""

    permission_classes = [NotAdmin]

    def post(self, request, pk):
        return self._responder(shipment_service.confirmar_recibido, ShipmentSerializer, shipment_id=pk, user=request.user)


# ---- Reclamos (V-0037, F). Abrir un reclamo o responderlo nunca se frena con `legal_pending` (G): quien no acepta las
# condiciones nuevas conserva sus derechos sobre lo que ya compró o vendió ----


def _envio_con_reclamos(envio_id):
    return (
        Shipment.objects.select_related("order", "seller")
        .prefetch_related("order__items", "claims__photos", "claims__refund_account")
        .get(id=envio_id)
    )


class OpenClaimAPIView(_ShipmentActionAPIView):
    """POST /shipping/shipments/{id}/claim/: «Tengo un problema», con el motivo, qué pasó y hasta 5 fotos."""

    permission_classes = [NotAdmin]
    throttle_classes = [UserRateThrottle]

    def post(self, request, pk):
        serializer = OpenClaimSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        datos = serializer.validated_data

        def abrir(**kwargs):
            claim = reclamo_service.abrir(**kwargs)
            return _envio_con_reclamos(claim.shipment_id)

        return self._responder(
            abrir, ShipmentSerializer, shipment_id=pk, user=request.user, reason=datos["reason"],
            description=datos["description"], photos=datos["photos"],
        )


class _ClaimActionAPIView(_ShipmentActionAPIView):
    """Un paso de un reclamo: responde el envío actualizado, como lo ve quien dio el paso."""

    accion = None
    serializer_class = SellerShipmentSerializer

    def _paso(self, request, pk, **kwargs):
        def hacer(**datos):
            claim = type(self).accion(**datos)
            return _envio_con_reclamos(claim.shipment_id)

        return self._responder(hacer, self.serializer_class, claim_id=pk, user=request.user, **kwargs)


class AcceptCancelAPIView(_ClaimActionAPIView):
    """POST /shipping/claims/{id}/accept-cancel/: el artista acepta que el comprador cancele."""

    permission_classes = [IsArtist]
    accion = reclamo_service.aceptar_cancelacion

    def post(self, request, pk):
        return self._paso(request, pk)


class ArtistResponseAPIView(_ClaimActionAPIView):
    """POST /shipping/claims/{id}/artist-response/: la versión del artista, con hasta 3 fotos."""

    permission_classes = [IsArtist]
    throttle_classes = [UserRateThrottle]
    accion = reclamo_service.responder

    def post(self, request, pk):
        serializer = ArtistResponseSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        datos = serializer.validated_data
        return self._paso(request, pk, response=datos["response"], photos=datos["photos"])


class ReturnAddressAPIView(_ClaimActionAPIView):
    """POST /shipping/claims/{id}/return-address/: el artista escribe a dónde le devuelven la obra."""

    permission_classes = [IsArtist]
    accion = reclamo_service.escribir_direccion_de_devolucion

    def post(self, request, pk):
        serializer = ReturnAddressSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        return self._paso(request, pk, address=serializer.validated_data["address"])


class ReturnReceivedAPIView(_ClaimActionAPIView):
    """POST /shipping/claims/{id}/return-received/: «Recibí la devolución»."""

    permission_classes = [IsArtist]
    accion = reclamo_service.confirmar_devolucion

    def post(self, request, pk):
        return self._paso(request, pk)


class RefundAccountAPIView(_ClaimActionAPIView):
    """POST /shipping/claims/{id}/refund-account/: el comprador escribe la cuenta para su reembolso."""

    permission_classes = [NotAdmin]
    accion = reclamo_service.escribir_cuenta
    serializer_class = ShipmentSerializer

    def post(self, request, pk):
        serializer = RefundAccountSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        return self._paso(request, pk, datos=serializer.validated_data)


def _reclamos_del_panel():
    return Claim.objects.select_related("shipment", "shipment__order", "shipment__seller").prefetch_related(
        "photos", "refund_account", "shipment__order__items"
    )


class AdminClaimListAPIView(generics.ListAPIView):
    """GET /admin/claims/?status=ABIERTO: el panel «Reclamos», los más recientes primero."""

    permission_classes = [IsAdmin]
    serializer_class = AdminClaimSerializer

    def get_queryset(self):
        reclamos = _reclamos_del_panel()
        estado = self.request.query_params.get("status")
        if estado in Claim.Status.values:
            reclamos = reclamos.filter(status=estado)
        return reclamos


class AdminClaimDetailAPIView(generics.RetrieveAPIView):
    permission_classes = [IsAdmin]
    serializer_class = AdminClaimDetailSerializer

    def get_queryset(self):
        return _reclamos_del_panel()


class _AdminClaimActionAPIView(APIView):
    permission_classes = [IsAdmin]

    def _responder(self, accion, auditar, detalle="", **kwargs):
        try:
            with transaction.atomic():
                claim = accion(**kwargs)
                auditoria.registrar(self.request.user, auditar, claim, detalle=detalle)
        except reclamo_service.ClaimStateError as e:
            return Response({"detail": str(e)}, status=400)
        return Response(AdminClaimDetailSerializer(_reclamos_del_panel().get(id=claim.id)).data)


class AdminResolveClaimAPIView(_AdminClaimActionAPIView):
    """POST /admin/claims/{id}/resolve/: a favor del comprador (con el medio y, por Wompi, la referencia) o del
    artista, siempre con la razón."""

    def post(self, request, pk):
        serializer = ResolveClaimSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        datos = serializer.validated_data
        a_favor = "A favor del comprador" if datos["decision"] == "COMPRADOR" else "A favor del artista"
        return self._responder(
            reclamo_service.resolver, auditoria.Accion.RECLAMO_RESUELTO, f"{a_favor}: {datos['note']}",
            claim_id=pk, admin=request.user,
            a_favor_del_comprador=datos["decision"] == "COMPRADOR", note=datos["note"],
            refund_method=datos.get("refund_method", ""), refund_reference=datos["refund_reference"].strip(),
        )


class AdminRequestAccountAPIView(_AdminClaimActionAPIView):
    """POST /admin/claims/{id}/request-account/: el medio de pago no permite devolverlo; se le pide la cuenta."""

    def post(self, request, pk):
        return self._responder(reclamo_service.pedir_cuenta, auditoria.Accion.RECLAMO_CUENTA_PEDIDA,
                               claim_id=pk, admin=request.user)


class AdminRegisterRefundAPIView(_AdminClaimActionAPIView):
    """POST /admin/claims/{id}/refund/: el reembolso de una cancelación, un retracto o una transferencia ya se hizo."""

    def post(self, request, pk):
        serializer = RegisterRefundSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        return self._responder(reclamo_service.registrar_reembolso, auditoria.Accion.RECLAMO_REEMBOLSADO,
                               serializer.validated_data.get("refund_reference", ""), claim_id=pk, admin=request.user,
                               **serializer.validated_data)
