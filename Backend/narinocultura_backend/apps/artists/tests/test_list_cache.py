"""Caché del directorio de artistas sin sesión (#152): se invalida al guardar un perfil, un seguimiento o una obra."""
from django.core.cache import cache
from django.test import override_settings
from rest_framework.test import APITestCase

from tests.factories import ArtistProfileFactory, ArtworkFactory, UserFactory

URL = "/api/v1/artists/"
CACHE_REAL = {"default": {"BACKEND": "django.core.cache.backends.locmem.LocMemCache", "LOCATION": "publist-artists"}}


@override_settings(CACHES=CACHE_REAL)
class ArtistListCacheTests(APITestCase):
    def setUp(self):
        cache.clear()
        self.addCleanup(cache.clear)
        self.artista = ArtistProfileFactory(artistic_name="Taller Andino")

    def fila(self):
        return self.client.get(URL).data["results"][0]

    def test_la_segunda_consulta_sin_sesion_no_toca_la_base_de_datos(self):
        self.client.get(URL)
        with self.assertNumQueries(0):
            self.assertEqual(self.client.get(URL).status_code, 200)

    def test_una_obra_nueva_actualiza_el_contador_de_obras(self):
        self.assertEqual(self.fila()["artworks_count"], 0)
        ArtworkFactory(artist=self.artista)
        self.assertEqual(self.fila()["artworks_count"], 1)

    def test_seguir_al_artista_actualiza_sus_seguidores(self):
        self.assertEqual(self.fila()["followers_count"], 0)
        seguidor = UserFactory()
        self.client.force_authenticate(seguidor)
        self.assertEqual(self.client.post(f"{URL}{self.artista.slug}/follow/").status_code, 201)
        self.client.force_authenticate(None)
        self.assertEqual(self.fila()["followers_count"], 1)

    def test_editar_el_perfil_se_ve_enseguida(self):
        self.fila()
        self.artista.artistic_name = "Taller Andino del Sur"
        self.artista.save()
        self.assertEqual(self.fila()["artistic_name"], "Taller Andino del Sur")
