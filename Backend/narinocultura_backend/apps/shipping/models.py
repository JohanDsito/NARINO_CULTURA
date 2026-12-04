"""Logística de compra (V-0037, RF45): cómo envía cada artista, a dónde recibe cada comprador y el envío de cada
orden pagada."""
from django.conf import settings
from django.core.validators import MaxValueValidator, MinValueValidator
from django.db import models
from django.db.models import Q

from apps.artists.models import ArtistProfile, PayoutAccount
from apps.marketplace.models import Order
from utils.media import UPLOAD_PATH_MAX_LENGTH, UniqueUploadPath
from utils.models import TimeStampedUUIDModel


class Zone(models.TextChoices):
    """A dónde va un envío, comparando el municipio de la dirección con el de origen del artista."""

    LOCAL = "LOCAL", "Mismo municipio del artista"
    DEPARTAMENTO = "DEPARTAMENTO", "Resto del departamento"
    NACIONAL = "NACIONAL", "Resto de Colombia"


class DeliveryMethod(models.TextChoices):
    ENVIO = "ENVIO", "Envío por transportadora"
    RECOGER = "RECOGER", "Recoger en persona"


class ShippingSettings(TimeStampedUUIDModel):
    """«Envíos» del perfil artístico. Cada tarifa es en COP: vacía, el artista no envía a esa zona; 0, envío gratis."""

    artist = models.OneToOneField(ArtistProfile, on_delete=models.CASCADE, related_name="shipping_settings")
    # Código DIVIPOLA del municipio desde el que despacha
    origin_municipality = models.CharField(max_length=5)
    ships = models.BooleanField(default=False)
    rate_local = models.DecimalField(max_digits=12, decimal_places=2, null=True, blank=True)
    rate_department = models.DecimalField(max_digits=12, decimal_places=2, null=True, blank=True)
    rate_national = models.DecimalField(max_digits=12, decimal_places=2, null=True, blank=True)
    pickup = models.BooleanField(default=False)
    # La dirección del punto de entrega solo la ve el comprador después de pagar
    pickup_address = models.CharField(max_length=255, blank=True)
    pickup_schedule = models.CharField(max_length=255, blank=True)
    # A dónde le devuelven una obra por retracto (V-0037, F); vacía, se usa el punto de entrega
    return_address = models.CharField(max_length=255, blank=True)
    dispatch_days = models.PositiveSmallIntegerField(
        default=5, validators=[MinValueValidator(1), MaxValueValidator(10)]
    )

    class Meta:
        constraints = [
            models.CheckConstraint(
                check=(Q(rate_local__isnull=True) | Q(rate_local__gte=0))
                & (Q(rate_department__isnull=True) | Q(rate_department__gte=0))
                & (Q(rate_national__isnull=True) | Q(rate_national__gte=0)),
                name="shipping_rates_gte_0",
            ),
            models.CheckConstraint(check=Q(dispatch_days__gte=1, dispatch_days__lte=10), name="dispatch_days_1_a_10"),
        ]

    def __str__(self):
        return f"Envíos de {self.artist_id}"

    def rate_for(self, zone: str):
        return {Zone.LOCAL: self.rate_local, Zone.DEPARTAMENTO: self.rate_department, Zone.NACIONAL: self.rate_national}[
            zone
        ]


class Address(TimeStampedUUIDModel):
    """«Mis direcciones»: la libreta del comprador. Se borra con la cuenta; la orden guarda su propia copia."""

    user = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.CASCADE, related_name="addresses")
    recipient_name = models.CharField(max_length=120)
    recipient_phone = models.CharField(max_length=25)
    municipality = models.CharField(max_length=5)
    address_line = models.CharField(max_length=200)
    neighborhood = models.CharField(max_length=120, blank=True)
    instructions = models.CharField(max_length=300, blank=True)
    is_default = models.BooleanField(default=False)

    class Meta:
        ordering = ["-is_default", "-created_at"]
        constraints = [
            models.UniqueConstraint(fields=["user"], condition=Q(is_default=True), name="una_direccion_predeterminada")
        ]

    def __str__(self):
        return f"{self.recipient_name} · {self.municipality}"


