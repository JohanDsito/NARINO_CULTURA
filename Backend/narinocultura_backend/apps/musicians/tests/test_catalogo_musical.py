"""Catálogo público de obras musicales (`GET musicians/works/catalog/`): en orden de llegada, la más reciente primero."""
from datetime import timedelta

from django.test import TestCase
from django.utils import timezone
from rest_framework.test import APIClient

from apps.musicians.models import MusicalWork, MusicianProfile
from apps.musicians.serializers import MusicalWorkCatalogSerializer
from tests.factories import MusicalWorkFactory, MusicianProfileFactory

URL = "/api/v1/musicians/works/catalog/"


def _llego_hace(obra, minutos):
    MusicalWork.objects.filter(pk=obra.pk).update(created_at=timezone.now() - timedelta(minutes=minutos))


class CatalogoMusicalTests(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.banda = MusicianProfileFactory(is_active=True, artistic_name="Banda del Galeras")
        self.solista = MusicianProfileFactory(is_active=True, artistic_name="Lucía Andina")

    def test_sin_sesion_lista_las_obras_de_la_mas_reciente_a_la_mas_antigua(self):
        vieja = MusicalWorkFactory(musician=self.banda, title="Sanjuanito viejo")
        nueva = MusicalWorkFactory(musician=self.solista, title="Bambuco nuevo")
        media = MusicalWorkFactory(musician=self.banda, title="Pasillo de en medio")
        _llego_hace(vieja, 30)
        _llego_hace(media, 20)
        _llego_hace(nueva, 10)

        response = self.client.get(URL)

        self.assertEqual(response.status_code, 200)
        self.assertEqual(response.data["count"], 3)
        self.assertEqual(
            [o["title"] for o in response.data["results"]],
            ["Bambuco nuevo", "Pasillo de en medio", "Sanjuanito viejo"],
        )
        primera = response.data["results"][0]
        self.assertEqual(primera["musician_name"], "Lucía Andina")
        self.assertEqual(primera["musician_slug"], self.solista.slug)
        self.assertEqual(primera["musician_image_url"], "")

    def test_no_muestra_las_obras_de_musicos_inactivos(self):
        MusicalWorkFactory(musician=self.banda, title="Visible")
        MusicalWorkFactory(musician=MusicianProfileFactory(is_active=False), title="Oculta")

        titulos = [o["title"] for o in self.client.get(URL).data["results"]]

        self.assertEqual(titulos, ["Visible"])

    def test_busca_en_el_titulo_y_en_el_nombre_del_musico(self):
        MusicalWorkFactory(musician=self.banda, title="Guaneña")
        MusicalWorkFactory(musician=self.solista, title="Cumbia del volcán")

        por_titulo = self.client.get(URL, {"search": "  guaneña "}).data["results"]
        por_musico = self.client.get(URL, {"search": "lucía"}).data["results"]

        self.assertEqual([o["title"] for o in por_titulo], ["Guaneña"])
        self.assertEqual([o["title"] for o in por_musico], ["Cumbia del volcán"])

    def test_filtra_por_tipo_de_obra(self):
        MusicalWorkFactory(musician=self.banda, work_type="LIVE", title="En vivo")
        MusicalWorkFactory(musician=self.banda, work_type="VIDEO", title="Video")

        titulos = [o["title"] for o in self.client.get(URL, {"type": "LIVE"}).data["results"]]

        self.assertEqual(titulos, ["En vivo"])

    def test_pagina_de_a_page_size(self):
        MusicalWorkFactory.create_batch(3, musician=self.banda)

        data = self.client.get(URL, {"page_size": 2}).data

        self.assertEqual(data["count"], 3)
        self.assertEqual(len(data["results"]), 2)
        self.assertIsNotNone(data["next"])

    def test_la_foto_del_musico_va_con_la_url_completa(self):
        MusicianProfile.objects.filter(pk=self.banda.pk).update(profile_image="musicians/banda.jpg")
        MusicalWorkFactory(musician=self.banda)

        url = self.client.get(URL).data["results"][0]["musician_image_url"]

        self.assertTrue(url.startswith("http://testserver/"), url)
        self.assertTrue(url.endswith("musicians/banda.jpg"), url)

    def test_sin_request_la_foto_va_con_la_ruta_del_almacenamiento(self):
        MusicianProfile.objects.filter(pk=self.banda.pk).update(profile_image="musicians/banda.jpg")
        obra = MusicalWorkFactory(musician=MusicianProfile.objects.get(pk=self.banda.pk))

        url = MusicalWorkCatalogSerializer(obra).data["musician_image_url"]

        self.assertFalse(url.startswith("http://testserver/"), url)
        self.assertTrue(url.endswith("musicians/banda.jpg"), url)

    def test_el_catalogo_es_de_solo_lectura(self):
        response = self.client.post(URL, {"title": "x"}, format="json")

        self.assertEqual(response.status_code, 405)
