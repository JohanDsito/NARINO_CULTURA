"""Liquidaciones a los artistas (#480): cuánto le corresponde a cada uno de una orden pagada y el registro de cuándo
se le transfirió."""
from __future__ import annotations

import logging
from decimal import ROUND_HALF_UP, Decimal

from django.conf import settings
from django.db import transaction
from django.utils import timezone
from rest_framework.exceptions import NotFound

from apps.payments.models import Payout
from services.notification_service import NotificationService
from utils.exceptions import PayoutStateError

logger = logging.getLogger("apps.payments")

CENTS = Decimal("0.01")


class PayoutService:
    @staticmethod
    def porcentaje_de_comision() -> Decimal:
        """La comisión de la plataforma que se le cobra hoy a cada venta. Es la misma que publica `/legal/` (V-0037,
        G): la página de los Términos la lee de aquí, no de una copia."""
        return Decimal(settings.PLATFORM_COMMISSION_PERCENT)

    @staticmethod
    def create_for_paid_order(order) -> list[Payout]:
        """Una liquidación RETENIDA por artista con lo que vendió en la orden: el valor bruto, la comisión de la
        plataforma (`PLATFORM_COMMISSION_PERCENT`), el envío y el neto que se le transfiere cuando se libere. Si ya
        existe (un webhook repetido), se devuelve la que hay sin tocarla."""
        percent = PayoutService.porcentaje_de_comision()
        by_artist = {}
        # Un renglón sin vendedor (su cuenta ya se eliminó) no tiene a quién liquidar
        for item in order.items.exclude(seller=None).select_related("seller").order_by("artist_name"):
            gross, name = by_artist.get(item.seller, (Decimal("0"), item.artist_name))
            by_artist[item.seller] = (gross + item.price, name)
        # V-0037: el envío que pagó el comprador va completo al artista, sin comisión
        envio = dict(order.shipments.exclude(seller=None).values_list("seller_id", "cost"))
        payouts = []
        for artist, (gross, name) in by_artist.items():
            commission = (gross * percent / 100).quantize(CENTS, rounding=ROUND_HALF_UP)
            shipping = envio.get(artist.id, Decimal("0.00"))
            payout, _ = Payout.objects.get_or_create(
                artist=artist,
                order=order,
                defaults={
                    "artist_name": name,
                    "gross_amount": gross,
                    "commission_percent": percent,
                    "commission_amount": commission,
                    "shipping_amount": shipping,
                    "net_amount": gross - commission + shipping,
                    # Se libera cuando la obra se entregó y pasó el plazo del retracto (V-0037)
                    "status": Payout.Status.RETENIDA,
                },
            )
            payouts.append(payout)
        return payouts

    @staticmethod
    def void_for_order(order) -> int:
        """El pago de la orden se anuló o se reembolsó: sus liquidaciones pendientes quedan ANULADAS. Una que ya se
        le pagó al artista no se toca: se registra para que un administrador la resuelva con él."""
        paid = order.payouts.filter(status=Payout.Status.PAGADA).count()
        if paid:
            logger.warning(
                "La orden %s se reembolsó con %d liquidaciones ya pagadas a artistas: requiere revisión manual",
                order.id, paid,
            )
        return order.payouts.filter(status__in=(Payout.Status.RETENIDA, Payout.Status.PENDIENTE)).update(
            status=Payout.Status.ANULADA, updated_at=timezone.now()
        )

    @staticmethod
    @transaction.atomic
    def mark_paid(*, payout_id, paid_at, transfer_reference: str, admin) -> Payout:
        """Registra que se le transfirió al artista y le avisa (bandeja y correo). No se puede marcar dos veces ni
        marcar una anulada."""
        # Solo se bloquea la liquidación: PostgreSQL no deja bloquear el lado opcional de un JOIN (el artista puede
        # haber eliminado su cuenta)
        payout = (
            Payout.objects.select_for_update(of=("self",)).select_related("artist", "order").filter(id=payout_id).first()
        )
        if payout is None:
            raise NotFound("Liquidación no encontrada.")
        if payout.status == Payout.Status.PAGADA:
            raise PayoutStateError("Esta liquidación ya está marcada como pagada.")
        if payout.status == Payout.Status.ANULADA:
            raise PayoutStateError("Esta liquidación está anulada: el pago de la orden se reembolsó.")
        if payout.status == Payout.Status.RETENIDA:
            raise PayoutStateError(
                "Esta liquidación está retenida: se paga cuando la obra se entregó y pasaron "
                f"{settings.PAYOUT_HOLD_BUSINESS_DAYS} días hábiles sin reclamo."
            )
        payout.status = Payout.Status.PAGADA
        payout.paid_at = paid_at
        payout.transfer_reference = transfer_reference
        payout.registered_by = admin
        payout.registered_at = timezone.now()
        payout.save(
            update_fields=["status", "paid_at", "transfer_reference", "registered_by", "registered_at", "updated_at"]
        )
        artist = payout.artist
        NotificationService.send(
            "PAYOUT_PAID",
            {
                "payout_id": str(payout.id),
                "order_id": str(payout.order_id),
                "artist_email": artist.email if artist else "",
                "artist_name": payout.artist_name,
                "net_amount": str(payout.net_amount),
                "paid_at": payout.paid_at.isoformat(),
                "transfer_reference": payout.transfer_reference,
            },
            user=admin,
        )
        return payout
