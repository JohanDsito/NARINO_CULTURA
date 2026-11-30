"""Caché del catálogo sin sesión (#152), con los cuidados de C-0002: las recomendaciones y las obras propias no se
cachean."""
from django.core.cache import cache
from django.core.files.base import ContentFile
from django.db import connection
from django.test import override_settings
from django.test.utils import CaptureQueriesContext
from rest_framework.test import APITestCase

from apps.artworks.models import ArtworkImage
from tests.factories import ArtworkFactory, CategoryFactory

URL = "/api/v1/artworks/"
CACHE_REAL = {"default": {"BACKEND": "django.core.cache.backends.locmem.LocMemCache", "LOCATION": "publist-catalogo"}}


@override_settings(CACHES=CACHE_REAL)
class CatalogCacheTests(APITestCase):
    def setUp(self):
        cache.clear()
        self.addCleanup(cache.clear)
        self.obra = ArtworkFactory(title="Barniz de Pasto")

    def primera(self):
        return self.client.get(URL).data["results"][0]

    def test_la_segunda_consulta_sin_sesion_no_toca_la_base_de_datos(self):
        self.client.get(URL)
        with self.assertNumQueries(0):
            self.assertEqual(self.client.get(URL).status_code, 200)

    def test_guardar_la_obra_su_artista_su_categoria_o_sus_imágenes_se_ve_enseguida(self):
        self.primera()
        self.obra.title = "Barniz restaurado"
        self.obra.save()
        self.assertEqual(self.primera()["title"], "Barniz restaurado")

        self.obra.artist.artistic_name = "Taller del Barniz"
        self.obra.artist.save()
        self.assertEqual(self.primera()["artist_name"], "Taller del Barniz")

        categoria = CategoryFactory(name="Artesanía")
        self.obra.category = categoria
        self.obra.save()
        categoria.name = "Artesanía nariñense"
        categoria.save()
        self.assertEqual(self.primera()["category_detail"]["name"], "Artesanía nariñense")

        imagen = ArtworkImage(artwork=self.obra, order=1)
        imagen.image.save("detalle.png", ContentFile(b"x"), save=True)
        self.assertEqual(len(self.primera()["images"]), 1)

    def test_las_recomendaciones_no_se_cachean(self):
        url = f"{URL}recommendations/"

        def consultas():
            with CaptureQueriesContext(connection) as ctx:
                self.assertEqual(self.client.get(url).status_code, 200)
            return len(ctx.captured_queries)

        primera = consultas()
        self.assertGreater(primera, 0)
        self.assertEqual(consultas(), primera)

    def test_las_obras_propias_con_sesion_no_se_cachean(self):
        artista = self.obra.artist
        self.client.force_authenticate(artista.user)
        inactiva = ArtworkFactory(artist=artista, status="INACTIVA", title="Borrador")
        self.assertEqual(self.client.get(URL, {"mine": "true"}).data["count"], 2)
        inactiva.delete()
        self.assertEqual(self.client.get(URL, {"mine": "true"}).data["count"], 1)
