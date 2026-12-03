
from decimal import Decimal

from django.core.exceptions import ObjectDoesNotExist
from rest_framework import serializers

from apps.marketplace.models import Cart, CartItem, Favorite, Order, OrderItem
from utils.media import artwork_image_url


class ArtworkSummaryFieldsMixin(serializers.Serializer):
    """Datos de la obra para mostrar la tarjeta sin otra consulta: imagen y artista."""

    artwork_image_url = serializers.SerializerMethodField()
    artist_name = serializers.CharField(source="artwork.artist.artistic_name", read_only=True)
    artist_slug = serializers.CharField(source="artwork.artist.slug", read_only=True)

    def get_artwork_image_url(self, obj) -> str:
        return artwork_image_url(obj.artwork, self.context.get("request"))


class CartItemSerializer(ArtworkSummaryFieldsMixin, serializers.ModelSerializer):
    artwork_title = serializers.CharField(source="artwork.title", read_only=True)
    artwork_price = serializers.DecimalField(source="artwork.price", max_digits=12, decimal_places=2, read_only=True)
    artwork_status = serializers.CharField(source="artwork.status", read_only=True)

    class Meta:
        model = CartItem
        fields = (
            "id", "artwork", "artwork_title", "artwork_price", "artwork_status",
            "artwork_image_url", "artist_name", "artist_slug", "created_at",
        )
        read_only_fields = fields


class CartSerializer(serializers.ModelSerializer):
    items = CartItemSerializer(many=True, read_only=True)

    class Meta:
        model = Cart
        fields = ("id", "user", "items", "created_at", "updated_at")
        read_only_fields = ("id", "user", "items", "created_at", "updated_at")


class CartItemAddSerializer(serializers.Serializer):
    artwork_id = serializers.UUIDField()


class FavoriteSerializer(ArtworkSummaryFieldsMixin, serializers.ModelSerializer):
    artwork_title = serializers.CharField(source="artwork.title", read_only=True)
    artwork_price = serializers.DecimalField(source="artwork.price", max_digits=12, decimal_places=2, read_only=True)
    artwork_status = serializers.CharField(source="artwork.status", read_only=True)
    # Claves anteriores, que la web y la app ya leen
    artwork_id = serializers.UUIDField(source="artwork.id", read_only=True)
    title = serializers.CharField(source="artwork.title", read_only=True)

    class Meta:
        model = Favorite
        fields = (
            "id", "artwork", "artwork_id", "title", "artwork_title", "artwork_price", "artwork_status",
            "artwork_image_url", "artist_name", "artist_slug", "created_at",
        )
        read_only_fields = fields


class FavoriteToggleSerializer(serializers.Serializer):
    artwork_id = serializers.UUIDField()


class OrderItemSerializer(serializers.ModelSerializer):
    """Renglón de una orden. Funciona aunque la obra ya no exista: título y artista salen de la copia que
    guarda el renglón; la imagen y el enlace al artista solo están mientras la obra existe."""

    artwork_image_url = serializers.SerializerMethodField()
    artist_slug = serializers.SerializerMethodField()

    def get_artwork_image_url(self, obj) -> str:
        return artwork_image_url(obj.artwork, self.context.get("request")) if obj.artwork else ""

    def get_artist_slug(self, obj) -> str:
        return obj.artwork.artist.slug if obj.artwork else ""

    class Meta:
        model = OrderItem
        fields = ("id", "artwork", "artwork_title", "artwork_image_url", "artist_name", "artist_slug", "price")
        read_only_fields = fields


class OrderSerializer(serializers.ModelSerializer):
    items = OrderItemSerializer(many=True, read_only=True)
    payment = serializers.SerializerMethodField()
    is_second_offer = serializers.SerializerMethodField()

    class Meta:
        model = Order
        fields = (
            "id", "buyer", "total_amount", "status", "order_type", "payment_due_at", "items", "payment",
            "is_second_offer", "created_at",
        )
        read_only_fields = fields

    def get_is_second_offer(self, obj) -> bool:
        """La orden es la obra de una subasta ofrecida al segundo postor (#508): lleva «No me interesa»."""
        try:
            return obj.auction_second_offer is not None
        except ObjectDoesNotExist:
            return False

    def get_payment(self, obj) -> dict | None:
        """Último intento de pago de la orden con su comprobante de Wompi (si ya lo hay).

        La web y la app tienen el id de la orden, no el de la transacción: así no necesitan otra consulta."""
        transactions = sorted(obj.transactions.all(), key=lambda t: t.created_at, reverse=True)
        if not transactions:
            return None
        tx = transactions[0]
        return {
            "transaction_id": str(tx.id),
            "status": tx.status,
            "payment_method": tx.payment_method,
            "receipt_url": tx.receipt_url,
            "updated_at": tx.updated_at,
        }


class SaleSerializer(serializers.ModelSerializer):
    """Venta vista por un artista: solo sus obras de la orden y su subtotal.

    `items` y `seller_amount` salen de `seller_items`, un prefetch filtrado por artista
    (SalesAPIView). `total_amount` sigue siendo el total de la orden completa."""

    items = OrderItemSerializer(source="seller_items", many=True, read_only=True)
    seller_amount = serializers.SerializerMethodField()

    class Meta:
        model = Order
        fields = ("id", "buyer", "total_amount", "seller_amount", "status", "order_type", "items", "created_at")
        read_only_fields = fields

    def get_seller_amount(self, obj) -> str:
        return str(sum((item.price for item in obj.seller_items), Decimal("0.00")))


class CheckoutSerializer(serializers.Serializer):
    # El carrito solo compra directo: las órdenes de subasta las crea el cierre de la subasta, con su plazo de pago
    order_type = serializers.ChoiceField(choices=[Order.Type.COMPRA_DIRECTA], default=Order.Type.COMPRA_DIRECTA)


class CheckoutResultSerializer(serializers.Serializer):
    order_id = serializers.UUIDField()
    total_amount = serializers.DecimalField(max_digits=12, decimal_places=2)

