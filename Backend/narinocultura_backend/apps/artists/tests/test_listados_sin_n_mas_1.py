"""Los listados públicos más pedidos hacen las mismas consultas con 1 fila que con 5 (#152): sin N+1."""
from django.db import connection
from django.test.utils import CaptureQueriesContext
from rest_framework.test import APITestCase

from tests.factories import ArtistProfileFactory, ArtworkFactory, EventFactory, UserFactory


class ListadosSinNMas1Tests(APITestCase):
    def consultas(self, url):
        with CaptureQueriesContext(connection) as ctx:
            r = self.client.get(url)
        self.assertEqual(r.status_code, 200)
        return len(ctx.captured_queries)

    def comparar(self, url, crear):
        crear(1)
        con_una = self.consultas(url)
        crear(4)
        self.assertEqual(self.consultas(url), con_una, url)

    def con_y_sin_sesion(self, url, crear):
        self.comparar(url, crear)
        self.client.force_authenticate(UserFactory())
        con_sesion = self.consultas(url)
        crear(2)
        self.assertEqual(self.consultas(url), con_sesion, f"{url} con sesión")

    def test_catalogo_de_obras(self):
        def crear(n):
            for _ in range(n):
                ArtworkFactory()
        self.con_y_sin_sesion("/api/v1/artworks/", crear)

    def test_agenda_de_eventos(self):
        def crear(n):
            for _ in range(n):
                EventFactory(is_published=True)
        self.con_y_sin_sesion("/api/v1/events/", crear)

    def test_directorio_de_artistas(self):
        def crear(n):
            for _ in range(n):
                ArtworkFactory(artist=ArtistProfileFactory())
        self.con_y_sin_sesion("/api/v1/artists/", crear)
