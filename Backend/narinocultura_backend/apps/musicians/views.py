import uuid

from django.db import transaction
from django.db.models import Avg, Count, Exists, F, OuterRef, Q
from django_filters.rest_framework import DjangoFilterBackend
from rest_framework import filters, status, viewsets
from rest_framework.decorators import action
from rest_framework.exceptions import NotFound, ValidationError
from rest_framework.permissions import AllowAny, IsAuthenticated, IsAuthenticatedOrReadOnly
from rest_framework.response import Response

from apps.musicians.filters import MusicianProfileFilter
from apps.musicians.models import MusicalWork, MusicGenre, MusicianFollower, MusicianProfile
from apps.musicians.serializers import (
    MusicalWorkCatalogSerializer,
    MusicalWorkSerializer,
    MusicGenreSerializer,
    MusicianProfileListSerializer,
    MusicianProfileSerializer,
    MusicianProfileSummarySerializer,
    MusicianReviewSerializer,
)
from apps.users.serializers import PublicUserSummarySerializer
from services import follow_service
from utils.opciones_filtro import valores_unicos
from utils.permissions import IsArtist, NotAdmin


class MusicGenreViewSet(viewsets.ReadOnlyModelViewSet):
    queryset = MusicGenre.objects.all()
    serializer_class = MusicGenreSerializer
    permission_classes = [AllowAny]
    pagination_class = None


class MusicianProfileViewSet(viewsets.ModelViewSet):
    lookup_field = "slug"
    filter_backends = [DjangoFilterBackend, filters.SearchFilter, filters.OrderingFilter]
    filterset_class = MusicianProfileFilter
    search_fields = ["artistic_name", "bio", "city", "genres__name"]
    ordering_fields = ["popularity_score", "followers_count", "created_at"]
    ordering = ["-popularity_score"]

    def get_serializer_class(self):
        if self.action == "list":
            return MusicianProfileListSerializer
        return MusicianProfileSerializer

    def get_permissions(self):
        # Perfil, obras y reseñas se leen sin cuenta; publicar una reseña exige sesión
        if self.action in {"list", "retrieve", "works", "filter_options"}:
            return [AllowAny()]
        if self.action == "reviews":
            return [IsAuthenticatedOrReadOnly()]
        if self.action == "create":
            # V-0035: el perfil musical es de un artista; antes cualquier cuenta podía crearlo
            return [IsArtist()]
        if self.action in {"follow", "following"}:
            # V-0035: seguir es de quien usa la plataforma; el administrador modera
            return [NotAdmin()]
        return [IsAuthenticated()]

    # Actions where any user can look up the profile by slug (active only)
    PUBLIC_DETAIL_ACTIONS = {"retrieve", "follow", "works", "add_work", "reviews"}

    def get_queryset(self):
        qs = self._with_social_stats(MusicianProfile.objects.select_related("user").prefetch_related("genres"))
        if self.action in {"list"} | self.PUBLIC_DETAIL_ACTIONS:
            qs = qs.filter(is_active=True)
            if self.action == "list":
                genre_slug = self.request.query_params.get("genre")
                if genre_slug:
                    qs = qs.filter(genres__slug=genre_slug)
            return qs
        # update / partial_update / destroy / me — own profile only
        return qs.filter(user=self.request.user)

    @action(detail=False, methods=["get"], url_path="filter-options")
    def filter_options(self, request):
        """Las ciudades de los músicos activos (V-0034), sin repetir y en orden alfabético. Los géneros salen de
        `musicians/genres/` y el tipo de agrupación, de sus opciones fijas."""
        ciudades = MusicianProfile.objects.filter(is_active=True).values_list("city", flat=True)
        return Response({"cities": valores_unicos(ciudades)})

    def _with_social_stats(self, qs):
        # Calificación, número de reseñas y si el usuario lo sigue, en la misma consulta del listado
        qs = qs.annotate(avg_rating=Avg("reviews__rating"), reviews_total=Count("reviews", distinct=True))
        user = self.request.user
        if user.is_authenticated:
            qs = qs.annotate(
                user_follows=Exists(MusicianFollower.objects.filter(musician=OuterRef("pk"), user=user))
            )
        return qs

    @action(detail=True, methods=["post"], url_path="follow", permission_classes=[IsAuthenticated])
    @transaction.atomic
    def follow(self, request, slug=None):
        profile = self.get_object()
        if profile.user_id == request.user.id:
            return Response(
                {"detail": "No puedes seguirte a ti mismo."}, status=status.HTTP_400_BAD_REQUEST
            )
        # También su perfil de artista, si lo tiene: es la misma persona (V-0032)
        if not follow_service.toggle_musician(request.user, profile):
            return Response({"detail": "Dejaste de seguir al músico.", "following": False})
        return Response(
            {"detail": "Ahora sigues a este músico.", "following": True},
            status=status.HTTP_201_CREATED,
        )

    @action(detail=True, methods=["get"], url_path="followers", permission_classes=[IsAuthenticated])
    def followers(self, request, slug=None):
        """Usuarios que siguen al músico. Solo visible para el dueño del perfil."""
        profile = self.get_object()
        follows = (
            MusicianFollower.objects.filter(musician=profile)
            .select_related("user")
            .order_by("-followed_at")
        )
        users = [f.user for f in follows]
        return Response(PublicUserSummarySerializer(users, many=True, context={"request": request}).data)

    @action(detail=False, methods=["get"], url_path="following", permission_classes=[IsAuthenticated])
    def following(self, request):
        """Perfiles de músico que sigue el usuario autenticado."""
        follows = (
            MusicianFollower.objects.filter(user=request.user, musician__is_active=True)
            .select_related("musician")
            .order_by("-followed_at")
        )
        profiles = [f.musician for f in follows]
        return Response(MusicianProfileSummarySerializer(profiles, many=True, context={"request": request}).data)

    @action(detail=True, methods=["get"], url_path="works", permission_classes=[AllowAny])
    def works(self, request, slug=None):
        profile = self.get_object()
        qs = profile.works.all()
        work_type = request.query_params.get("type")
        if work_type:
            qs = qs.filter(work_type=work_type)
        serializer = MusicalWorkSerializer(qs, many=True, context={"request": request})
        return Response(serializer.data)

    @action(detail=True, methods=["post"], url_path="works/add", permission_classes=[IsAuthenticated])
    def add_work(self, request, slug=None):
        profile = self.get_object()
        if profile.user_id != request.user.id:
            return Response(
                {"detail": "Solo puedes agregar obras a tu propio perfil."},
                status=status.HTTP_403_FORBIDDEN,
            )
        serializer = MusicalWorkSerializer(data=request.data, context={"request": request})
        serializer.is_valid(raise_exception=True)
        serializer.save(musician=profile)
        return Response(serializer.data, status=status.HTTP_201_CREATED)

    # Leer las reseñas es público; publicar una exige sesión (401 antes de buscar al músico, como el resto de la API)
    @action(detail=True, methods=["get", "post"], url_path="reviews", permission_classes=[IsAuthenticatedOrReadOnly])
    def reviews(self, request, slug=None):
        profile = self.get_object()
        if request.method == "GET":
            qs = profile.reviews.select_related("reviewer").all()
            serializer = MusicianReviewSerializer(qs, many=True, context={"request": request})
            return Response(serializer.data)
        serializer = MusicianReviewSerializer(
            data=request.data,
            context={"request": request, "musician": profile},
        )
        serializer.is_valid(raise_exception=True)
        serializer.save()
        return Response(serializer.data, status=status.HTTP_201_CREATED)

    @action(
        detail=False,
        methods=["get"],
        url_path="me",
        permission_classes=[IsAuthenticated],
    )
    def me(self, request):
        try:
            profile = MusicianProfile.objects.prefetch_related("genres").get(user=request.user)
        except MusicianProfile.DoesNotExist:
            return Response({"detail": "No tienes perfil de músico."}, status=status.HTTP_404_NOT_FOUND)
        serializer = MusicianProfileSerializer(profile, context={"request": request})
        return Response(serializer.data)


