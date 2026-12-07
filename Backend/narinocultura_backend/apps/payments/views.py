import logging
import uuid
from decimal import Decimal

from django.db import transaction
from django.db.models import Q, Sum
from rest_framework import generics, status
from rest_framework.exceptions import ValidationError
from rest_framework.permissions import AllowAny
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.artists.models import PayoutAccount
from apps.payments.models import Payout, Transaction
from apps.payments.serializers import (
    AdminPayoutSerializer,
    MarkPayoutPaidSerializer,
    PaymentInitiateSerializer,
    PayoutSerializer,
    TransactionSerializer,
)
from services import auditoria
from services.payment_service import PaymentService
from services.payout_service import PayoutService
from utils.permissions import IsAdmin, IsArtist, NotAdmin

logger = logging.getLogger("apps.payments")


class InitiatePaymentAPIView(APIView):
    permission_classes = [NotAdmin]

    def post(self, request):
        serializer = PaymentInitiateSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        try:
            data = PaymentService.initiate_payment(user=request.user, order_id=serializer.validated_data["order_id"])
        except ValueError as e:
            return Response({"detail": str(e)}, status=400)
        return Response(data, status=status.HTTP_201_CREATED)


class WompiWebhookAPIView(APIView):
    """Recibe los eventos de Wompi. Solo procesa eventos firmados con WOMPI_EVENTS_SECRET."""

    permission_classes = [AllowAny]
    authentication_classes = []

    def post(self, request):
        payload = request.data if isinstance(request.data, dict) else {}
        if not PaymentService.is_valid_event_signature(
            payload=payload,
            header_checksum=request.headers.get("X-Event-Checksum", ""),
        ):
            logger.warning("Wompi webhook: firma inválida o ausente")
            return Response({"detail": "Firma inválida."}, status=401)

        # Wompi exige HTTP 200 para dar el evento por entregado; los eventos que no
        # son de transacciones se aceptan sin procesarlos.
        if payload.get("event") != "transaction.updated":
            return Response({"detail": "Evento ignorado."})

        try:
            PaymentService.process_wompi_webhook(payload=payload)
        except ValueError as e:
            return Response({"detail": str(e)}, status=400)
        return Response({"detail": "OK"})


class TransactionListAPIView(generics.ListAPIView):
    serializer_class = TransactionSerializer

    def get_queryset(self):
        user = self.request.user
        if getattr(user, "role", None) == "ADMINISTRADOR":
            return Transaction.objects.select_related("order", "order__buyer")
        return Transaction.objects.select_related("order", "order__buyer").filter(order__buyer=user)


class TransactionReceiptAPIView(APIView):
    def get(self, request, pk=None):
        tx = Transaction.objects.select_related("order", "order__buyer").filter(id=pk).first()
        if not tx:
            return Response({"detail": "Transacción no encontrada."}, status=404)
        if getattr(request.user, "role", None) != "ADMINISTRADOR" and tx.order.buyer_id != request.user.id:
            return Response({"detail": "No tienes permisos para ver este comprobante."}, status=403)
        if not tx.receipt_url:
            return Response({"detail": "Comprobante no disponible."}, status=404)
        return Response({"receipt_url": tx.receipt_url})



def _payout_totals(queryset) -> dict:
    """Lo retenido (hasta la entrega y el plazo de reclamo), lo que falta por pagar y lo ya pagado (neto, sin las anuladas), como texto con
    dos decimales."""
    totals = queryset.aggregate(
        held=Sum("net_amount", filter=Q(status=Payout.Status.RETENIDA)),
        pending=Sum("net_amount", filter=Q(status=Payout.Status.PENDIENTE)),
        paid=Sum("net_amount", filter=Q(status=Payout.Status.PAGADA)),
    )
    cents = Decimal("0.01")
    return {
        "held_total": str((totals["held"] or Decimal("0")).quantize(cents)),
        "pending_total": str((totals["pending"] or Decimal("0")).quantize(cents)),
        "paid_total": str((totals["paid"] or Decimal("0")).quantize(cents)),
    }


def _payouts():
    return Payout.objects.select_related("order", "artist__artistprofile__payout_account").prefetch_related(
        "order__items"
    )


class MyPayoutsAPIView(APIView):
    """«Mis pagos» del artista (#480): sus liquidaciones, con lo que falta por pagarle y lo ya pagado. Solo para el rol
    artista (V-0035): los demás no venden."""

    permission_classes = [IsArtist]

    def get(self, request):
        payouts = _payouts().filter(artist=request.user)
        # Adónde se le transfiere, enmascarado: los datos completos solo se ven en su formulario de datos de pago
        account = PayoutAccount.objects.filter(artist__user=request.user).first()
        return Response(
            {
                **_payout_totals(payouts),
                "payout_account": account.masked() if account else None,
                "results": PayoutSerializer(payouts, many=True).data,
            }
        )


class AdminPayoutsAPIView(APIView):
    """«Pagos a artistas» (#480): las liquidaciones de todos, con los datos de pago completos de cada artista.
    Filtros: `status` (RETENIDA, PENDIENTE, PAGADA o ANULADA) y `artist` (id del usuario)."""

    permission_classes = [IsAdmin]

    def get(self, request):
        payouts = _payouts()
        status_filter = request.query_params.get("status", "")
        if status_filter and status_filter not in Payout.Status.values:
            raise ValidationError({"status": "Usa RETENIDA, PENDIENTE, PAGADA o ANULADA."})
        artist = request.query_params.get("artist", "")
        if artist:
            try:
                payouts = payouts.filter(artist_id=uuid.UUID(artist))
            except ValueError:
                raise ValidationError({"artist": "No es un id de usuario válido."}) from None
        # Los totales («Por pagar» y «Pagado») no dependen de la pestaña de estado: con el filtro aplicado antes,
        # «Pendientes» siempre decía «Pagado: $0» y «Pagadas», «Por pagar: $0». Sí respetan el filtro por artista.
        totals = _payout_totals(payouts)
        if status_filter:
            payouts = payouts.filter(status=status_filter)
        return Response({**totals, "results": AdminPayoutSerializer(payouts, many=True).data})


class AdminMarkPayoutPaidAPIView(APIView):
    """El administrador registra la transferencia al artista: fecha y referencia. El artista recibe el aviso."""

    permission_classes = [IsAdmin]

    def post(self, request, pk):
        serializer = MarkPayoutPaidSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        with transaction.atomic():
            payout = PayoutService.mark_paid(payout_id=pk, admin=request.user, **serializer.validated_data)
            auditoria.registrar(request.user, auditoria.Accion.PAGO_A_ARTISTA, payout,
                                detalle=payout.transfer_reference)
        return Response(AdminPayoutSerializer(_payouts().get(pk=payout.pk)).data)
