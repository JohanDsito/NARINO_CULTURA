from decimal import Decimal

from rest_framework import serializers

from apps.artists.serializers import PayoutAccountSerializer
from apps.marketplace.models import Order
from apps.shipping import divipola
from apps.shipping.models import Address, Claim, ClaimRefundAccount, Shipment, ShippingSettings
from services import reclamo_service, shipping_service
from utils.media import IMAGE_UPLOAD, stored_file_url
from utils.phone import validate_optional_phone

MUNICIPIO_INVALIDO = "Elige un municipio de la lista."


def _validar_municipio(value: str) -> str:
    if divipola.municipio(value) is None:
        raise serializers.ValidationError(MUNICIPIO_INVALIDO)
    return value


def _lugar(codigo: str) -> dict | None:
    municipio = divipola.municipio(codigo)
    if municipio is None:
        return None
    return {
        "code": municipio.codigo,
        "name": municipio.nombre,
        "department_code": municipio.departamento_codigo,
        "department_name": municipio.departamento_nombre,
    }


class ShippingSettingsSerializer(serializers.ModelSerializer):
    """«Envíos» del perfil artístico. Una tarifa vacía es «no envío a esta zona»; 0, «envío gratis»."""

    origin = serializers.SerializerMethodField()
    rate_local = serializers.DecimalField(max_digits=12, decimal_places=2, min_value=Decimal("0"), allow_null=True, required=False)
    rate_department = serializers.DecimalField(
        max_digits=12, decimal_places=2, min_value=Decimal("0"), allow_null=True, required=False
    )
    rate_national = serializers.DecimalField(
        max_digits=12, decimal_places=2, min_value=Decimal("0"), allow_null=True, required=False
    )
    dispatch_days = serializers.IntegerField(
        min_value=1,
        max_value=10,
        required=False,
        error_messages={
            "min_value": "El plazo de despacho va de 1 a 10 días hábiles.",
            "max_value": "El plazo de despacho va de 1 a 10 días hábiles.",
        },
    )

    class Meta:
        model = ShippingSettings
        fields = (
            "origin_municipality",
            "origin",
            "ships",
            "rate_local",
            "rate_department",
            "rate_national",
            "pickup",
            "pickup_address",
            "pickup_schedule",
            "return_address",
            "dispatch_days",
            "updated_at",
        )
        read_only_fields = ("origin", "updated_at")

    def get_origin(self, obj) -> dict | None:
        return _lugar(obj.origin_municipality)

    def validate_origin_municipality(self, value):
        return _validar_municipio(value)

    def validate(self, attrs):
        datos = {**(ShippingSettingsSerializer(self.instance).data if self.instance else {}), **attrs}
        ships, pickup = datos.get("ships", False), datos.get("pickup", False)
        if not ships and not pickup:
            raise serializers.ValidationError("Elige al menos una forma de entrega: envío por transportadora o recoger en persona.")
        tarifas = (datos.get("rate_local"), datos.get("rate_department"), datos.get("rate_national"))
        if ships and all(t is None for t in tarifas):
            raise serializers.ValidationError(
                {"rate_local": "Pon la tarifa de al menos una zona, o marca «gratis» (0)."}
            )
        if pickup and not (datos.get("pickup_address") or "").strip():
            raise serializers.ValidationError({"pickup_address": "Escribe la dirección o el punto donde entregas."})
        return attrs


class AddressSerializer(serializers.ModelSerializer):
    """Una dirección de «Mis direcciones»."""

    place = serializers.SerializerMethodField()
    recipient_name = serializers.CharField(
        max_length=120, trim_whitespace=True, error_messages={"blank": "Escribe quién recibe."}
    )
    recipient_phone = serializers.CharField(
        max_length=25, trim_whitespace=True, error_messages={"blank": "Escribe el teléfono de quien recibe."}
    )
    address_line = serializers.CharField(
        max_length=200, trim_whitespace=True, error_messages={"blank": "Escribe la dirección."}
    )

    class Meta:
        model = Address
        fields = (
            "id",
            "recipient_name",
            "recipient_phone",
            "municipality",
            "place",
            "address_line",
            "neighborhood",
            "instructions",
            "is_default",
            "created_at",
        )
        read_only_fields = ("id", "place", "created_at")

    def get_place(self, obj) -> dict | None:
        return _lugar(obj.municipality)

    def validate_recipient_phone(self, value):
        return validate_optional_phone(value)

    def validate_municipality(self, value):
        return _validar_municipio(value)


