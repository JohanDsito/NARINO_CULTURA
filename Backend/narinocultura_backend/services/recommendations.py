"""Recomendaciones por reglas de obras y eventos (RF31, issue #35).

Reglas, en orden de prioridad:
1. Obras disponibles de los artistas que la persona sigue.
2. Obras disponibles de sus categorías de interés: las de sus favoritos y sus compras (guardados en el servidor) y las
   que consultó hace poco. Estas últimas las manda el cliente, que las recuerda en el dispositivo: el servidor no
   guarda lo que cada persona mira, como promete la política de privacidad.
3. Para completar, las obras populares de la semana: más favoritos en los últimos 7 días y, después, más vistas.

Nunca se recomiendan las obras propias, las que ya compró ni las que ya tiene en favoritos.

Eventos próximos y publicados, sin los que ya tiene inscritos: primero los de artistas que sigue, después los de los
tipos de evento a los que se ha inscrito antes y, para completar, los más cercanos en el tiempo.

Música (V-0033): temas de músicos activos. Primero los de los músicos que sigue; después, los de sus géneros de interés
(los de esos músicos y los que consultó hace poco, que manda el cliente); para completar, lo nuevo de las últimas dos
semanas y lo de los músicos más seguidos. Nunca la música propia.

Una persona sin sesión recibe las obras populares de la semana, los próximos eventos y la música nueva y más seguida.
"""
from dataclasses import dataclass
from datetime import timedelta

from django.db.models import Count, Q
from django.utils import timezone

from apps.artists.models import Follow
from apps.artworks.models import Artwork
from apps.events.models import Event, EventRegistration
from apps.marketplace.models import Favorite, Order, OrderItem
from apps.musicians.models import MusicalWork, MusicGenre, MusicianFollower

ARTWORK_LIMIT = 12
EVENT_LIMIT = 6
MUSIC_LIMIT = 8
NEW_MUSIC_DAYS = 14
MAX_RECENT_CATEGORIES = 5
POPULAR_DAYS = 7

FOLLOWED_ARTIST = "FOLLOWED_ARTIST"
CATEGORY = "CATEGORY"
POPULAR = "POPULAR"
EVENT_TYPE = "EVENT_TYPE"
UPCOMING = "UPCOMING"
FOLLOWED_MUSICIAN = "FOLLOWED_MUSICIAN"
GENRE = "GENRE"
NEW = "NEW"
MOST_FOLLOWED = "MOST_FOLLOWED"


@dataclass(frozen=True)
class Recommendation:
    item: object
    reason: str


def parse_recent_categories(raw):
    """`?categories=3,1` → [3, 1]: hasta 5 ids enteros, sin repetir; lo que no es un número se ignora."""
    ids = []
    for part in (raw or "").split(","):
        part = part.strip()
        if part.isdigit() and int(part) not in ids:
            ids.append(int(part))
    return ids[:MAX_RECENT_CATEGORIES]


def _available():
    return (
        Artwork.objects.reales()
        .filter(status=Artwork.Status.DISPONIBLE)
        .select_related("artist", "artist__user", "category")
        .prefetch_related("images")
    )


def _popular():
    since = timezone.now() - timedelta(days=POPULAR_DAYS)
    return (
        _available()
        .annotate(recent_favorites=Count("favorite", filter=Q(favorite__created_at__gte=since)))
        .order_by("-recent_favorites", "-views_count", "-created_at")
    )


def _interest_categories(user, recent_categories):
    """Categorías de interés, de la más reciente o pesada a la menos: las consultadas hace poco primero, después las
    de compras y favoritos."""
    ordered = list(recent_categories)
    bought = OrderItem.objects.filter(order__buyer=user, order__status=Order.Status.PAGADO, artwork__isnull=False)
    for category_id in (
        list(bought.values_list("artwork__category_id", flat=True))
        + list(Favorite.objects.filter(user=user).values_list("artwork__category_id", flat=True))
    ):
        if category_id is not None and category_id not in ordered:
            ordered.append(category_id)
    return ordered


