"""#512: contacto y redes de la cuenta del gestor y del artista (#518), y cuándo se publican junto a un evento."""
import importlib

from django.apps import apps as django_apps
from django.core.cache import cache
from django.test import TestCase, override_settings
from rest_framework.test import APITestCase

from apps.users.models import User
from apps.users.public_contact import public_contact
from apps.users.serializers import SOLO_QUIEN_PUBLICA_CONTACTO, SOLO_QUIEN_PUBLICA_ENLACES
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
ENLACES = ("website_url", "instagram_url", "facebook_url", "tiktok_url", "youtube_url")
CONTACTO_COMPLETO = {
    "website_url": "https://narino.example.com",
    "instagram_url": IG,
    "facebook_url": "https://www.facebook.com/gestora",
    "tiktok_url": "https://www.tiktok.com/@gestora",
    "youtube_url": "https://www.youtube.com/@gestora",
    "phone": "+57 300 123 4567",
    "show_public_contact": True,
}
VACIO = {"website_url": "", "instagram_url": "", "facebook_url": "", "tiktok_url": "", "youtube_url": "", "phone": ""}


class ContactoEnLaCuentaTests(APITestCase):
    def test_el_gestor_y_el_artista_leen_y_editan_su_contacto_con_el_interruptor_apagado_por_defecto(self):
        for factory in (ArtistUserFactory, CulturalManagerFactory):
            user = factory()
            self.client.force_authenticate(user=user)
            datos = self.client.get(ME).data
            self.assertFalse(datos["show_public_contact"], factory.__name__)
            for campo in ENLACES:
                self.assertEqual(datos[campo], "", f"{factory.__name__} {campo}")

            r = self.client.patch(ME, CONTACTO_COMPLETO, format="json")
            self.assertEqual(r.status_code, 200, r.data)
            user.refresh_from_db()
            self.assertEqual(user.instagram_url, IG)
            self.assertTrue(user.show_public_contact)

    def test_el_comprador_y_el_administrador_no_guardan_enlaces_pero_si_su_telefono(self):
        """#518: no los publican, así que no se les piden."""
        for factory in (UserFactory, AdminUserFactory):
            user = factory()
            self.client.force_authenticate(user=user)
            r = self.client.patch(ME, CONTACTO_COMPLETO, format="json")
            self.assertEqual(r.status_code, 400, factory.__name__)
            self.assertEqual(set(r.data), {*ENLACES, "show_public_contact"})
            self.assertEqual(r.data["instagram_url"], [SOLO_QUIEN_PUBLICA_ENLACES])
            self.assertEqual(r.data["show_public_contact"], [SOLO_QUIEN_PUBLICA_CONTACTO])
            user.refresh_from_db()
            self.assertEqual((user.instagram_url, user.phone), ("", ""))

            # Lo vacío y el interruptor apagado no cambian nada: un cliente que los manda igual no falla
            vacios = {**dict.fromkeys(ENLACES, ""), "show_public_contact": False, "phone": "+57 300 123 4567"}
            r = self.client.patch(ME, vacios, format="json")
            self.assertEqual(r.status_code, 200, r.data)
            user.refresh_from_db()
            self.assertEqual(user.phone, "+57 300 123 4567")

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


class SinEnlacesSiNoPublicaTests(APITestCase):
    """#518: al pasar a un rol que no publica se borran los enlaces y se apaga el interruptor; al revés, ya puede."""

    def test_el_panel_cambia_al_gestor_a_comprador_y_borra_sus_enlaces(self):
        gestor = CulturalManagerFactory(instagram_url=IG, website_url="https://narino.example.com", phone="3001234567",
                                        show_public_contact=True)
        self.client.force_authenticate(user=AdminUserFactory())
        r = self.client.patch(f"/api/v1/admin/users/{gestor.pk}/", {"role": "COMPRADOR"}, format="json")
        self.assertEqual(r.status_code, 200, r.data)
        gestor.refresh_from_db()
        self.assertEqual((gestor.instagram_url, gestor.website_url, gestor.show_public_contact), ("", "", False))
        self.assertEqual(gestor.phone, "3001234567")  # el teléfono es de la cuenta

        # De comprador a artista ya puede llenarlos
        r = self.client.patch(f"/api/v1/admin/users/{gestor.pk}/", {"role": "ARTISTA"}, format="json")
        self.assertEqual(r.status_code, 200, r.data)
        gestor.refresh_from_db()
        self.client.force_authenticate(user=gestor)
        self.assertEqual(self.client.patch(ME, {"instagram_url": IG}, format="json").status_code, 200)

    def test_guardar_solo_el_rol_tambien_los_borra(self):
        artista = ArtistUserFactory(tiktok_url="https://www.tiktok.com/@artista", show_public_contact=True)
        artista.role = User.Role.ADMINISTRADOR
        artista.save(update_fields=["role"])
        artista.refresh_from_db()
        self.assertEqual((artista.tiktok_url, artista.show_public_contact), ("", False))

    def test_el_gestor_y_el_artista_los_conservan_al_guardar(self):
        gestor = CulturalManagerFactory(instagram_url=IG, show_public_contact=True)
        gestor.first_name = "Ana"
        gestor.save(update_fields=["first_name"])
        gestor.refresh_from_db()
        self.assertEqual((gestor.instagram_url, gestor.show_public_contact), (IG, True))

    def test_la_migracion_borra_los_que_ya_tenian(self):
        migracion = importlib.import_module("apps.users.migrations.0008_sin_enlaces_para_roles_que_no_publican")
        comprador, admin, gestor = UserFactory(), AdminUserFactory(), CulturalManagerFactory()
        # Como quedaron en la 1.11.0: con enlaces (update no pasa por save)
        User.objects.filter(pk__in=[comprador.pk, admin.pk, gestor.pk]).update(
            instagram_url=IG, youtube_url="https://www.youtube.com/@x", show_public_contact=True
        )
        migracion.borrar_enlaces(django_apps, None)
        for user in (comprador, admin):
            user.refresh_from_db()
            self.assertEqual((user.instagram_url, user.youtube_url, user.show_public_contact), ("", "", False))
        gestor.refresh_from_db()
        self.assertEqual((gestor.instagram_url, gestor.show_public_contact), (IG, True))


