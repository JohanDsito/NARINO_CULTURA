from decimal import Decimal

from django.conf import settings
from django.core.cache import cache
from django.db import transaction
from django.db.models import F, Q
from django.utils.decorators import method_decorator
from django.views.decorators.cache import cache_page
from rest_framework import status, viewsets
from rest_framework.decorators import action
from rest_framework.exceptions import ValidationError
from rest_framework.permissions import AllowAny
from rest_framework.response import Response
from rest_framework.throttling import UserRateThrottle

from apps.artists.models import ArtistProfile
from apps.artworks.filters import ArtworkFilter
from apps.artworks.models import PUBLIC_ARTWORK_STATUSES, Artwork, Category
from apps.artworks.permissions import IsArtworkOwnerOrReadOnly
from apps.artworks.serializers import (
    ArtworkAIEnhanceSerializer,
    ArtworkAISuggestionSerializer,
    ArtworkSerializer,
    CategorySerializer,
)
from apps.events.serializers import EventSerializer
from apps.musicians.models import MusicianFollower
from apps.musicians.serializers import RecommendedMusicSerializer
from apps.notifications.models import NotificationLog
from apps.users.models import User
from services import aceptacion_legal, auditoria, datos_para_vender, pilot_purchase
from services.ai_service import AIService
from services.notification_service import NotificationService
from services.recommendations import parse_recent_categories, recommend_artworks, recommend_events, recommend_music
from utils.http import client_ip
from utils.list_cache import PublicListCacheMixin
from utils.permissions import IsAdmin
from utils.throttling import AIBurstThrottle


class CategoryViewSet(viewsets.ReadOnlyModelViewSet):
    queryset = Category.objects.all()
    serializer_class = CategorySerializer
    permission_classes = [AllowAny]
    lookup_field = "slug"

    @method_decorator(cache_page(60 * 60))  # 1 hour — categories rarely change
    def list(self, request, *args, **kwargs):
        return super().list(request, *args, **kwargs)


