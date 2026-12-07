from django.conf import settings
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
    OrderDeliverySerializer,
    OrderFiltersSerializer,
    OrderSerializer,
    QuoteSerializer,
    SaleSerializer,
)
from apps.shipping.models import Shipment
from services import aceptacion_legal, pilot_purchase, shipping_service
from services.auction_service import AuctionService
from services.marketplace_service import MarketplaceService
from utils.permissions import NotAdmin


def _ordenes():
    """Las órdenes con lo que muestra su serializer: renglones, pagos y envíos, sin una consulta por orden."""
    return Order.objects.select_related("buyer", "auction_second_offer").prefetch_related(
        "items", "items__artwork", "items__artwork__artist", "transactions", "shipments",
        # V-0037 (F): el reclamo de cada envío, con sus fotos y la cuenta del reembolso
        "shipments__claims__photos", "shipments__claims__refund_account",
    )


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
        # V-0037 (G): sin las versiones vigentes de los Términos y la privacidad no se compra
        aceptacion_legal.exigir(request.user)
        serializer = CheckoutSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        datos = serializer.validated_data
        try:
            order = MarketplaceService.checkout(
                user=request.user,
                order_type=datos["order_type"],
                address_id=datos.get("address_id"),
                deliveries=datos.get("deliveries"),
                expected_total=datos.get("expected_total"),
                terms_version=settings.TERMS_VERSION,
            )
        except shipping_service.TotalChangedError as e:
            return Response({"detail": str(e), "total": f"{e.total:.2f}"}, status=status.HTTP_409_CONFLICT)
        except ValueError as e:
            return Response({"detail": str(e)}, status=400)
        return Response({"order_id": str(order.id), "total_amount": str(order.total_amount)}, status=status.HTTP_201_CREATED)


class QuoteAPIView(APIView):
    """POST /marketplace/quote/ (V-0037): el carrito por artista con sus formas de entrega y, si se eligió cada una,
    el envío y el total. El servidor calcula la zona y el costo; no reserva nada."""

    permission_classes = [NotAdmin]

    def post(self, request):
        serializer = QuoteSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        try:
            data = MarketplaceService.quote(
                user=request.user,
                address_id=serializer.validated_data.get("address_id"),
                deliveries=serializer.validated_data.get("deliveries"),
            )
        except ValueError as e:
            return Response({"detail": str(e)}, status=400)
        return Response(data)


class OrdersAPIView(generics.ListAPIView):
    """GET /marketplace/orders/: los pedidos de quien compra, lo más reciente primero. HU-24: `?status=` y los días
    `?date_from=` y `?date_to=` (AAAA-MM-DD, incluidos); un filtro mal escrito responde 400."""

    permission_classes = [NotAdmin]
    serializer_class = OrderSerializer

    def get_queryset(self):
        filtros = OrderFiltersSerializer(data=self.request.query_params)
        filtros.is_valid(raise_exception=True)
        datos = filtros.validated_data
        qs = _ordenes().filter(buyer=self.request.user)
        if "status" in datos:
            qs = qs.filter(status=datos["status"])
        if "date_from" in datos:
            qs = qs.filter(created_at__date__gte=datos["date_from"])
        if "date_to" in datos:
            qs = qs.filter(created_at__date__lte=datos["date_to"])
        return qs


class OrderDetailAPIView(generics.RetrieveAPIView):
    """GET /marketplace/orders/{id}/: una orden del comprador autenticado. El administrador ve cualquiera: es soporte y
    moderación, no compra (V-0035)."""

    serializer_class = OrderSerializer

    def get_queryset(self):
        qs = _ordenes()
        if getattr(self.request.user, "role", None) == "ADMINISTRADOR":
            return qs
        return qs.filter(buyer=self.request.user)


class OrderQuoteAPIView(APIView):
    """POST /marketplace/orders/{id}/quote/ (V-0037): las formas de entrega de una subasta ganada y su total."""

    permission_classes = [NotAdmin]

    def post(self, request, pk):
        serializer = QuoteSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        try:
            data = MarketplaceService.quote_order(
                user=request.user,
                order_id=pk,
                address_id=serializer.validated_data.get("address_id"),
                deliveries=serializer.validated_data.get("deliveries"),
            )
        except LookupError as e:
            return Response({"detail": str(e)}, status=status.HTTP_404_NOT_FOUND)
        except ValueError as e:
            return Response({"detail": str(e)}, status=status.HTTP_400_BAD_REQUEST)
        return Response(data)


class OrderDeliveryAPIView(APIView):
    """PUT /marketplace/orders/{id}/delivery/ (V-0037): la entrega de una subasta ganada, antes de pagarla. El envío
    se suma al total; si cambió desde la cotización, 409 con el total nuevo."""

    permission_classes = [NotAdmin]

    def put(self, request, pk):
        aceptacion_legal.exigir(request.user)
        serializer = OrderDeliverySerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        datos = serializer.validated_data
        try:
            order = MarketplaceService.set_order_delivery(
                user=request.user,
                order_id=pk,
                address_id=datos.get("address_id"),
                deliveries=datos["deliveries"],
                expected_total=datos["expected_total"],
                terms_version=settings.TERMS_VERSION,
            )
        except LookupError as e:
            return Response({"detail": str(e)}, status=status.HTTP_404_NOT_FOUND)
        except shipping_service.TotalChangedError as e:
            return Response({"detail": str(e), "total": f"{e.total:.2f}"}, status=status.HTTP_409_CONFLICT)
        except ValueError as e:
            return Response({"detail": str(e)}, status=status.HTTP_400_BAD_REQUEST)
        order = _ordenes().get(id=order.id)
        return Response(OrderSerializer(order, context={"request": request}).data)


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
        own_shipments = Shipment.objects.filter(seller=self.request.user).prefetch_related("claims__photos")
        return (
            Order.objects.select_related("buyer")
            .prefetch_related(
                Prefetch("items", queryset=own_items, to_attr="seller_items"),
                # El monto de un reclamo suma los renglones de la orden que son de este artista
                "items",
                Prefetch("shipments", queryset=own_shipments, to_attr="seller_shipments"),
            )
            .filter(items__seller=self.request.user, status=Order.Status.PAGADO, is_pilot_test=False)
            .distinct()
        )
