
from decimal import Decimal

from django.core.exceptions import ObjectDoesNotExist
from rest_framework import serializers

from apps.marketplace.models import Cart, CartItem, Favorite, Order, OrderItem
from apps.shipping.models import DeliveryMethod
from apps.shipping.serializers import SellerShipmentSerializer, ShipmentSerializer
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
    # V-0037: la entrega de cada artista. Vacía en las órdenes de antes de la 1.15.0 y en una subasta sin entrega
    shipments = ShipmentSerializer(many=True, read_only=True)
    payment = serializers.SerializerMethodField()
    is_second_offer = serializers.SerializerMethodField()

    class Meta:
        model = Order
        fields = (
            "id", "buyer", "total_amount", "status", "order_type", "payment_due_at", "items", "shipments", "payment",
            "is_second_offer", "is_pilot_test", "created_at",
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
    # V-0037: a quién y a dónde enviar lo de este artista (prefetch `seller_shipments`); null en las ventas viejas
    shipment = serializers.SerializerMethodField()

    class Meta:
        model = Order
        fields = ("id", "buyer", "total_amount", "seller_amount", "status", "order_type", "items", "shipment", "created_at")
        read_only_fields = fields

    def get_shipment(self, obj) -> dict | None:
        return SellerShipmentSerializer(obj.seller_shipments[0]).data if obj.seller_shipments else None

    def get_seller_amount(self, obj) -> str:
        return str(sum((item.price for item in obj.seller_items), Decimal("0.00")))


class DeliveryChoiceSerializer(serializers.Serializer):
    artist_id = serializers.UUIDField()
    method = serializers.ChoiceField(choices=DeliveryMethod.choices)


class DeliveriesField(serializers.ListField):
    """La forma de entrega por artista, como lista en la API y como `{artist_id: método}` dentro del servicio."""

    child = DeliveryChoiceSerializer()

    def to_internal_value(self, data):
        elegidas = super().to_internal_value(data)
        artistas = [str(e["artist_id"]) for e in elegidas]
        if len(set(artistas)) != len(artistas):
            raise serializers.ValidationError("Elige una sola forma de entrega por artista.")
        return {str(e["artist_id"]): e["method"] for e in elegidas}


class OrderFiltersSerializer(serializers.Serializer):
    """HU-24: los filtros de «Mis pedidos». Las fechas son días (en la hora de Colombia) e incluyen los dos extremos."""

    status = serializers.ChoiceField(
        choices=Order.Status.choices, required=False, error_messages={"invalid_choice": "Ese estado no existe."},
    )
    date_from = serializers.DateField(required=False, error_messages={"invalid": "Escribe la fecha como AAAA-MM-DD."})
    date_to = serializers.DateField(required=False, error_messages={"invalid": "Escribe la fecha como AAAA-MM-DD."})

    def validate(self, attrs):
        if "date_from" in attrs and "date_to" in attrs and attrs["date_from"] > attrs["date_to"]:
            raise serializers.ValidationError({"date_to": "La fecha final no puede ser anterior a la inicial."})
        return attrs


class QuoteSerializer(serializers.Serializer):
    address_id = serializers.UUIDField(required=False, allow_null=True)
    deliveries = DeliveriesField(required=False)


class OrderDeliverySerializer(QuoteSerializer):
    deliveries = DeliveriesField()
    expected_total = serializers.DecimalField(max_digits=12, decimal_places=2)


class CheckoutSerializer(QuoteSerializer):
    # El carrito solo compra directo: las órdenes de subasta las crea el cierre de la subasta, con su plazo de pago
    order_type = serializers.ChoiceField(choices=[Order.Type.COMPRA_DIRECTA], default=Order.Type.COMPRA_DIRECTA)
    # El total que vio el comprador en el resumen: si ya no es el que cobra la plataforma, 409 con el nuevo
    expected_total = serializers.DecimalField(max_digits=12, decimal_places=2, required=False)


class CheckoutResultSerializer(serializers.Serializer):
    order_id = serializers.UUIDField()
    total_amount = serializers.DecimalField(max_digits=12, decimal_places=2)