class ShipmentSerializer(serializers.ModelSerializer):
    """El envío de una orden como lo ve el comprador: con su código para recoger y el punto de entrega. El punto de
    entrega (a veces la casa del artista) se ve solo con la orden pagada: antes, cualquiera lo vería con hacer el
    checkout y dejarlo vencer."""

    status_display = serializers.CharField(source="get_status_display", read_only=True)
    method_display = serializers.CharField(source="get_method_display", read_only=True)
    carrier_display = serializers.CharField(source="get_carrier_display", read_only=True)
    proof_image_url = serializers.SerializerMethodField()

    class Meta:
        model = Shipment
        fields = (
            "id",
            "seller_id",
            "artist_name",
            "method",
            "method_display",
            "zone",
            "cost",
            "recipient_name",
            "recipient_phone",
            "municipality",
            "municipality_name",
            "department_name",
            "address_line",
            "neighborhood",
            "instructions",
            "pickup_address",
            "pickup_schedule",
            "pickup_code",
            "dispatch_days",
            "dispatch_due_date",
            "status",
            "status_display",
            "carrier",
            "carrier_display",
            "tracking_number",
            "tracking_url",
            "proof_image_url",
            "shipped_at",
            "ready_at",
            "delivered_at",
            "delivery_confirmed_by",
        )
        read_only_fields = fields

    def to_representation(self, instance):
        data = super().to_representation(instance)
        if instance.order.status != Order.Status.PAGADO:
            data["pickup_address"] = None
            data["pickup_schedule"] = None
        # V-0037 (F): el último reclamo del envío y lo que el comprador puede reportar hoy
        ultimo = _ultimo_reclamo(instance)
        data["claim"] = self.claim_serializer(ultimo).data if ultimo else None
        data["claim_reasons"] = [
            {"code": r, "label": Claim.Reason(r).label} for r in reclamo_service.motivos(instance)
        ]
        return data

    def get_proof_image_url(self, obj) -> str:
        return stored_file_url(obj.proof_image) if obj.proof_image else ""


class SellerShipmentSerializer(ShipmentSerializer):
    """El envío como lo ve el artista en «Mis ventas»: a quién y a dónde enviar, sin el código del comprador (se lo
    dicen al entregar)."""

    class Meta(ShipmentSerializer.Meta):
        fields = tuple(f for f in ShipmentSerializer.Meta.fields if f != "pickup_code")
        read_only_fields = fields

    def to_representation(self, instance):
        data = super().to_representation(instance)
        # Lo que el comprador puede reportar no es asunto del artista
        data.pop("claim_reasons")
        # Ley 1581: cerrada la venta, el artista ya no necesita cómo contactar ni dónde vive quien recibió. Le queda el
        # nombre y el municipio, como soporte de la venta; el comprador y la administración la siguen viendo
        if shipping_service.venta_cerrada(instance):
            for campo in ("recipient_phone", "address_line", "neighborhood", "instructions"):
                data[campo] = None
        return data


class MarkShippedSerializer(serializers.Serializer):
    carrier = serializers.ChoiceField(
        choices=Shipment.Carrier.choices, error_messages={"required": "Elige la transportadora.", "invalid_choice": "Elige la transportadora."}
    )
    tracking_number = serializers.CharField(
        max_length=80, trim_whitespace=True,
        error_messages={"required": "Escribe el número de guía.", "blank": "Escribe el número de guía."},
    )
    tracking_url = serializers.URLField(required=False, allow_blank=True, max_length=200)
    proof_image = serializers.FileField(required=False, validators=[IMAGE_UPLOAD])

    def validate_tracking_url(self, value):
        # Solo enlaces web: el comprador lo abre desde su pedido
        if value and not value.lower().startswith(("http://", "https://")):
            raise serializers.ValidationError("Escribe un enlace que empiece por http:// o https://.")
        return value


class DeliveryCodeSerializer(serializers.Serializer):
    code = serializers.CharField(
        max_length=12, trim_whitespace=True,
        error_messages={"required": "Escribe el código de entrega.", "blank": "Escribe el código de entrega."},
    )


# ---- Reclamos (V-0037, F) ----


def _ultimo_reclamo(envio: Shipment) -> Claim | None:
    """El reclamo más reciente del envío, con los reclamos ya precargados en las listas."""
    reclamos = list(envio.claims.all())
    return max(reclamos, key=lambda c: c.created_at) if reclamos else None


