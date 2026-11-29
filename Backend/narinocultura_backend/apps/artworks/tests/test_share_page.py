"""Página pública /compartir/obras/<id>/: Open Graph, 404, escape y botones según la configuración."""
from django.test import TestCase, override_settings

from apps.artworks.models import Artwork, ArtworkImage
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

    def test_public_statuses_are_shown_and_sold_is_labeled(self):
        for status in (Artwork.Status.DISPONIBLE, Artwork.Status.EN_SUBASTA, Artwork.Status.VENDIDA):
            r = self.get(ArtworkFactory(status=status))
            self.assertEqual(r.status_code, 200, status)
            self.assertEqual("Vendida" in r.content.decode(), status == Artwork.Status.VENDIDA)

    def test_inactive_and_unknown_artworks_are_404(self):
        self.assertEqual(self.get(ArtworkFactory(status=Artwork.Status.INACTIVA)).status_code, 404)
        self.assertEqual(self.client.get(url(UNKNOWN)).status_code, 404)
        self.assertEqual(self.client.get("/compartir/obras/no-es-un-id/").status_code, 404)

    def test_only_get_is_allowed(self):
        self.assertEqual(self.client.post(url(self.artwork.id)).status_code, 405)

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
