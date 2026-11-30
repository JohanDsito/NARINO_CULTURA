"""RF31 (#35): recomendaciones por reglas de obras y eventos en GET /api/v1/artworks/recommendations/."""
from datetime import timedelta
from decimal import Decimal

from django.utils import timezone
from rest_framework.test import APITestCase

from apps.artists.models import Follow
from apps.events.models import EventRegistration
from apps.marketplace.models import Favorite, Order, OrderItem
from services.recommendations import parse_recent_categories
from tests.factories import (
    ArtistProfileFactory,
    ArtworkFactory,
    CategoryFactory,
    EventFactory,
    UserFactory,
)

URL = "/api/v1/artworks/recommendations/"


def artworks(response):
    return [(a["title"], a["recommendation_reason"]) for a in response.data["artworks"]]


def events(response):
    return [(e["title"], e["recommendation_reason"]) for e in response.data["events"]]


class ParseRecentCategoriesTests(APITestCase):
    def test_keeps_up_to_five_distinct_integer_ids_in_order(self):
        self.assertEqual(parse_recent_categories("3, 1,x,3,,7,8,9,10"), [3, 1, 7, 8, 9])

    def test_empty_or_missing_gives_no_categories(self):
        self.assertEqual(parse_recent_categories(None), [])
        self.assertEqual(parse_recent_categories(""), [])


class AnonymousRecommendationTests(APITestCase):
    def test_popular_of_the_week_first_by_recent_favorites_then_views(self):
        ArtworkFactory(title="Muy vista", views_count=50)
        favorita = ArtworkFactory(title="Favorita de la semana", views_count=1)
        antigua = ArtworkFactory(title="Favorita hace un mes", views_count=2)
        ArtworkFactory(title="Vendida", status="VENDIDA", views_count=99)
        ArtworkFactory(title="Inactiva", status="INACTIVA", views_count=99)
        Favorite.objects.create(user=UserFactory(), artwork=favorita)
        viejo = Favorite.objects.create(user=UserFactory(), artwork=antigua)
        Favorite.objects.filter(pk=viejo.pk).update(created_at=timezone.now() - timedelta(days=30))
        self.assertEqual(
            artworks(self.client.get(URL)),
            [("Favorita de la semana", "POPULAR"), ("Muy vista", "POPULAR"), ("Favorita hace un mes", "POPULAR")],
        )

    def test_recently_viewed_categories_come_first_even_without_session(self):
        grabado = CategoryFactory()
        ArtworkFactory(title="Popular", views_count=80)
        ArtworkFactory(title="Grabado", category=grabado, views_count=1)
        r = self.client.get(URL, {"categories": str(grabado.id)})
        self.assertEqual(artworks(r), [("Grabado", "CATEGORY"), ("Popular", "POPULAR")])

    def test_upcoming_published_events_by_date(self):
        now = timezone.now()
        EventFactory(title="Pronto", start_date=now + timedelta(days=1))
        EventFactory(title="Después", start_date=now + timedelta(days=9))
        EventFactory(title="Pasado", start_date=now - timedelta(days=1))
        EventFactory(title="Borrador", is_published=False)
        self.assertEqual(events(self.client.get(URL)), [("Pronto", "UPCOMING"), ("Después", "UPCOMING")])


