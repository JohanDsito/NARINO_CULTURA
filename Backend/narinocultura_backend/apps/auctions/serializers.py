from django.conf import settings
from rest_framework import serializers

from apps.auctions.models import Auction, Bid
from services.auction_service import revisar_duracion
from utils.media import artwork_image_url, public_name


class AuctionSerializer(serializers.ModelSerializer):
    artwork_id = serializers.UUIDField(source="artwork.id", read_only=True)
    payment_order_id = serializers.SerializerMethodField()
    # Datos para pintar la tarjeta de la subasta sin buscar la obra aparte (app móvil y web)
    artwork_title = serializers.CharField(source="artwork.title", read_only=True)
    artwork_image_url = serializers.SerializerMethodField()
    artist_name = serializers.CharField(source="artwork.artist.artistic_name", read_only=True)
    bids_count = serializers.SerializerMethodField()
    # La puja más baja que se acepta ahora y la regla que la calcula (HU-27): la web y la app la muestran y validan
    minimum_bid = serializers.SerializerMethodField()
    min_increment_pct = serializers.SerializerMethodField()

    class Meta:
        model = Auction
        fields = (
            "id",
            "artwork",
            "artwork_id",
            "artwork_title",
            "artwork_image_url",
            "artist_name",
            "bids_count",
            "seller",
            "base_price",
            "current_price",
            "minimum_bid",
            "min_increment_pct",
            "highest_bidder",
            "status",
            "starts_at",
            "ends_at",
            "winner",
            "payment_order_id",
            "second_offer_status",
            "created_at",
            "updated_at",
        )
        read_only_fields = (
            "id", "seller", "current_price", "highest_bidder", "status", "winner", "second_offer_status", "created_at",
            "updated_at",
        )

    def get_artwork_image_url(self, obj) -> str:
        return artwork_image_url(obj.artwork, self.context.get("request"))

    def get_bids_count(self, obj) -> int:
        # Anotado en AuctionViewSet.get_queryset; si no, se cuenta aquí
        return obj.bids_total if hasattr(obj, "bids_total") else obj.bids.count()

    def get_minimum_bid(self, obj) -> str:
        from services.auction_service import AuctionService

        return str(AuctionService.minimum_bid(obj))

    def get_min_increment_pct(self, obj) -> str:
        return str(settings.AUCTION_MIN_INCREMENT_PCT)

    def get_payment_order_id(self, obj) -> str | None:
        # Solo el ganador ve la orden que debe pagar; si se le ofreció al segundo postor (#508), él ve la suya
        request = self.context.get("request")
        user = getattr(request, "user", None)
        if not (user and user.is_authenticated):
            return None
        if obj.payment_order_id and user.id == obj.winner_id:
            return str(obj.payment_order_id)
        if obj.second_offer_order_id and user.id == obj.second_offer_to_id:
            return str(obj.second_offer_order_id)
        return None

    def validate(self, attrs):
        # En una edición parcial, las fechas que no se envían se toman de la subasta guardada; al crear, las dos son
        # obligatorias, así que siempre hay dos fechas que revisar
        starts_at = attrs.get("starts_at", getattr(self.instance, "starts_at", None))
        ends_at = attrs.get("ends_at", getattr(self.instance, "ends_at", None))
        base_price = attrs.get("base_price")
        try:
            revisar_duracion(starts_at, ends_at)
        except ValueError as e:
            raise serializers.ValidationError(str(e)) from e
        if base_price is not None and base_price <= 0:
            raise serializers.ValidationError("El precio base debe ser mayor que 0.")
        return attrs


class BidCreateSerializer(serializers.Serializer):
    amount = serializers.DecimalField(max_digits=12, decimal_places=2)


class BidSerializer(serializers.ModelSerializer):
    class Meta:
        model = Bid
        fields = ("id", "auction", "bidder", "amount", "created_at")
        read_only_fields = fields


class BidHistorySerializer(serializers.ModelSerializer):
    """Puja del historial público: nombre visible del postor, sin datos personales."""

    bidder_name = serializers.SerializerMethodField()
    is_mine = serializers.SerializerMethodField()

    class Meta:
        model = Bid
        fields = ("id", "amount", "bidder_name", "is_mine", "created_at")
        read_only_fields = fields

    def get_bidder_name(self, obj) -> str:
        return public_name(obj.bidder)

    def get_is_mine(self, obj) -> bool:
        request = self.context.get("request")
        return bool(request and request.user.is_authenticated and obj.bidder_id == request.user.id)
