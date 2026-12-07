from django.db import transaction
from django.db.models import Count, Exists, Max, OuterRef, Prefetch, Q, Subquery
from rest_framework import status, viewsets
from rest_framework.decorators import action
from rest_framework.exceptions import NotFound, ValidationError
from rest_framework.parsers import FormParser, JSONParser, MultiPartParser
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.artists.filters import ArtistProfileFilter
from apps.artists.models import ArtistProfile, ArtistService, Follow, PayoutAccount, PortfolioItem, WorkshopMember
from apps.artists.serializers import (
    PORTFOLIO_MAX_ITEMS,
    ArtistProfileSerializer,
    ArtistProfileSummarySerializer,
    PayoutAccountSerializer,
    PortfolioItemSerializer,
)
from apps.artworks.models import PUBLIC_ARTWORK_STATUSES
from apps.musicians.models import MusicianProfile
from apps.users.serializers import PublicUserSummarySerializer
from services import follow_service
from utils.list_cache import PublicListCacheMixin
from utils.opciones_filtro import valores_unicos
from utils.permissions import IsArtist, NotAdmin


class ArtistProfileViewSet(PublicListCacheMixin, viewsets.ModelViewSet):
    # El directorio sin sesión se cachea (#152); se invalida al guardar un perfil, un seguimiento o una obra
    # (ArtistsConfig.ready), que cambian los contadores
    list_cache_namespace = "artists"
    serializer_class = ArtistProfileSerializer
    lookup_field = "slug"
    # ?search= en el directorio de artistas (la web filtraba en el cliente porque se ignoraba)
    # RF42: los oficios y servicios del creador también se buscan
    search_fields = (
        "artistic_name", "user__first_name", "user__last_name", "discipline", "city", "bio", "services__name"
    )
    ordering_fields = ("artistic_name", "followers_count", "created_at")
    # V-0034: disciplina, ciudad, oficio y respaldo de Corpocarnaval
    filterset_class = ArtistProfileFilter

    def get_permissions(self):
        if self.action in {"list", "retrieve", "portfolio", "filter_options"}:
            return [AllowAny()]
        return super().get_permissions()

    def get_queryset(self):
        return self._with_stats(self._visible_profiles())

    def perform_destroy(self, instance):
        # El savepoint deja utilizable la transacción que envuelva esta llamada (llamadas anidadas, pruebas) si una
        # subasta viva o un pago en curso lo impide (409); en producción no hay transacción exterior
        with transaction.atomic():
            instance.delete()

    def _with_stats(self, qs):
        # Obras públicas, artistas que sigue y si el usuario lo sigue, en la misma consulta
        qs = qs.annotate(
            artworks_total=Count(
                "artworks",
                filter=Q(artworks__status__in=PUBLIC_ARTWORK_STATUSES, artworks__is_pilot_test=False),
                distinct=True,
            ),
            following_total=Count("user__following", distinct=True),
            # Su perfil de músico activo, si lo tiene: el perfil público muestra también sus obras musicales
            musician_slug_ann=Subquery(
                MusicianProfile.objects.filter(user=OuterRef("user"), is_active=True).values("slug")[:1]
            ),
        )
        user = self.request.user
        if user.is_authenticated:
            qs = qs.annotate(user_follows=Exists(Follow.objects.filter(artist=OuterRef("pk"), follower=user)))
        return qs

    @action(detail=False, methods=["get"], url_path="filter-options")
    def filter_options(self, request):
        """Los valores con que se puede filtrar el directorio (V-0034), sacados de los perfiles públicos: las
        disciplinas, las ciudades y los oficios, sin repetir (sin distinguir mayúsculas) y en orden alfabético."""
        visibles = ArtistProfile.objects.filter(is_public=True)
        return Response({
            "disciplines": valores_unicos(visibles.values_list("discipline", flat=True)),
            "cities": valores_unicos(visibles.values_list("city", flat=True)),
            "services": valores_unicos(ArtistService.objects.filter(artist__is_public=True).values_list("name", flat=True)),
        })

    @action(detail=False, methods=["get"], url_path="me")
    def me(self, request):
        """Perfil de artista del usuario autenticado (antes había que buscarlo en la lista)."""
        profile = self.get_queryset().first()
        if profile is None:
            return Response({"detail": "No tienes perfil de artista."}, status=status.HTTP_404_NOT_FOUND)
        return Response(self.get_serializer(profile).data)

    def _visible_profiles(self):
        qs = ArtistProfile.objects.select_related("user").prefetch_related(
            "services", Prefetch("members", queryset=WorkshopMember.objects.select_related("member_artist"))
        )
        public_actions = {"list", "retrieve", "portfolio", "filter_options"}
        if self.action in public_actions and not self.request.user.is_authenticated:
            return qs.filter(is_public=True)
        if self.action in public_actions:
            return qs.filter(is_public=True) | qs.filter(user=self.request.user)
        if self.action == "follow":
            # Se puede seguir cualquier perfil público (no solo el propio)
            return qs.filter(is_public=True)
        # update / partial_update / destroy / followers / me — solo el perfil propio
        return qs.filter(user=self.request.user)

    @action(detail=True, methods=["get"], url_path="portfolio")
    def portfolio(self, request, slug=None):
        """Portafolio multimedia del artista, en su orden. Público si el perfil lo es."""
        profile = self.get_object()
        items = profile.portfolio_items.all()
        return Response(PortfolioItemSerializer(items, many=True, context={"request": request}).data)

    @action(detail=True, methods=["get"], url_path="followers")
    def followers(self, request, slug=None):
        """Usuarios que siguen al artista. Solo visible para el dueño del perfil."""
        profile = self.get_object()
        follows = Follow.objects.filter(artist=profile).select_related("follower")
        users = [f.follower for f in follows]
        return Response(PublicUserSummarySerializer(users, many=True, context={"request": request}).data)

    # V-0035: seguir es de quien usa la plataforma; el administrador modera
    @action(detail=False, methods=["get"], url_path="following", permission_classes=[NotAdmin])
    def following(self, request):
        """Perfiles de artista que sigue el usuario autenticado."""
        follows = Follow.objects.filter(follower=request.user, artist__is_public=True).select_related("artist")
        profiles = [f.artist for f in follows]
        return Response(ArtistProfileSummarySerializer(profiles, many=True, context={"request": request}).data)

    @action(detail=True, methods=["post"], url_path="follow", permission_classes=[NotAdmin])
    @transaction.atomic
    def follow(self, request, slug=None):
        # Autenticación garantizada por get_permissions: sin sesión DRF responde 401 antes de llegar aquí
        profile = self.get_object()
        if profile.user_id == request.user.id:
            return Response({"detail": "No puedes seguir tu propio perfil."}, status=400)
        # También su perfil de músico, si lo tiene: es la misma persona (V-0032)
        if not follow_service.toggle_artist(request.user, profile):
            return Response({"detail": "Dejaste de seguir al artista.", "following": False})
        return Response({"detail": "Ahora sigues al artista.", "following": True}, status=status.HTTP_201_CREATED)