class ClaimSerializer(serializers.ModelSerializer):
    """Un reclamo como lo ven el comprador y el artista en su pedido o su venta."""

    reason_display = serializers.CharField(source="get_reason_display", read_only=True)
    status_display = serializers.CharField(source="get_status_display", read_only=True)
    refund_method_display = serializers.CharField(source="get_refund_method_display", read_only=True)
    photos = serializers.SerializerMethodField()
    amount = serializers.SerializerMethodField()

    class Meta:
        model = Claim
        fields = (
            "id",
            "reason",
            "reason_display",
            "description",
            "photos",
            "status",
            "status_display",
            "return_address",
            "returned_at",
            "decided_at",
            "decided_by",
            "decision_note",
            "refund_method",
            "refund_method_display",
            "refunded_at",
            "refund_reference",
            "amount",
            "created_at",
        )
        read_only_fields = fields

    def get_photos(self, obj) -> list[str]:
        # Las del comprador; las del artista van con su respuesta. Con las fotos precargadas, sin otra consulta
        return [stored_file_url(f.image) for f in obj.photos.all() if not f.from_artist]

    def get_amount(self, obj) -> str:
        return str(reclamo_service.monto(obj))


def _cuenta(claim: Claim) -> ClaimRefundAccount | None:
    try:
        return claim.refund_account
    except ClaimRefundAccount.DoesNotExist:
        return None


class BuyerClaimSerializer(ClaimSerializer):
    """El comprador ve además si le falta escribir la cuenta del reembolso y, ya escrita, solo sus últimos dígitos."""

    needs_refund_account = serializers.SerializerMethodField()
    refund_account = serializers.SerializerMethodField()

    class Meta(ClaimSerializer.Meta):
        fields = (*ClaimSerializer.Meta.fields, "needs_refund_account", "refund_account")
        read_only_fields = fields

    def get_needs_refund_account(self, obj) -> bool:
        return obj.status == Claim.Status.POR_REEMBOLSAR and obj.refund_method == Claim.RefundMethod.TRANSFERENCIA

    def get_refund_account(self, obj) -> str:
        cuenta = _cuenta(obj)
        return cuenta.cuenta() if cuenta else ""


class ArtistClaimSerializer(ClaimSerializer):
    """El artista ve además su respuesta, con sus fotos; el comprador no."""

    artist_photos = serializers.SerializerMethodField()

    class Meta(ClaimSerializer.Meta):
        fields = (*ClaimSerializer.Meta.fields, "artist_response", "artist_photos", "artist_responded_at")
        read_only_fields = fields

    def get_artist_photos(self, obj) -> list[str]:
        return [stored_file_url(f.image) for f in obj.photos.all() if f.from_artist]


ShipmentSerializer.claim_serializer = BuyerClaimSerializer
SellerShipmentSerializer.claim_serializer = ArtistClaimSerializer


class OpenClaimSerializer(serializers.Serializer):
    reason = serializers.ChoiceField(
        choices=Claim.Reason.choices, error_messages={"required": "Elige qué pasó.", "invalid_choice": "Elige qué pasó."}
    )
    description = serializers.CharField(
        max_length=1500, required=False, allow_blank=True, default="",
        error_messages={"max_length": "Cuéntalo en máximo 1500 caracteres."},
    )
    photos = serializers.ListField(
        child=serializers.FileField(validators=[IMAGE_UPLOAD]), required=False, default=list,
        max_length=reclamo_service.MAX_FOTOS,
        error_messages={"max_length": f"Puedes adjuntar hasta {reclamo_service.MAX_FOTOS} fotos."},
    )


class ArtistResponseSerializer(serializers.Serializer):
    response = serializers.CharField(
        max_length=1500, required=False, allow_blank=True, default="",
        error_messages={"max_length": "Cuéntalo en máximo 1500 caracteres."},
    )
    photos = serializers.ListField(
        child=serializers.FileField(validators=[IMAGE_UPLOAD]), required=False, default=list,
        max_length=reclamo_service.MAX_FOTOS_DEL_ARTISTA,
        error_messages={"max_length": f"Puedes adjuntar hasta {reclamo_service.MAX_FOTOS_DEL_ARTISTA} fotos."},
    )


class ReturnAddressSerializer(serializers.Serializer):
    address = serializers.CharField(
        max_length=255, trim_whitespace=True,
        error_messages={"required": "Escribe la dirección de devolución.", "blank": "Escribe la dirección de devolución."},
    )


