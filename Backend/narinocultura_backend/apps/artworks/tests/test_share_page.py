"""Página pública /compartir/obras/<id>/: Open Graph, 404, escape y botones según la configuración."""
from datetime import timedelta
from decimal import Decimal

from django.test import TestCase, override_settings
from django.utils import timezone

from apps.artworks.models import Artwork, ArtworkImage
from apps.auctions.models import Auction
from tests.factories import ArtistProfileFactory, ArtworkFactory

UNKNOWN = "00000000-0000-0000-0000-000000000000"


def url(artwork_id):
    return f"/compartir/obras/{artwork_id}/"


@override_settings(FRONTEND_URL="https://narinocultura.uk", APK_DOWNLOAD_URL="https://example.com/app.apk")
class SharePageTests(TestCase):
    def setUp(self):
        self.artwork = ArtworkFactory(
            title="Carnaval de Negros", price="410000.00", main_image_url="https://cdn.example.com/obra.jpg",
            artist=ArtistProfileFactory(artistic_name="Ana Mora"),
        )

    def get(self, artwork=None):
        return self.client.get(url((artwork or self.artwork).id))

    def test_open_graph_and_twitter_tags(self):
        r = self.get()
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r["Content-Type"], "text/html; charset=utf-8")
        html = r.content.decode()
        for expected in (
            '<meta property="og:title" content="Carnaval de Negros">',
            '<meta property="og:description" content="$410.000 · por Ana Mora">',
            '<meta property="og:image" content="https://cdn.example.com/obra.jpg">',
            '<meta property="og:type" content="website">',
            f'<meta property="og:url" content="http://testserver{url(self.artwork.id)}">',
            '<meta name="twitter:card" content="summary_large_image">',
            '<meta name="twitter:image" content="https://cdn.example.com/obra.jpg">',
        ):
            self.assertIn(expected, html)

    def test_price_format_has_no_space_decimals_or_currency(self):
        cases = {"410000.00": "$410.000", "1500000.00": "$1.500.000", "999.60": "$1.000", "0.00": "$0"}
        for raw, shown in cases.items():
            artwork = ArtworkFactory(price=raw)
            html = self.get(artwork).content.decode()
            self.assertIn(f'<p class="price">{shown}', html, raw)
            self.assertNotIn("COP", html)

    def test_cache_control_and_no_javascript(self):
        r = self.get()
        self.assertEqual(r["Cache-Control"], "public, max-age=300")
        self.assertNotIn("<script", r.content.decode().lower())

    def test_uploaded_cover_gets_an_absolute_url(self):
        artwork = ArtworkFactory(main_image="artworks/covers/portada.jpg", main_image_url="")
        html = self.get(artwork).content.decode()
        self.assertIn('property="og:image" content="http://testserver/', html)
        self.assertIn("portada.jpg", html)

    def test_falls_back_to_the_first_gallery_image(self):
        with_url = ArtworkFactory(main_image_url="")
        ArtworkImage.objects.create(artwork=with_url, image_url="https://cdn.example.com/galeria.jpg", order=0)
        self.assertIn('og:image" content="https://cdn.example.com/galeria.jpg"', self.get(with_url).content.decode())
        uploaded = ArtworkFactory(main_image_url="")
        ArtworkImage.objects.create(artwork=uploaded, image="artworks/gallery/g.jpg", order=0)
        self.assertIn('og:image" content="http://testserver/', self.get(uploaded).content.decode())

    def test_without_any_image_there_is_no_og_image_and_a_small_card(self):
        html = self.get(ArtworkFactory(main_image_url="")).content.decode()
        self.assertNotIn("og:image", html)
        self.assertNotIn("twitter:image", html)
        self.assertIn('<meta name="twitter:card" content="summary">', html)

    def test_public_statuses_are_shown(self):
        for status in (Artwork.Status.DISPONIBLE, Artwork.Status.EN_SUBASTA, Artwork.Status.VENDIDA):
            self.assertEqual(self.get(ArtworkFactory(status=status)).status_code, 200, status)

    def test_inactive_and_unknown_artworks_are_404(self):
        for response in (
            self.get(ArtworkFactory(status=Artwork.Status.INACTIVA)),
            self.client.get(url(UNKNOWN)),
            self.client.get("/compartir/obras/no-es-un-id/"),
        ):
            self.assertEqual(response.status_code, 404)
            html = response.content.decode()
            self.assertIn("Esta obra ya no está disponible", html)
            self.assertIn("Nariño Cultura", html)
            self.assertIn("Descargar la app", html)  # APK configurado en esta clase
            self.assertNotIn("<script", html.lower())

    def test_not_found_page_is_not_cached_but_the_artwork_page_is(self):
        missing = self.client.get(url(UNKNOWN))
        self.assertEqual(missing["Cache-Control"], "no-cache")
        self.assertNotIn("max-age", missing["Cache-Control"])
        self.assertEqual(self.get()["Cache-Control"], "public, max-age=300")

    @override_settings(APK_DOWNLOAD_URL="")
    def test_not_found_page_has_no_app_button_without_apk(self):
        r = self.client.get(url(UNKNOWN))
        self.assertEqual(r.status_code, 404)
        self.assertNotIn("Descargar la app", r.content.decode())

    def test_get_and_head_are_allowed_but_post_is_not(self):
        self.assertEqual(self.client.head(url(self.artwork.id)).status_code, 200)
        self.assertEqual(self.client.post(url(self.artwork.id)).status_code, 405)

    def test_og_url_has_no_query_string(self):
        html = self.client.get(url(self.artwork.id) + "?utm=1&x=2").content.decode()
        self.assertIn(f'<meta property="og:url" content="http://testserver{url(self.artwork.id)}">', html)
        self.assertNotIn("utm=1", html)

    def test_only_auctioned_and_sold_artworks_show_a_status_pill(self):
        for status, label in ((Artwork.Status.EN_SUBASTA, "En subasta"), (Artwork.Status.VENDIDA, "Vendida")):
            html = self.get(ArtworkFactory(status=status)).content.decode()
            self.assertIn(f'<span class="badge">{label}</span>', html)
        self.assertNotIn('class="badge"', self.get().content.decode())

    def test_active_auction_shows_the_current_bid_and_links_to_the_auction(self):
        profile = ArtistProfileFactory(artistic_name="Ana Mora")
        artwork = ArtworkFactory(artist=profile, status=Artwork.Status.EN_SUBASTA, price="410000.00")
        now = timezone.now()
        auction = Auction.objects.create(
            artwork=artwork, seller=profile.user, base_price=Decimal("100000"), current_price=Decimal("250000"),
            starts_at=now - timedelta(hours=1), ends_at=now + timedelta(hours=1), status=Auction.Status.ACTIVA,
        )
        html = self.get(artwork).content.decode()
        self.assertIn('<span class="label">Puja actual</span> $250.000', html)
        self.assertNotIn("$410.000", html)
        self.assertIn('content="Puja actual $250.000 · por Ana Mora"', html)
        self.assertIn(f'href="https://narinocultura.uk/auctions/{auction.id}"', html)
        self.assertNotIn(f"/artworks/{artwork.id}", html.split("</head>")[1])

    def test_auctioned_artwork_without_an_active_auction_uses_its_own_price_and_page(self):
        artwork = ArtworkFactory(status=Artwork.Status.EN_SUBASTA, price="410000.00")
        html = self.get(artwork).content.decode()
        self.assertNotIn("Puja actual", html)
        self.assertIn(f'href="https://narinocultura.uk/artworks/{artwork.id}"', html)

    @override_settings(
        USE_X_FORWARDED_HOST=True,
        SECURE_PROXY_SSL_HEADER=("HTTP_X_FORWARDED_PROTO", "https"),
        ALLOWED_HOSTS=["publico.example"],
    )
    def test_behind_a_proxy_urls_use_the_public_host_and_https(self):
        artwork = ArtworkFactory(main_image="artworks/covers/portada.jpg", main_image_url="")
        r = self.client.get(
            url(artwork.id), HTTP_X_FORWARDED_HOST="publico.example", HTTP_X_FORWARDED_PROTO="https",
            HTTP_HOST="interno:8000",
        )
        html = r.content.decode()
        self.assertIn(f'<meta property="og:url" content="https://publico.example/compartir/obras/{artwork.id}/">', html)
        self.assertIn('<meta property="og:image" content="https://publico.example/', html)

    def test_titles_and_artist_names_are_escaped(self):
        evil = ArtworkFactory(
            title='<script>alert(1)</script>"><img src=x onerror=alert(2)>',
            artist=ArtistProfileFactory(artistic_name="<b>Artista</b>"),
        )
        html = self.get(evil).content.decode()
        self.assertNotIn("<script>alert(1)", html)
        self.assertNotIn("<img src=x", html)
        self.assertNotIn("<b>Artista</b>", html)
        self.assertIn("&lt;script&gt;alert(1)&lt;/script&gt;", html)
        self.assertIn("&lt;b&gt;Artista&lt;/b&gt;", html)

    def test_both_buttons_when_configured(self):
        html = self.get().content.decode()
        self.assertIn(f'<a class="btn primary" href="https://narinocultura.uk/artworks/{self.artwork.id}">Ver en la web</a>', html)
        self.assertIn('<a class="btn secondary" href="https://example.com/app.apk">Descargar la app</a>', html)

    @override_settings(FRONTEND_URL="https://narinocultura.uk/")
    def test_trailing_slash_in_frontend_url_does_not_double_up(self):
        self.assertIn(f'href="https://narinocultura.uk/artworks/{self.artwork.id}"', self.get().content.decode())


