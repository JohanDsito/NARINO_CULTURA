"""#512: contacto y redes en la cuenta de cualquier rol, y cuándo se publican junto al organizador de un evento."""
from django.core.cache import cache
from django.test import TestCase, override_settings
from rest_framework.test import APITestCase

from apps.users.public_contact import public_contact
from tests.factories import (
    AdminUserFactory,
    ArtistProfileFactory,
    ArtistUserFactory,
    CulturalManagerFactory,
    EventFactory,
    MusicianProfileFactory,
    UserFactory,
)
from utils.list_cache import list_cache_version

ME = "/api/v1/users/me/"
EVENTS = "/api/v1/events/"
IG = "https://www.instagram.com/gestora.pasto"
VACIO = {"website_url": "", "instagram_url": "", "facebook_url": "", "tiktok_url": "", "youtube_url": "", "phone": ""}


class ContactoEnLaCuentaTests(APITestCase):
    def test_todos_los_roles_leen_y_editan_su_contacto_con_el_interruptor_apagado_por_defecto(self):
        for factory in (UserFactory, ArtistUserFactory, CulturalManagerFactory, AdminUserFactory):
            user = factory()
            self.client.force_authenticate(user=user)
            datos = self.client.get(ME).data
            self.assertFalse(datos["show_public_contact"], factory.__name__)
            for campo in ("website_url", "instagram_url", "facebook_url", "tiktok_url", "youtube_url"):
                self.assertEqual(datos[campo], "", f"{factory.__name__} {campo}")

            r = self.client.patch(ME, {
                "website_url": "https://narino.example.com",
                "instagram_url": IG,
                "facebook_url": "https://www.facebook.com/gestora",
                "tiktok_url": "https://www.tiktok.com/@gestora",
                "youtube_url": "https://www.youtube.com/@gestora",
                "phone": "+57 300 123 4567",
                "show_public_contact": True,
            }, format="json")
            self.assertEqual(r.status_code, 200, r.data)
            user.refresh_from_db()
            self.assertEqual(user.instagram_url, IG)
            self.assertTrue(user.show_public_contact)

    def test_valida_las_url_y_el_telefono(self):
        self.client.force_authenticate(user=CulturalManagerFactory())
        r = self.client.patch(ME, {"instagram_url": "no es una url"}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertIn("instagram_url", r.data)
        r = self.client.patch(ME, {"website_url": "https://" + "a" * 200 + ".co"}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertIn("website_url", r.data)
        r = self.client.patch(ME, {"phone": "123"}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertIn("phone", r.data)
        # Todo es opcional: se puede borrar
        self.assertEqual(self.client.patch(ME, {"phone": "", "instagram_url": ""}, format="json").status_code, 200)


class ContactoPublicoTests(TestCase):
    def test_comprador_y_administrador_no_se_publican_nunca(self):
        for factory in (UserFactory, AdminUserFactory):
            user = factory(instagram_url=IG, phone="3001234567", show_public_contact=True)
            self.assertIsNone(public_contact(user))

    def test_el_gestor_solo_publica_con_el_interruptor_encendido(self):
        gestor = CulturalManagerFactory(instagram_url=IG, phone="3001234567")
        self.assertIsNone(public_contact(gestor))
        gestor.show_public_contact = True
        self.assertEqual(public_contact(gestor), {**VACIO, "instagram_url": IG, "phone": "3001234567"})

    def test_encendido_pero_sin_datos_no_publica_nada(self):
        self.assertIsNone(public_contact(CulturalManagerFactory(show_public_contact=True)))

    def test_el_artista_usa_su_perfil_y_la_cuenta_solo_completa_con_el_interruptor(self):
        perfil = ArtistProfileFactory(
            instagram_url="https://www.instagram.com/perfil", contact_phone="3110000000",
            user__instagram_url=IG, user__facebook_url="https://www.facebook.com/cuenta",
        )
        artista = perfil.user
        # El perfil artístico ya es público: se usa aunque el interruptor esté apagado; la cuenta no
        self.assertEqual(
            public_contact(artista),
            {**VACIO, "instagram_url": "https://www.instagram.com/perfil", "phone": "3110000000"},
        )
        artista.show_public_contact = True
        self.assertEqual(public_contact(artista), {
            **VACIO,
            "instagram_url": "https://www.instagram.com/perfil",  # manda el del perfil, no se duplica
            "facebook_url": "https://www.facebook.com/cuenta",
            "phone": "3110000000",
        })

    def test_un_perfil_artistico_oculto_no_se_publica(self):
        perfil = ArtistProfileFactory(instagram_url="https://www.instagram.com/perfil", is_public=False)
        self.assertIsNone(public_contact(perfil.user))

    def test_el_musico_usa_su_perfil_musical_activo_y_el_artistico_manda(self):
        musico = MusicianProfileFactory(
            website_url="https://musico.example.com", youtube_url="https://www.youtube.com/@musico", phone="3120000000",
        )
        self.assertEqual(public_contact(musico.user), {
            **VACIO, "website_url": "https://musico.example.com", "youtube_url": "https://www.youtube.com/@musico",
            "phone": "3120000000",
        })
        ArtistProfileFactory(user=musico.user, website_url="https://artista.example.com")
        musico.user.refresh_from_db()
        self.assertEqual(public_contact(musico.user)["website_url"], "https://artista.example.com")

        musico.is_active = False
        musico.save()
        musico.user.artistprofile.delete()
        musico.user.refresh_from_db()
        self.assertIsNone(public_contact(musico.user))


class OrganizadorDelEventoTests(APITestCase):
    def organizador(self, evento):
        return self.client.get(f"{EVENTS}{evento.id}/").data["organizer"]

    def test_con_el_interruptor_apagado_la_api_publica_no_trae_su_contacto(self):
        evento = EventFactory(organizer__instagram_url=IG, organizer__phone="3001234567")
        organizador = self.organizador(evento)
        self.assertIsNone(organizador["contact"])
        self.assertNotIn("phone", organizador)
        self.assertNotIn("email", organizador)
        self.assertIsNone(self.client.get(EVENTS).data["results"][0]["organizer"]["contact"])

    def test_encendido_el_evento_muestra_sus_enlaces_y_su_telefono(self):
        evento = EventFactory(organizer__instagram_url=IG, organizer__phone="3001234567",
                              organizer__show_public_contact=True)
        self.assertEqual(self.organizador(evento)["contact"], {**VACIO, "instagram_url": IG, "phone": "3001234567"})

    def test_la_agenda_no_hace_una_consulta_por_organizador(self):
        EventFactory(organizer=ArtistProfileFactory().user)
        cache.clear()
        with self.assertNumQueries(2):  # conteo y página
            self.client.get(EVENTS)
        for _ in range(3):
            EventFactory(organizer=ArtistProfileFactory().user)
            EventFactory(organizer=MusicianProfileFactory().user)
        cache.clear()
        with self.assertNumQueries(2):
            self.assertEqual(self.client.get(EVENTS).data["count"], 7)


@override_settings(CACHES={"default": {"BACKEND": "django.core.cache.backends.locmem.LocMemCache",
                                       "LOCATION": "contacto-organizador"}})
class AgendaCacheadaTests(APITestCase):
    def setUp(self):
        cache.clear()
        self.addCleanup(cache.clear)

    def test_cambiar_el_contacto_del_organizador_invalida_la_agenda(self):
        gestor = CulturalManagerFactory(instagram_url=IG)
        EventFactory(organizer=gestor)
        self.assertIsNone(self.client.get(EVENTS).data["results"][0]["organizer"]["contact"])

        self.client.force_authenticate(user=gestor)
        self.assertEqual(self.client.patch(ME, {"show_public_contact": True}, format="json").status_code, 200)
        self.client.force_authenticate(user=None)
        self.assertEqual(self.client.get(EVENTS).data["results"][0]["organizer"]["contact"]["instagram_url"], IG)

    def test_solo_la_invalidan_los_cambios_que_muestra_la_agenda(self):
        self.client.force_authenticate(user=CulturalManagerFactory())
        antes = list_cache_version("events")
        self.assertEqual(self.client.patch(ME, {"avatar": None}, format="json").status_code, 200)
        self.assertEqual(list_cache_version("events"), antes)
        self.assertEqual(self.client.patch(ME, {"first_name": "Lucía"}, format="json").status_code, 200)
        self.assertGreater(list_cache_version("events"), antes)

    def test_cambiar_el_perfil_artistico_invalida_la_agenda(self):
        perfil = ArtistProfileFactory()
        antes = list_cache_version("events")
        perfil.instagram_url = IG
        perfil.save()
        self.assertGreater(list_cache_version("events"), antes)