def recommend_artworks(user, recent_categories=(), limit=ARTWORK_LIMIT):
    picked = []
    seen = set()

    def take(queryset, reason):
        remaining = limit - len(picked)
        if remaining <= 0:
            return
        for artwork in queryset.exclude(id__in=seen)[:remaining]:
            seen.add(artwork.id)
            picked.append(Recommendation(artwork, reason))

    if user.is_authenticated:
        seen.update(Artwork.objects.filter(artist__user=user).values_list("id", flat=True))
        seen.update(
            OrderItem.objects.filter(order__buyer=user, order__status=Order.Status.PAGADO, artwork__isnull=False)
            .values_list("artwork_id", flat=True)
        )
        seen.update(Favorite.objects.filter(user=user).values_list("artwork_id", flat=True))
        followed = Follow.objects.filter(follower=user).values_list("artist_id", flat=True)
        take(_available().filter(artist_id__in=followed).order_by("-created_at"), FOLLOWED_ARTIST)
        for category_id in _interest_categories(user, recent_categories):
            take(_available().filter(category_id=category_id).order_by("-views_count", "-created_at"), CATEGORY)
    else:
        for category_id in recent_categories:
            take(_available().filter(category_id=category_id).order_by("-views_count", "-created_at"), CATEGORY)
    take(_popular(), POPULAR)
    return picked


def recommend_events(user, limit=EVENT_LIMIT):
    upcoming = (
        Event.objects.filter(is_published=True, start_date__gte=timezone.now())
        # El contacto público del organizador (#512) lee sus perfiles en la misma consulta
        .select_related("organizer", "organizer__artistprofile", "organizer__musician_profile")
        .order_by("start_date")
    )
    picked = []
    seen = set()

    def take(queryset, reason):
        remaining = limit - len(picked)
        if remaining <= 0:
            return
        for event in queryset.exclude(id__in=seen)[:remaining]:
            seen.add(event.id)
            picked.append(Recommendation(event, reason))

    if user.is_authenticated:
        registrations = EventRegistration.objects.filter(user=user)
        seen.update(registrations.values_list("event_id", flat=True))
        followed_users = Follow.objects.filter(follower=user).values_list("artist__user_id", flat=True)
        take(upcoming.filter(organizer_id__in=followed_users), FOLLOWED_ARTIST)
        types = set(registrations.values_list("event__event_type", flat=True))
        take(upcoming.filter(event_type__in=types), EVENT_TYPE)
    take(upcoming, UPCOMING)
    return picked


def recommend_music(user, recent_genres=(), limit=MUSIC_LIMIT):
    visible = (
        MusicalWork.objects.filter(musician__is_active=True)
        .select_related("musician")
        .prefetch_related("musician__genres")
    )
    picked = []
    seen = set()

    def take(queryset, reason):
        remaining = limit - len(picked)
        if remaining <= 0:
            return
        for work in queryset.exclude(id__in=seen)[:remaining]:
            seen.add(work.id)
            picked.append(Recommendation(work, reason))

    genres = list(recent_genres)
    if user.is_authenticated:
        seen.update(MusicalWork.objects.filter(musician__user=user).values_list("id", flat=True))
        followed = list(MusicianFollower.objects.filter(user=user).values_list("musician_id", flat=True))
        take(visible.filter(musician_id__in=followed).order_by("-created_at"), FOLLOWED_MUSICIAN)
        for genre_id in MusicGenre.objects.filter(musicians__in=followed).values_list("id", flat=True).distinct():
            if genre_id not in genres:
                genres.append(genre_id)
    if genres:
        take(visible.filter(musician__genres__in=genres).distinct().order_by("-views_count", "-created_at"), GENRE)
    take(
        visible.filter(created_at__gte=timezone.now() - timedelta(days=NEW_MUSIC_DAYS)).order_by("-created_at"),
        NEW,
    )
    # «Lo más seguido», no «Popular esta semana»: la música se ordena por los seguidores de su músico
    take(visible.order_by("-musician__followers_count", "-views_count", "-created_at"), MOST_FOLLOWED)
    return picked
