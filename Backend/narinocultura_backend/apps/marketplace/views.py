from django.db.models import Prefetch
from rest_framework import generics, status
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.marketplace.models import Cart, CartItem, Favorite, Order, OrderItem
from apps.marketplace.serializers import (
    CartItemAddSerializer,
    CartSerializer,
    CheckoutSerializer,
    FavoriteSerializer,
    FavoriteToggleSerializer,
    OrderSerializer,
    SaleSerializer,
)
from services import pilot_purchase
from services.auction_service import AuctionService
from services.marketplace_service import MarketplaceService
from utils.permissions import NotAdmin


class CartAPIView(APIView):
    permission_classes = [NotAdmin]

    def get(self, request):
        cart = MarketplaceService.get_or_create_cart(user=request.user)
        cart = (
            Cart.objects.prefetch_related(
                Prefetch("items", queryset=CartItem.objects.select_related("artwork", "artwork__artist"))
            )
            .get(pk=cart.pk)
        )
        serializer = CartSerializer(cart, context={"request": request})
        return Response(serializer.data)


class CartItemsAPIView(APIView):
    permission_classes = [NotAdmin]

    def post(self, request):
        serializer = CartItemAddSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        try:
            MarketplaceService.add_to_cart(user=request.user, artwork_id=serializer.validated_data["artwork_id"])
        except ValueError as e:
            return Response({"detail": str(e)}, status=400)
        return Response({"detail": "Obra agregada al carrito."}, status=status.HTTP_201_CREATED)

    def delete(self, request):
        serializer = CartItemAddSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        try:
            MarketplaceService.remove_from_cart(user=request.user, artwork_id=serializer.validated_data["artwork_id"])
        except ValueError as e:
            return Response({"detail": str(e)}, status=400)
        return Response({"detail": "Obra eliminada del carrito."})


class FavoritesAPIView(APIView):
    permission_classes = [NotAdmin]

    def get(self, request):
        qs = Favorite.objects.select_related("artwork", "artwork__artist").filter(user=request.user)
        # Las obras de prueba del piloto (V-0036) solo se ven en favoritos mientras la cuenta está en una sesión
        if not pilot_purchase.en_sesion_activa(request.user):
            qs = qs.exclude(artwork__is_pilot_test=True)
        return Response(FavoriteSerializer(qs, many=True, context={"request": request}).data)

    def post(self, request):
        serializer = FavoriteToggleSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        artwork_id = serializer.validated_data["artwork_id"]
        fav, created = Favorite.objects.get_or_create(user=request.user, artwork_id=artwork_id)
        if not created:
            return Response({"detail": "Ya está en favoritos."}, status=400)
        return Response({"detail": "Agregado a favoritos."}, status=status.HTTP_201_CREATED)

    def delete(self, request):
        serializer = FavoriteToggleSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        deleted, _ = Favorite.objects.filter(user=request.user, artwork_id=serializer.validated_data["artwork_id"]).delete()
        if not deleted:
            return Response({"detail": "No está en favoritos."}, status=400)
        return Response({"detail": "Eliminado de favoritos."})


class CheckoutAPIView(APIView):
    permission_classes = [NotAdmin]

    def post(self, request):
        serializer = CheckoutSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        try:
            order = MarketplaceService.checkout(user=request.user, order_type=serializer.validated_data["order_type"])
        except ValueError as e:
            return Response({"detail": str(e)}, status=400)
        return Response({"order_id": str(order.id), "total_amount": str(order.total_amount)}, status=status.HTTP_201_CREATED)


class OrdersAPIView(generics.ListAPIView):
    permission_classes = [NotAdmin]
    serializer_class = OrderSerializer

    def get_queryset(self):
        return (
            Order.objects.select_related("buyer", "auction_second_offer")
            .prefetch_related("items", "items__artwork", "items__artwork__artist", "transactions")
            .filter(buyer=self.request.user)
        )


class OrderDetailAPIView(generics.RetrieveAPIView):
    """GET /marketplace/orders/{id}/: una orden del comprador autenticado. El administrador ve cualquiera: es soporte y
    moderación, no compra (V-0035)."""

    serializer_class = OrderSerializer

    def get_queryset(self):
        qs = Order.objects.select_related("buyer", "auction_second_offer").prefetch_related("items", "items__artwork", "items__artwork__artist", "transactions")
        if getattr(self.request.user, "role", None) == "ADMINISTRADOR":
            return qs
        return qs.filter(buyer=self.request.user)


class DeclineAuctionOfferAPIView(APIView):
    """POST: «No me interesa» (#508). El segundo postor rechaza la obra que se le ofreció; vuelve al catálogo."""

    permission_classes = [NotAdmin]

    def post(self, request, pk):
        try:
            order = AuctionService.decline_second_offer(order_id=pk, user=request.user)
        except LookupError as e:
            return Response({"detail": str(e)}, status=status.HTTP_404_NOT_FOUND)
        except ValueError as e:
            return Response({"detail": str(e)}, status=status.HTTP_400_BAD_REQUEST)
        return Response(OrderSerializer(order, context={"request": request}).data)


class SalesAPIView(generics.ListAPIView):
    """Ventas del artista autenticado: cada orden trae solo sus obras y su subtotal (seller_amount)."""

    serializer_class = SaleSerializer

    def get_queryset(self):
        own_items = OrderItem.objects.filter(seller=self.request.user).select_related("artwork", "artwork__artist")
        return (
            Order.objects.select_related("buyer")
            .prefetch_related(Prefetch("items", queryset=own_items, to_attr="seller_items"))
            .filter(items__seller=self.request.user, status=Order.Status.PAGADO, is_pilot_test=False)
            .distinct()
        )