class ShareButtonsConfigTests(TestCase):
    def setUp(self):
        self.artwork = ArtworkFactory()

    def html(self):
        return self.client.get(url(self.artwork.id)).content.decode()

    def test_no_web_button_for_http_or_localhost_or_invalid_frontend_urls(self):
        for frontend in ("http://narinocultura.uk", "https://localhost:5173", "https://127.0.0.1", "http://localhost:5173",
                         "narinocultura.uk", ""):
            with override_settings(FRONTEND_URL=frontend):
                self.assertNotIn("Ver en la web", self.html(), frontend)

    @override_settings(FRONTEND_URL="https://narinocultura.uk")
    def test_web_button_with_https_origin(self):
        self.assertIn("Ver en la web", self.html())

    def test_no_app_button_when_apk_url_is_empty(self):
        for value in ("", "   "):
            with override_settings(APK_DOWNLOAD_URL=value):
                self.assertNotIn("Descargar la app", self.html())

    def test_apk_url_with_a_dangerous_scheme_is_dropped(self):
        for value in ("javascript:alert(1)", "data:text/html,x", "ftp://x/app.apk", "app.apk"):
            with override_settings(APK_DOWNLOAD_URL=value):
                html = self.html()
                self.assertNotIn("Descargar la app", html)
                self.assertNotIn("javascript:", html)

    @override_settings(APK_DOWNLOAD_URL="https://example.com/a.apk?x=1&y=<2>")
    def test_apk_url_is_escaped_in_the_href(self):
        self.assertIn("a.apk?x=1&amp;y=&lt;2&gt;", self.html())