class ConfirmedBy(models.TextChoices):
    """Quién dio la entrega por hecha."""

    COMPRADOR = "COMPRADOR", "El comprador"
    ARTISTA = "ARTISTA", "El artista, con el código de entrega"
    AUTOMATICA = "AUTOMATICA", "La plataforma, sin respuesta del comprador"


class Shipment(TimeStampedUUIDModel):
    """El envío de lo que un artista vendió en una orden. El estado de pago es el de la orden; este es el de la
    entrega, y no se mezclan. La dirección o el punto de entrega se copian al crearlo y no cambian después."""

    class Status(models.TextChoices):
        POR_DESPACHAR = "POR_DESPACHAR", "Por despachar"
        ENVIADO = "ENVIADO", "Enviado"
        LISTO_PARA_RECOGER = "LISTO_PARA_RECOGER", "Listo para recoger"
        ENTREGADO = "ENTREGADO", "Entregado"
        EN_RECLAMO = "EN_RECLAMO", "En reclamo"
        CANCELADO = "CANCELADO", "Cancelado"

    class Carrier(models.TextChoices):
        SERVIENTREGA = "SERVIENTREGA", "Servientrega"
        INTERRAPIDISIMO = "INTERRAPIDISIMO", "Interrapidísimo"
        COORDINADORA = "COORDINADORA", "Coordinadora"
        ENVIA = "ENVIA", "Envía"
        CUATRO_72 = "472", "4-72"
        OTRA = "OTRA", "Otra"

    order = models.ForeignKey(Order, on_delete=models.CASCADE, related_name="shipments")
    # Si el artista elimina su cuenta, el envío se conserva con la copia de su nombre
    seller = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, null=True, blank=True, related_name="shipments"
    )
    artist_name = models.CharField(max_length=255, blank=True)
    method = models.CharField(max_length=10, choices=DeliveryMethod.choices)
    zone = models.CharField(max_length=12, choices=Zone.choices, blank=True)
    cost = models.DecimalField(max_digits=12, decimal_places=2, default=0)
    # Copia de la dirección del comprador (solo en un envío por transportadora)
    recipient_name = models.CharField(max_length=120, blank=True)
    recipient_phone = models.CharField(max_length=25, blank=True)
    municipality = models.CharField(max_length=5, blank=True)
    municipality_name = models.CharField(max_length=120, blank=True)
    department_name = models.CharField(max_length=120, blank=True)
    address_line = models.CharField(max_length=200, blank=True)
    neighborhood = models.CharField(max_length=120, blank=True)
    instructions = models.CharField(max_length=300, blank=True)
    # Copia del punto de entrega del artista (solo al recoger en persona)
    pickup_address = models.CharField(max_length=255, blank=True)
    pickup_schedule = models.CharField(max_length=255, blank=True)
    dispatch_days = models.PositiveSmallIntegerField(default=5)
    # Se fija cuando la orden se paga: es la fecha límite para despachar o dejar lista la obra
    dispatch_due_date = models.DateField(null=True, blank=True)
    # El código que el comprador le dice al artista al recoger (6 caracteres); se genera al pagarse
    pickup_code = models.CharField(max_length=6, blank=True)
    status = models.CharField(max_length=20, choices=Status.choices, default=Status.POR_DESPACHAR)
    carrier = models.CharField(max_length=20, choices=Carrier.choices, blank=True)
    tracking_number = models.CharField(max_length=80, blank=True)
    tracking_url = models.URLField(blank=True)
    # Foto opcional del comprobante de la transportadora
    proof_image = models.FileField(
        upload_to=UniqueUploadPath("shipments/proofs"), max_length=UPLOAD_PATH_MAX_LENGTH, null=True, blank=True
    )
    shipped_at = models.DateTimeField(null=True, blank=True)
    ready_at = models.DateTimeField(null=True, blank=True)
    delivered_at = models.DateTimeField(null=True, blank=True)
    delivery_confirmed_by = models.CharField(max_length=12, choices=ConfirmedBy.choices, blank=True)
    # Cada aviso automático se manda una sola vez (Celery Beat)
    dispatch_reminder_sent_at = models.DateTimeField(null=True, blank=True)
    dispatch_due_reminder_sent_at = models.DateTimeField(null=True, blank=True)
    late_notified_at = models.DateTimeField(null=True, blank=True)
    confirm_reminder_sent_at = models.DateTimeField(null=True, blank=True)
    # Un pedido para recoger que nadie recoge: recordatorio al comprador y, después, aviso a la administración
    pickup_reminder_sent_at = models.DateTimeField(null=True, blank=True)
    pickup_stale_notified_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        ordering = ["created_at"]
        constraints = [
            models.UniqueConstraint(fields=["order", "seller"], name="un_envio_por_orden_y_artista"),
            models.CheckConstraint(check=Q(cost__gte=0), name="shipment_cost_gte_0"),
        ]
        indexes = [models.Index(fields=["status", "dispatch_due_date"]), models.Index(fields=["seller", "-created_at"])]

    def __str__(self):
        return f"{self.order_id} · {self.artist_name} · {self.status}"