class RefundAccountSerializer(PayoutAccountSerializer):
    """La cuenta del reembolso por transferencia: las mismas reglas que los datos de pago del artista."""

    class Meta(PayoutAccountSerializer.Meta):
        model = ClaimRefundAccount
        fields = tuple(f for f in PayoutAccountSerializer.Meta.fields if f != "updated_at")
        read_only_fields = ()


class ResolveClaimSerializer(serializers.Serializer):
    decision = serializers.ChoiceField(
        choices=(("COMPRADOR", "A favor del comprador"), ("ARTISTA", "A favor del artista")),
        error_messages={"required": "Elige a favor de quién.", "invalid_choice": "Elige a favor de quién."},
    )
    note = serializers.CharField(
        max_length=1000, trim_whitespace=True,
        error_messages={"required": "Escribe la razón de la decisión.", "blank": "Escribe la razón de la decisión."},
    )
    refund_method = serializers.ChoiceField(choices=Claim.RefundMethod.choices, required=False, allow_blank=True)
    refund_reference = serializers.CharField(max_length=120, required=False, allow_blank=True, default="")

    def validate(self, attrs):
        if attrs["decision"] == "COMPRADOR":
            if not attrs.get("refund_method"):
                raise serializers.ValidationError({"refund_method": "Elige cómo se reembolsa."})
            if attrs["refund_method"] == Claim.RefundMethod.WOMPI and not attrs["refund_reference"].strip():
                raise serializers.ValidationError({"refund_reference": "Escribe la referencia del reembolso en Wompi."})
        return attrs


class RegisterRefundSerializer(serializers.Serializer):
    refund_method = serializers.ChoiceField(
        choices=Claim.RefundMethod.choices,
        error_messages={"required": "Elige cómo se reembolsó.", "invalid_choice": "Elige cómo se reembolsó."},
    )
    refund_reference = serializers.CharField(
        max_length=120, trim_whitespace=True,
        error_messages={"required": "Escribe la referencia del reembolso.", "blank": "Escribe la referencia del reembolso."},
    )


class AdminClaimSerializer(ArtistClaimSerializer):
    """Un reclamo en el panel «Reclamos»: con el pedido, las dos partes y, en un retracto, cuántos días quedan de los
    30 para reembolsar."""

    order_id = serializers.UUIDField(source="shipment.order_id", read_only=True)
    buyer_name = serializers.CharField(source="shipment.order.buyer_name", read_only=True)
    artist_name = serializers.CharField(source="shipment.artist_name", read_only=True)
    refund_days_left = serializers.SerializerMethodField()
    refund_account_ready = serializers.SerializerMethodField()

    class Meta(ArtistClaimSerializer.Meta):
        fields = (*ArtistClaimSerializer.Meta.fields, "order_id", "buyer_name", "artist_name", "refund_days_left",
                  "refund_account_ready")
        read_only_fields = fields

    def get_refund_days_left(self, obj) -> int | None:
        if obj.reason != Claim.Reason.RETRACTO or obj.status not in (Claim.Status.ABIERTO, Claim.Status.POR_REEMBOLSAR):
            return None
        return reclamo_service.dias_para_reembolsar(obj)

    def get_refund_account_ready(self, obj) -> bool:
        return _cuenta(obj) is not None


class AdminClaimDetailSerializer(AdminClaimSerializer):
    """El detalle: el envío completo (la administración ve la dirección), el contacto de las dos partes y la cuenta
    del reembolso, que solo se ve aquí."""

    shipment = serializers.SerializerMethodField()
    buyer_email = serializers.CharField(source="shipment.order.buyer_email", read_only=True)
    artist_email = serializers.SerializerMethodField()
    refund_account = serializers.SerializerMethodField()

    class Meta(AdminClaimSerializer.Meta):
        fields = (*AdminClaimSerializer.Meta.fields, "shipment", "buyer_email", "artist_email", "refund_account")
        read_only_fields = fields

    def get_shipment(self, obj) -> dict:
        data = ShipmentSerializer(obj.shipment).data
        data.pop("claim")
        data.pop("claim_reasons")
        return data

    def get_artist_email(self, obj) -> str:
        return obj.shipment.seller.email if obj.shipment.seller else ""

    def get_refund_account(self, obj) -> dict | None:
        cuenta = _cuenta(obj)
        return RefundAccountSerializer(cuenta).data if cuenta else None