class ContactoPublicoTests(TestCase):
    def test_comprador_y_administrador_no_se_publican_nunca(self):
        for factory in (UserFactory, AdminUserFactory):
            user = factory(phone="3001234567")
            # Aunque una cuenta vieja los tuviera en memoria, no se publican
            user.instagram_url, user.show_public_contact = IG, True
            self.assertIsNone(public_contact(user))

    def test_el_gestor_solo_publica_con_el_interruptor_encendido(self):
        gestor = CulturalManagerFactory(instagram_url=IG, phone="3001234567")
        self.assertIsNone(public_contact(gestor))
        gestor.show_public_contact = True
        self.assertEqual(public_contact(gestor), {**VACIO, "instagram_url": IG, "phone": "3001234567"})

    def test_encendido_pero_sin_datos_no_publica_nada(self):
        self.assertIsNone(public_contact(CulturalManagerFactory(show_public_contact=True)))

    def test_el_artista_publica_solo_lo_de_su_cuenta_y_con_el_interruptor(self):
        # V-0035: lo que quedó en las columnas viejas del perfil ya no se publica
        perfil = ArtistProfileFactory(
            instagram_url="https://www.instagram.com/perfil", contact_phone="3110000000",
            user__instagram_url=IG, user__phone="3001112233",
        )
        artista = perfil.user
        self.assertIsNone(public_contact(artista))
        artista.show_public_contact = True
        self.assertEqual(public_contact(artista), {**VACIO, "instagram_url": IG, "phone": "3001112233"})

    def test_el_musico_tambien(self):
        musico = MusicianProfileFactory(website_url="https://musico.example.com", phone="3120000000")
        user = musico.user
        self.assertIsNone(public_contact(user))
        user.show_public_contact = True
        # Sin nada en la cuenta no hay qué publicar, aunque el perfil musical tenga sus columnas viejas
        self.assertIsNone(public_contact(user))
        user.youtube_url = "https://www.youtube.com/@musico"
        self.assertEqual(public_contact(user), {**VACIO, "youtube_url": "https://www.youtube.com/@musico"})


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


class ApellidoTests(APITestCase):
    """V-0035: todos los roles tienen apellido, y la cuenta no lo deja vacío al guardarse."""

    def test_el_apellido_vacio_se_rechaza_con_su_mensaje_en_cada_rol(self):
        for factory in (UserFactory, ArtistUserFactory, CulturalManagerFactory, AdminUserFactory):
            with self.subTest(rol=factory.__name__):
                user = factory()
                self.client.force_authenticate(user)
                r = self.client.patch(ME, {"last_name": "   ", "phone": "3001234567"}, format="json")
                self.assertEqual(r.status_code, 400)
                self.assertEqual(r.data["last_name"], ["Escribe tu apellido para guardar los cambios"])
                user.refresh_from_db()
                self.assertEqual(user.phone, "")

    def test_se_guarda_recortado_y_no_mandarlo_no_lo_toca(self):
        user = UserFactory(last_name="Paz")
        self.client.force_authenticate(user)
        self.assertEqual(self.client.patch(ME, {"last_name": "  Mora "}, format="json").data["last_name"], "Mora")
        # Una cuenta vieja sin apellido puede guardar lo demás mientras no mande el apellido vacío
        sin_apellido = UserFactory(last_name="")
        self.client.force_authenticate(sin_apellido)
        r = self.client.patch(ME, {"phone": "3001234567"}, format="json")
        self.assertEqual(r.status_code, 200)