class Claim(TimeStampedUUIDModel):
    """«Tengo un problema» (V-0037, F, RF46): un reclamo del comprador sobre un envío. Mientras está abierto, el envío
    queda EN_RECLAMO y el pago al artista, retenido. Lo resuelve la administración; la cancelación antes del despacho
    también la acepta el artista o se acepta sola, y el retracto se reembolsa cuando el artista recibe la devolución."""

    class Reason(models.TextChoices):
        NO_LLEGO = "NO_LLEGO", "No ha llegado"
        DANADA = "DANADA", "Llegó dañada"
        NO_CORRESPONDE = "NO_CORRESPONDE", "No corresponde a la descripción"
        RETRACTO = "RETRACTO", "Quiero devolverla"
        CANCELAR = "CANCELAR", "Quiero cancelar el pedido"

    class Status(models.TextChoices):
        ABIERTO = "ABIERTO", "Abierto"
        # A favor del comprador: falta que la administración haga el reembolso en Wompi y escriba su referencia
        POR_REEMBOLSAR = "POR_REEMBOLSAR", "Por reembolsar"
        REEMBOLSADO = "REEMBOLSADO", "Reembolsado"
        RECHAZADO = "RECHAZADO", "Resuelto a favor del artista"

    class RefundMethod(models.TextChoices):
        # Los Términos: por el mismo medio cuando se pueda, o por transferencia a la cuenta que indique el comprador
        WOMPI = "WOMPI", "Por Wompi, al mismo medio de pago"
        TRANSFERENCIA = "TRANSFERENCIA", "Por transferencia"

    class DecidedBy(models.TextChoices):
        ADMINISTRACION = "ADMINISTRACION", "La administración"
        ARTISTA = "ARTISTA", "El artista"
        AUTOMATICA = "AUTOMATICA", "La plataforma, porque pasó el plazo de despacho"

    shipment = models.ForeignKey(Shipment, on_delete=models.CASCADE, related_name="claims")
    # Si el comprador elimina su cuenta después de cerrado el reclamo, se conserva sin él
    buyer = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, null=True, blank=True, related_name="claims"
    )
    reason = models.CharField(max_length=20, choices=Reason.choices)
    description = models.TextField(blank=True)
    status = models.CharField(max_length=20, choices=Status.choices, default=Status.ABIERTO)
    # El estado del envío al abrirlo y, si ya estaba entregado, los días hábiles que le faltaban al plazo del pago:
    # resuelto a favor del artista, el envío vuelve a ese estado y el plazo sigue desde ahí
    previous_status = models.CharField(max_length=20, choices=Shipment.Status.choices)
    hold_days_left = models.PositiveSmallIntegerField(null=True, blank=True)
    # Lo mismo con el plazo de despacho: si se rechaza la cancelación, el artista tiene los días que le faltaban, no un
    # plazo que se venció mientras el envío estuvo congelado
    dispatch_days_left = models.PositiveSmallIntegerField(null=True, blank=True)
    # La versión del artista (no en una cancelación, que acepta o no): solo la ven él y la administración
    artist_response = models.TextField(blank=True)
    artist_responded_at = models.DateTimeField(null=True, blank=True)
    # Retracto: a dónde devolver la obra (copia de «Envíos» del artista al abrirlo) y cuándo la recibió
    return_address = models.CharField(max_length=255, blank=True)
    returned_at = models.DateTimeField(null=True, blank=True)
    return_alert_sent_at = models.DateTimeField(null=True, blank=True)
    decided_at = models.DateTimeField(null=True, blank=True)
    decided_by = models.CharField(max_length=20, choices=DecidedBy.choices, blank=True)
    decided_by_admin = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, null=True, blank=True, related_name="+"
    )
    decision_note = models.TextField(blank=True)
    refund_method = models.CharField(max_length=15, choices=RefundMethod.choices, blank=True)
    refunded_at = models.DateTimeField(null=True, blank=True)
    refund_reference = models.CharField(max_length=120, blank=True)
    refunded_by = models.ForeignKey(
        settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, null=True, blank=True, related_name="+"
    )

    class Meta:
        ordering = ["-created_at"]
        constraints = [
            models.UniqueConstraint(
                fields=["shipment"], condition=Q(status="ABIERTO"), name="un_reclamo_abierto_por_envio"
            )
        ]
        indexes = [models.Index(fields=["status", "-created_at"])]

    def __str__(self):
        return f"{self.shipment_id} · {self.reason} · {self.status}"


