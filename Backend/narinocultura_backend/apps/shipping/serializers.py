from decimal import Decimal

from rest_framework import serializers

from apps.marketplace.models import Order
from apps.shipping import divipola
from apps.shipping.models import Address, Shipment, ShippingSettings
from services import shipping_service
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
