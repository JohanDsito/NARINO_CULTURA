from django.conf import settings
from django.utils import formats, timezone
from rest_framework import serializers

from apps.payments.models import Payout, Transaction


class PaymentInitiateSerializer(serializers.Serializer):
    order_id = serializers.UUIDField()


class TransactionSerializer(serializers.ModelSerializer):
    class Meta:
        model = Transaction
        fields = (
            "id",
            "order",
            "wompi_transaction_id",
            "amount",
            "currency",
            "status",
            "payment_method",
            "receipt_url",
            "created_at",
        )
        read_only_fields = fields



class PayoutSerializer(serializers.ModelSerializer):
    """Una liquidación como la ve el artista en «Mis pagos»."""

    order_reference = serializers.SerializerMethodField()
    order_type = serializers.CharField(source="order.order_type", read_only=True)
    artworks = serializers.SerializerMethodField()
    status_display = serializers.CharField(source="get_status_display", read_only=True)
    hold_reason = serializers.SerializerMethodField()

    class Meta:
        model = Payout
        fields = (
            "id",
            "order_id",
            "order_reference",
            "order_type",
            "artworks",
            "gross_amount",
            "commission_percent",
            "commission_amount",
            "shipping_amount",
            "net_amount",
            "status",
            "status_display",
            "release_at",
            "hold_reason",
            "paid_at",
            "transfer_reference",
            "created_at",
        )
        read_only_fields = fields

    def get_hold_reason(self, obj) -> str:
        """Por qué una liquidación sigue retenida, en palabras del artista («Mis pagos»)."""
        if obj.status != Payout.Status.RETENIDA:
            return ""
        if obj.release_at is None:
            return f"Se libera {settings.PAYOUT_HOLD_BUSINESS_DAYS} días hábiles después de que el comprador reciba la obra."
        fecha = formats.date_format(obj.release_at, r"j \d\e F").lower()
        return f"Se libera el {fecha}, si no hay reclamos."

    def get_order_reference(self, obj) -> str:
        return str(obj.order_id)[:8].upper()

    def get_artworks(self, obj) -> list[str]:
        # Los renglones vienen precargados (prefetch de order__items): solo los de este artista
        return sorted(item.artwork_title for item in obj.order.items.all() if item.seller_id == obj.artist_id)


class AdminPayoutSerializer(PayoutSerializer):
    """En «Pagos a artistas» el administrador ve a quién y adónde transferir: los datos de pago completos."""

    artist = serializers.SerializerMethodField()
    payout_account = serializers.SerializerMethodField()

    class Meta(PayoutSerializer.Meta):
        fields = (*PayoutSerializer.Meta.fields, "artist", "payout_account", "registered_at")
        read_only_fields = fields

    def get_artist(self, obj) -> dict:
        artist = obj.artist
        return {
            "id": str(artist.id) if artist else None,
            "name": obj.artist_name,
            "email": artist.email if artist else "",
        }

    def get_payout_account(self, obj) -> dict | None:
        from apps.artists.serializers import PayoutAccountSerializer

        profile = getattr(obj.artist, "artistprofile", None)
        account = getattr(profile, "payout_account", None)
        return PayoutAccountSerializer(account).data if account else None


class MarkPayoutPaidSerializer(serializers.Serializer):
    paid_at = serializers.DateField()
    transfer_reference = serializers.CharField(max_length=120, trim_whitespace=True)

    def validate_paid_at(self, value):
        if value > timezone.localdate():
            raise serializers.ValidationError("La fecha de pago no puede ser posterior a hoy.")
        return value
