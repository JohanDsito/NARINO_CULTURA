"""Caché de la agenda sin sesión (#152): se sirve desde Redis y se invalida al guardar un evento."""
from django.core.cache import cache
from django.test import override_settings
from rest_framework.test import APITestCase

from tests.factories import EventFactory, UserFactory
from utils.list_cache import bump_list_cache, list_cache_version

URL = "/api/v1/events/"
CACHE_REAL = {"default": {"BACKEND": "django.core.cache.backends.locmem.LocMemCache", "LOCATION": "publist-events"}}


@override_settings(CACHES=CACHE_REAL)
class EventListCacheTests(APITestCase):
    def setUp(self):
        cache.clear()
        self.addCleanup(cache.clear)
        self.evento = EventFactory(title="Carnaval de Negros y Blancos", is_published=True)

    def test_la_segunda_consulta_sin_sesion_no_toca_la_base_de_datos(self):
        primera = self.client.get(URL)
        with self.assertNumQueries(0):
            segunda = self.client.get(URL)
        self.assertEqual(segunda.status_code, 200)
        self.assertEqual(segunda.data, primera.data)

    def test_cada_filtro_y_cada_pagina_tienen_su_propia_entrada(self):
        EventFactory(title="Feria artesanal", is_published=True)
        self.assertEqual(self.client.get(URL).data["count"], 2)
        self.assertEqual(self.client.get(URL, {"search": "Feria"}).data["count"], 1)

    def test_guardar_un_evento_invalida_la_agenda_al_momento_y_al_confirmar(self):
        self.client.get(URL)
        antes = list_cache_version("events")
        with self.captureOnCommitCallbacks(execute=True):
            self.evento.title = "Carnaval 2026"
            self.evento.save()
        # Una vez al guardar y otra al confirmar
        self.assertEqual(list_cache_version("events"), antes + 2)
        self.assertEqual(self.client.get(URL).data["results"][0]["title"], "Carnaval 2026")

    def test_borrar_un_evento_lo_quita_de_la_agenda_cacheada(self):
        self.client.get(URL)
        self.evento.delete()
        self.assertEqual(self.client.get(URL).data["count"], 0)

    def test_con_sesion_no_se_cachea(self):
        self.client.force_authenticate(UserFactory())
        self.client.get(URL)
        with self.assertNumQueries(2):
            # Conteo y página: la segunda consulta vuelve a la base de datos
            self.client.get(URL)

    def test_la_version_empieza_en_cero_y_sube_de_a_uno(self):
        self.assertEqual(list_cache_version("otro"), 0)
        bump_list_cache("otro")
        bump_list_cache("otro")
        self.assertEqual(list_cache_version("otro"), 2)