class ArtworkViewSet(PublicListCacheMixin, viewsets.ModelViewSet):
    # El catálogo sin sesión se cachea (#152); solo `list`: las recomendaciones dependen de la persona. Se invalida
    # al guardar una obra, sus imágenes, su artista o una categoría (ArtistsConfig.ready)
    list_cache_namespace = "artworks"
    serializer_class = ArtworkSerializer
    permission_classes = [IsArtworkOwnerOrReadOnly]
    filterset_class = ArtworkFilter
    search_fields = ("title", "description", "technique", "material")
    ordering_fields = ("created_at", "price", "views_count")

    def get_queryset(self):
        qs = (
            Artwork.objects.select_related("artist", "artist__user", "category")
            .prefetch_related("images")
        )
        user = self.request.user
        artist_slug = self.request.query_params.get("artist")
        public_statuses = PUBLIC_ARTWORK_STATUSES

        # Ver, editar y borrar una obra: el catálogo público más las propias (también las inactivas)
        if self.action != "list" and user.is_authenticated:
            return qs.filter(Q(status__in=public_statuses) | Q(artist__user=user))

        if artist_slug:
            qs = qs.filter(artist__slug=artist_slug)
            if user.is_authenticated and ArtistProfile.objects.filter(
                user=user, slug=artist_slug
            ).exists():
                return qs
            return qs.filter(status__in=public_statuses).reales()

        if self.request.query_params.get("mine") == "true" and user.is_authenticated:
            profile = ArtistProfile.objects.filter(user=user).first()
            if profile:
                return qs.filter(artist=profile)
            return qs.none()

        # Las obras de prueba del piloto (V-0036) no salen en el catálogo, pero se abren con el enlace: así llega el
        # participante. El administrador sí las ve en la lista, para marcarlas y desmarcarlas en «Obras» del panel
        qs = qs.filter(status__in=public_statuses)
        if self.action == "list" and getattr(user, "role", None) != User.Role.ADMINISTRADOR:
            return qs.reales()
        return qs

    @transaction.atomic
    def perform_create(self, serializer):
        profile = ArtistProfile.objects.filter(user=self.request.user).first()
        if not profile:
            raise ValidationError({"detail": "Perfil de artista no encontrado."})
        # V-0037 (G): sin las versiones vigentes de los Términos y la privacidad no se publica, tampoco en el piloto
        aceptacion_legal.exigir(self.request.user)
        # V-0037: toda obra se sube para venderla; sin datos de pago y envíos no se podría comprar. En una sesión del
        # piloto (la T3) no se exige nada: la obra nace de prueba, no se compra y no llega al catálogo real. Si después
        # se publica o se subasta, aplican las reglas de las obras de prueba (sin datos de pago, con envíos)
        en_el_piloto = pilot_purchase.en_sesion_activa(self.request.user)
        if not en_el_piloto:
            datos_para_vender.exigir(profile)
        serializer.save(artist=profile, is_pilot_test=en_el_piloto)
        cache.delete_pattern("*.artworks*") if hasattr(cache, "delete_pattern") else None

    @transaction.atomic
    def perform_update(self, serializer):
        # La fila bloqueada fija el precio anterior aunque dos ediciones lleguen a la vez
        locked = Artwork.objects.select_for_update().get(pk=serializer.instance.pk)
        old_price = locked.price
        # Una obra en subasta no cambia de título ni de precio: quienes pujan vieron esos datos
        data = serializer.validated_data
        if locked.status == Artwork.Status.EN_SUBASTA and (
            data.get("title", locked.title) != locked.title or data.get("price", locked.price) != locked.price
        ):
            raise ValidationError(
                {"detail": "La obra está en subasta: no se puede cambiar su título ni su precio hasta que termine."}
            )
        artwork = serializer.save()
        # Solo una obra a la venta que baja de precio avisa a quienes la tienen en favoritos, y solo si el
        # precio nuevo queda por debajo de todo lo ya anunciado (subir y volver a bajar no repite el aviso)
        if (
            artwork.status == Artwork.Status.DISPONIBLE
            and artwork.price < old_price
            and artwork.price < self._lowest_announced_price(artwork, default=old_price)
        ):
            NotificationService.send(
                "ARTWORK_PRICE_DROP",
                {"artwork_id": str(artwork.id), "old_price": str(old_price), "new_price": str(artwork.price)},
                user=self.request.user,
            )

    def perform_destroy(self, instance):
        # El savepoint deja utilizable la transacción que envuelva esta llamada (llamadas anidadas, pruebas) si una
        # subasta viva o un pago en curso lo impide (409); en producción no hay transacción exterior
        with transaction.atomic():
            instance.delete()

    @staticmethod
    def _lowest_announced_price(artwork, *, default):
        announced = NotificationLog.objects.filter(
            notification_type="ARTWORK_PRICE_DROP", payload__artwork_id=str(artwork.id)
        ).values_list("payload__new_price", flat=True)
        return min((Decimal(price) for price in announced), default=default)

    def retrieve(self, request, *args, **kwargs):
        instance = self.get_object()
        # Una vista por usuario (o por IP si es anónimo) cada ARTWORK_VIEW_WINDOW_SECONDS:
        # recargar la página no infla views_count. cache.add solo escribe si la clave no existe.
        viewer = f"u{request.user.id}" if request.user.is_authenticated else f"ip{client_ip(request)}"
        # Las vistas de una obra de prueba del piloto no cuentan (V-0036)
        if not instance.is_pilot_test and cache.add(
            f"artwork-view:{instance.id}:{viewer}", 1, timeout=settings.ARTWORK_VIEW_WINDOW_SECONDS
        ):
            Artwork.objects.filter(id=instance.id).update(views_count=F("views_count") + 1)
            instance.views_count += 1
        return Response(self.get_serializer(instance).data)

    @action(detail=False, methods=["get"], url_path="recommendations", permission_classes=[AllowAny])
    def recommendations(self, request):
        """RF31: obras, eventos y música (V-0033) recomendados por reglas (services/recommendations.py), con el motivo
        de cada uno. ?categories=3,1 y ?genres=2,5 traen las categorías y los géneros que la persona consultó hace
        poco: el cliente los recuerda en el dispositivo y el servidor no los guarda."""
        recent = parse_recent_categories(request.query_params.get("categories"))
        recent_genres = parse_recent_categories(request.query_params.get("genres"))
        context = self.get_serializer_context()
        music = recommend_music(request.user, recent_genres)
        # A quién sigue, en una sola consulta para todas las tarjetas
        context["seguidos"] = (
            set(
                MusicianFollower.objects.filter(
                    user=request.user, musician_id__in=[r.item.musician_id for r in music]
                ).values_list("musician_id", flat=True)
            )
            if request.user.is_authenticated
            else set()
        )
        return Response({
            "artworks": [
                {**ArtworkSerializer(r.item, context=context).data, "recommendation_reason": r.reason}
                for r in recommend_artworks(request.user, recent)
            ],
            "events": [
                {**EventSerializer(r.item, context=context).data, "recommendation_reason": r.reason}
                for r in recommend_events(request.user)
            ],
            "music": [
                {**RecommendedMusicSerializer(r.item, context=context).data, "recommendation_reason": r.reason}
                for r in music
            ],
        })

    @action(detail=True, methods=["delete"], url_path="delete", permission_classes=[IsAdmin])
    def admin_delete(self, request, pk=None):
        artwork = Artwork.objects.filter(id=pk).first()
        if not artwork:
            return Response({"detail": "Obra no encontrada."}, status=404)
        # Con su propio savepoint: si un pago en curso lo impide (409), la transacción de fuera sigue utilizable
        # y el registro de auditoría se deshace con el borrado
        with transaction.atomic():
            auditoria.registrar(request.user, auditoria.Accion.OBRA_ELIMINADA, artwork)
            artwork.delete()
        return Response(status=204)

    @action(
        detail=True, methods=["post"], url_path="ai-enhance",
        throttle_classes=[AIBurstThrottle, UserRateThrottle],
    )
    @transaction.atomic
    def ai_enhance(self, request, pk=None):
        artwork = self.get_object()
        serializer = ArtworkAIEnhanceSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        try:
            result = AIService.enhance_artwork(
                artwork=artwork, regenerate_description=serializer.validated_data["regenerate_description"]
            )
        except RuntimeError as e:
            return Response({"detail": str(e)}, status=400)
        return Response(result, status=status.HTTP_200_OK)

    @action(detail=True, methods=["post"], url_path="ai-suggestion")
    @transaction.atomic
    def ai_suggestion(self, request, pk=None):
        """La descripción sugerida con IA (#S2): con `accept` pasa a ser la descripción de la obra; sin él se descarta.
        Nunca reemplaza sola la del artista."""
        artwork = self.get_object()
        serializer = ArtworkAISuggestionSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        sugerida = artwork.ai_description.strip()
        if not sugerida:
            return Response({"detail": "Esta obra no tiene una descripción sugerida."}, status=400)
        if serializer.validated_data["accept"]:
            artwork.description = sugerida
        artwork.ai_description = ""
        artwork.save(update_fields=["description", "ai_description", "updated_at"])
        return Response(ArtworkSerializer(artwork, context=self.get_serializer_context()).data)