class UserRecommendationTests(APITestCase):
    def setUp(self):
        self.user = UserFactory()
        self.client.force_authenticate(self.user)
        self.seguido = ArtistProfileFactory()
        Follow.objects.create(follower=self.user, artist=self.seguido)

    def test_followed_artists_first_then_interest_categories_then_popular(self):
        oleo = CategoryFactory()
        ArtworkFactory(title="Popular", views_count=90)
        ArtworkFactory(title="De mi categoría", category=oleo, views_count=3)
        ArtworkFactory(title="Del artista seguido", artist=self.seguido)
        Favorite.objects.create(user=self.user, artwork=ArtworkFactory(title="Ya favorita", category=oleo))
        self.assertEqual(
            artworks(self.client.get(URL)),
            [("Del artista seguido", "FOLLOWED_ARTIST"), ("De mi categoría", "CATEGORY"), ("Popular", "POPULAR")],
        )

    def test_never_recommends_own_bought_or_favorite_artworks(self):
        mia = ArtistProfileFactory(user=UserFactory(email="artista-propia@test.com", role="ARTISTA"))
        self.client.force_authenticate(mia.user)
        ArtworkFactory(title="Mía", artist=mia)
        comprada = ArtworkFactory(title="Comprada")
        pendiente = ArtworkFactory(title="Con orden pendiente")
        for obra, estado in ((comprada, Order.Status.PAGADO), (pendiente, Order.Status.PENDIENTE)):
            order = Order.objects.create(buyer=mia.user, total_amount=Decimal("1"), status=estado)
            OrderItem.objects.create(order=order, artwork=obra, price=Decimal("1"))
        Favorite.objects.create(user=mia.user, artwork=ArtworkFactory(title="Favorita"))
        self.assertEqual(artworks(self.client.get(URL)), [("Con orden pendiente", "POPULAR")])

    def test_categories_of_purchases_count_and_works_without_category_are_ignored(self):
        acuarela = CategoryFactory()
        sin_categoria = ArtworkFactory(title="Sin categoría comprada")
        con_categoria = ArtworkFactory(title="Acuarela comprada", category=acuarela)
        order = Order.objects.create(buyer=self.user, total_amount=Decimal("2"), status=Order.Status.PAGADO)
        for obra in (sin_categoria, con_categoria):
            OrderItem.objects.create(order=order, artwork=obra, price=Decimal("1"))
        Favorite.objects.create(user=self.user, artwork=ArtworkFactory(title="Favorita sin categoría"))
        Favorite.objects.create(user=self.user, artwork=ArtworkFactory(title="Otra acuarela favorita", category=acuarela))
        ArtworkFactory(title="Acuarela nueva", category=acuarela)
        ArtworkFactory(title="Otra cosa", views_count=5)
        self.assertEqual(
            artworks(self.client.get(URL)), [("Acuarela nueva", "CATEGORY"), ("Otra cosa", "POPULAR")]
        )

    def test_recommendations_change_when_the_user_follows_another_artist_or_views_another_category(self):
        """El criterio de aceptación de RF31."""
        grabado = CategoryFactory()
        otro = ArtistProfileFactory()
        ArtworkFactory(title="Del otro artista", artist=otro)
        ArtworkFactory(title="Grabado", category=grabado)
        antes = artworks(self.client.get(URL))
        self.assertEqual(antes[0][1], "POPULAR")
        Follow.objects.create(follower=self.user, artist=otro)
        self.assertEqual(artworks(self.client.get(URL))[0], ("Del otro artista", "FOLLOWED_ARTIST"))
        r = self.client.get(URL, {"categories": f"{grabado.id}"})
        self.assertEqual(artworks(r)[:2], [("Del otro artista", "FOLLOWED_ARTIST"), ("Grabado", "CATEGORY")])

    def test_at_most_twelve_artworks(self):
        for _ in range(15):
            ArtworkFactory(artist=self.seguido)
        r = self.client.get(URL)
        self.assertEqual(len(r.data["artworks"]), 12)
        self.assertEqual({reason for _, reason in artworks(r)}, {"FOLLOWED_ARTIST"})

    def test_events_followed_artist_then_known_types_then_upcoming_without_registered_ones(self):
        now = timezone.now()
        pasado = EventFactory(title="Taller pasado", event_type="TALLER", start_date=now - timedelta(days=3))
        EventRegistration.objects.create(event=pasado, user=self.user)
        inscrito = EventFactory(title="Ya inscrito", event_type="FERIA", start_date=now + timedelta(days=1))
        EventRegistration.objects.create(event=inscrito, user=self.user)
        EventFactory(title="Cercano", start_date=now + timedelta(days=2))
        EventFactory(title="Taller nuevo", event_type="TALLER", start_date=now + timedelta(days=5))
        EventFactory(title="Del seguido", organizer=self.seguido.user, start_date=now + timedelta(days=8))
        self.assertEqual(
            events(self.client.get(URL)),
            [("Del seguido", "FOLLOWED_ARTIST"), ("Taller nuevo", "EVENT_TYPE"), ("Cercano", "UPCOMING")],
        )

    def test_at_most_six_events(self):
        for k in range(8):
            EventFactory(organizer=self.seguido.user, start_date=timezone.now() + timedelta(days=k + 1))
        r = self.client.get(URL)
        self.assertEqual(len(r.data["events"]), 6)
        self.assertEqual({reason for _, reason in events(r)}, {"FOLLOWED_ARTIST"})