class ClaimPhoto(TimeStampedUUIDModel):
    claim = models.ForeignKey(Claim, on_delete=models.CASCADE, related_name="photos")
    image = models.FileField(upload_to=UniqueUploadPath("claims/photos"), max_length=UPLOAD_PATH_MAX_LENGTH)
    # Las del artista acompañan su respuesta: el comprador no las ve
    from_artist = models.BooleanField(default=False)

    class Meta:
        ordering = ["created_at"]


class ClaimRefundAccount(TimeStampedUUIDModel):
    """La cuenta en la que el comprador recibe un reembolso por transferencia, cuando el medio de pago no permite
    devolverlo (V-0037, F). La escribe el comprador solo en ese caso y solo la ve la administración en ese reclamo; al
    registrarse el reembolso quedan solo los últimos 4 dígitos (Ley 1581)."""

    claim = models.OneToOneField(Claim, on_delete=models.CASCADE, related_name="refund_account")
    holder_name = models.CharField(max_length=120)
    document_type = models.CharField(max_length=10, choices=PayoutAccount.DocumentType.choices)
    document_number = models.CharField(max_length=20)
    method = models.CharField(max_length=5, choices=PayoutAccount.Method.choices)
    bank_name = models.CharField(max_length=80, blank=True)
    account_type = models.CharField(max_length=10, choices=PayoutAccount.AccountType.choices, blank=True)
    account_number = models.CharField(max_length=30, blank=True)
    nequi_phone = models.CharField(max_length=10, blank=True)

    def cuenta(self) -> str:
        """«Bancolombia •••• 1234» o «Nequi •••• 4567»."""
        numero = self.account_number if self.method == PayoutAccount.Method.BANCO else self.nequi_phone
        medio = self.bank_name if self.method == PayoutAccount.Method.BANCO else "Nequi"
        return f"{medio} {PayoutAccount.mask(numero)}"

    def ocultar(self) -> None:
        """Hecho el reembolso, la cuenta ya no se necesita: quedan el titular y los últimos 4 dígitos."""
        self.account_number = self.account_number[-4:]
        self.nequi_phone = self.nequi_phone[-4:]
        self.document_number = ""
        self.save(update_fields=["account_number", "nequi_phone", "document_number", "updated_at"])
