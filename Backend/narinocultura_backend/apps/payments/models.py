from django.conf import settings
from django.db import models

from apps.marketplace.models import Order
from utils.models import TimeStampedUUIDModel


class Transaction(TimeStampedUUIDModel):
    class Status(models.TextChoices):
        PENDIENTE = "PENDIENTE", "Pendiente"
        APROBADO = "APROBADO", "Aprobado"
        RECHAZADO = "RECHAZADO", "Rechazado"
        REEMBOLSADO = "REEMBOLSADO", "Reembolsado"
        # Wompi aprobó un monto que no es el total de la orden: la orden no se paga y el cobro se reembolsa (V-0037)
        MONTO_DISTINTO = "MONTO_DISTINTO", "Monto distinto: por reembolsar"
        # Wompi aprobó un cobro que no paga la orden: llegó cuando la orden ya no estaba por pagar (venció, se
        # canceló) o la orden ya estaba pagada con otro cobro. La orden no cambia y el cobro se devuelve
        POR_REEMBOLSAR = "POR_REEMBOLSAR", "Cobro sin pedido por pagar: por reembolsar"

    class RefundReason(models.TextChoices):
        MONTO_DISTINTO = "MONTO_DISTINTO", "El monto no es el total del pedido"
        FUERA_DE_PLAZO = "FUERA_DE_PLAZO", "El pedido ya no estaba por pagar"
        REPETIDO = "REPETIDO", "El pedido ya estaba pagado"

    order = models.ForeignKey(Order, on_delete=models.CASCADE, related_name="transactions")
    wompi_transaction_id = models.CharField(max_length=120, blank=True, db_index=True)
    amount = models.DecimalField(max_digits=12, decimal_places=2)
    currency = models.CharField(max_length=3, default="COP")
    status = models.CharField(max_length=20, choices=Status.choices, default=Status.PENDIENTE)
    payment_method = models.CharField(max_length=120, blank=True)
    wompi_response = models.JSONField(default=dict, blank=True)
    receipt_url = models.URLField(blank=True)
    # Un cobro que no pagó la orden: por qué se devuelve y, una vez devuelto, cómo y quién lo registró. db_default: el
    # contenedor anterior sigue insertando transacciones mientras Railway cambia de versión
    refund_reason = models.CharField(
        max_length=20, choices=RefundReason.choices, blank=True, default="", db_default=""
    )
    refund_reference = models.CharField(max_length=120, blank=True, default="", db_default="")
    refunded_at = models.DateTimeField(null=True, blank=True)
    refunded_by = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, null=True, blank=True, related_name="+"
    )

    class Meta:
        ordering = ["-created_at"]
        indexes = [
            models.Index(fields=["order", "-created_at"]),
            models.Index(fields=["status", "-created_at"]),
        ]

    def __str__(self):
        return f"Transaction({self.id}) - {self.status}"



class Payout(TimeStampedUUIDModel):
    """Liquidación (#480): lo que la plataforma le debe a un artista por una orden pagada, y cuándo se le pagó.

    El comprador le paga todo a la cuenta de comercio de Wompi; la plataforma le transfiere a cada artista lo suyo
    fuera de Wompi y lo registra aquí. Se crea al aprobarse el pago (compra directa u orden de subasta), una por
    artista y orden: un webhook repetido no la duplica. Si el pago se anula después, la pendiente queda ANULADA."""

    class Status(models.TextChoices):
        # V-0037: nace RETENIDA y pasa a PENDIENTE («Por pagar») cuando la obra se entregó y pasaron 5 días hábiles sin
        # reclamo. El valor PENDIENTE se conserva para que una app 1.14.x no reciba un estado desconocido
        RETENIDA = "RETENIDA", "Retenida"
        PENDIENTE = "PENDIENTE", "Por pagar"
        PAGADA = "PAGADA", "Pagada"
        ANULADA = "ANULADA", "Anulada"

    # Si el artista elimina su cuenta, la liquidación se conserva (soporte contable) con la copia de su nombre
    artist = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, null=True, blank=True, related_name="payouts"
    )
    artist_name = models.CharField(max_length=255, blank=True)
    order = models.ForeignKey(Order, on_delete=models.CASCADE, related_name="payouts")
    gross_amount = models.DecimalField(max_digits=12, decimal_places=2)
    commission_percent = models.DecimalField(max_digits=5, decimal_places=2)
    commission_amount = models.DecimalField(max_digits=12, decimal_places=2)
    # El envío que pagó el comprador va completo al artista, sin comisión: ya está sumado en `net_amount`
    shipping_amount = models.DecimalField(max_digits=12, decimal_places=2, default=0, db_default=0)
    net_amount = models.DecimalField(max_digits=12, decimal_places=2)
    status = models.CharField(max_length=10, choices=Status.choices, default=Status.PENDIENTE)
    paid_at = models.DateField(null=True, blank=True)
    transfer_reference = models.CharField(max_length=120, blank=True)
    registered_by = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, null=True, blank=True, related_name="+"
    )
    registered_at = models.DateTimeField(null=True, blank=True)
    # Cuándo se libera una RETENIDA: 5 días hábiles después de la entrega. Vacía mientras la obra no se entrega
    release_at = models.DateField(null=True, blank=True)

    class Meta:
        ordering = ["-created_at"]
        constraints = [models.UniqueConstraint(fields=["artist", "order"], name="payout_unico_por_artista_y_orden")]
        indexes = [models.Index(fields=["status", "created_at"])]

    def __str__(self):
        return f"{self.artist_name} · {self.order_id} · {self.status}"