class MusicalWorkViewSet(viewsets.ModelViewSet):
    serializer_class = MusicalWorkSerializer
    permission_classes = [IsAuthenticated]

    def get_queryset(self):
        return MusicalWork.objects.filter(musician__user=self.request.user)

    def perform_create(self, serializer):
        """Asigna automáticamente el músico del usuario actual."""
        musician = MusicianProfile.objects.filter(user=self.request.user).first()
        if not musician:
            raise ValidationError({"detail": "Necesitas crear un perfil de músico primero."})
        serializer.save(musician=musician)

    @action(detail=False, methods=["get"], url_path="catalog", permission_classes=[AllowAny])
    def catalog(self, request):
        """Catálogo público de obras musicales, en orden de llegada: la más reciente primero. Solo las de músicos
        activos. `?search=` busca en el título y en el nombre del músico; `?type=` filtra por tipo de obra."""
        qs = (
            MusicalWork.objects.filter(musician__is_active=True)
            .select_related("musician")
            .order_by("-created_at", "-id")
        )
        busqueda = request.query_params.get("search", "").strip()
        if busqueda:
            qs = qs.filter(Q(title__icontains=busqueda) | Q(musician__artistic_name__icontains=busqueda))
        tipo = request.query_params.get("type")
        if tipo:
            qs = qs.filter(work_type=tipo)
        pagina = self.paginate_queryset(qs)
        serializer = MusicalWorkCatalogSerializer(pagina, many=True, context=self.get_serializer_context())
        return self.get_paginated_response(serializer.data)

    @action(detail=True, methods=["post"], url_path="view")
    def register_view(self, request, pk=None):
        # Cualquier persona con sesión puede sumar una vista a la obra de otro músico (por eso no usa get_object,
        # que solo ve las propias). Un id que no es UUID o que no existe es 404, no un 500 ni un falso "registrada".
        try:
            work_id = uuid.UUID(str(pk))
        except ValueError:
            raise NotFound("Obra no encontrada.") from None
        if not MusicalWork.objects.filter(pk=work_id).update(views_count=F("views_count") + 1):
            raise NotFound("Obra no encontrada.")
        return Response({"detail": "Vista registrada."})