class MyPortfolioViewSet(viewsets.ModelViewSet):
    """Portafolio multimedia del artista autenticado (#70): subir, editar, borrar y reordenar sus elementos.

    Solo se ven y se cambian los elementos propios: los de otro artista responden 404."""

    serializer_class = PortfolioItemSerializer
    permission_classes = [IsAuthenticated]
    parser_classes = [MultiPartParser, FormParser, JSONParser]
    # Como mucho PORTFOLIO_MAX_ITEMS elementos: se devuelven todos, en su orden
    pagination_class = None
    http_method_names = ["get", "post", "patch", "delete"]

    def get_queryset(self):
        return PortfolioItem.objects.filter(artist__user=self.request.user)

    def _locked_artist(self):
        artist = ArtistProfile.objects.select_for_update().filter(user=self.request.user).first()
        if artist is None:
            raise NotFound("No tienes perfil de artista.")
        return artist

    @transaction.atomic
    def perform_create(self, serializer):
        # El perfil bloqueado ordena las subidas simultáneas: el límite y la posición no se pisan
        artist = self._locked_artist()
        items = artist.portfolio_items.all()
        if items.count() >= PORTFOLIO_MAX_ITEMS:
            raise ValidationError({"detail": f"Tu portafolio admite hasta {PORTFOLIO_MAX_ITEMS} elementos."})
        last = items.aggregate(last=Max("position"))["last"]
        serializer.save(artist=artist, position=0 if last is None else last + 1)

    @action(detail=False, methods=["post"], url_path="reorder")
    @transaction.atomic
    def reorder(self, request):
        """Nuevo orden con la lista de ids (`{"ids": [...]}`): todos los elementos propios, cada uno una vez."""
        artist = self._locked_artist()
        items = {str(item.id): item for item in artist.portfolio_items.all()}
        ids = request.data.get("ids")
        if not isinstance(ids, list) or sorted(str(i) for i in ids) != sorted(items):
            raise ValidationError({"ids": ["Envía todos los elementos de tu portafolio, cada uno una vez."]})
        ordered = [items[str(i)] for i in ids]
        for position, item in enumerate(ordered):
            item.position = position
        PortfolioItem.objects.bulk_update(ordered, ["position"])
        return Response(self.get_serializer(ordered, many=True).data)


class MyPayoutAccountAPIView(APIView):
    """Datos de pago del artista autenticado (#480). Solo él los ve y los cambia aquí; completos, también un
    administrador en «Pagos a artistas». Un artista sin datos todavía recibe 404; otro rol, 403 (V-0035)."""

    permission_classes = [IsArtist]

    def _artist(self, request):
        artist = ArtistProfile.objects.filter(user=request.user).first()
        if artist is None:
            raise NotFound("No tienes perfil de artista.")
        return artist

    def get(self, request):
        account = PayoutAccount.objects.filter(artist=self._artist(request)).first()
        if account is None:
            raise NotFound("Aún no registras tus datos de pago.")
        return Response(PayoutAccountSerializer(account).data)

    def put(self, request):
        artist = self._artist(request)
        serializer = PayoutAccountSerializer(PayoutAccount.objects.filter(artist=artist).first(), data=request.data)
        serializer.is_valid(raise_exception=True)
        serializer.save(artist=artist)
        return Response(serializer.data)
