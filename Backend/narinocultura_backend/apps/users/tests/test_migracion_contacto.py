"""V-0035: la migración que lleva el teléfono y los enlaces de los perfiles a la cuenta."""
import importlib
from contextlib import redirect_stdout
from io import StringIO

from django.apps import apps as django_apps
from django.test import TestCase

from apps.notifications.models import Notification
from apps.users.models import User
from services.notification_inbox import TIPOS_SIN_BUILDER
from tests.factories import ArtistProfileFactory, ArtistUserFactory, MusicianProfileFactory, UserFactory

migracion = importlib.import_module("apps.users.migrations.0009_contacto_en_la_cuenta")


def migrar():
    salida = StringIO()
    with redirect_stdout(salida):
        migracion.pasar_a_la_cuenta(django_apps, None)
    return salida.getvalue()


class ContactoALaCuentaTests(TestCase):
    def test_la_cuenta_vacia_toma_el_perfil_artistico_y_luego_el_musical(self):
        user = ArtistUserFactory(phone="")
        ArtistProfileFactory(user=user, contact_phone="3110000000", facebook_url="https://www.facebook.com/taller")
        MusicianProfileFactory(
            user=user, phone="3120000000", youtube_url="https://www.youtube.com/@taller",
            website_url="https://musico.co", instagram_handle="@taller.andino", tiktok_handle="taller_tt",
        )

        salida = migrar()

        user.refresh_from_db()
        self.assertEqual(user.phone, "3110000000")
        self.assertEqual(user.facebook_url, "https://www.facebook.com/taller")
        self.assertEqual(user.youtube_url, "https://www.youtube.com/@taller")
        self.assertEqual(user.website_url, "https://musico.co")
        self.assertEqual(user.instagram_url, "https://www.instagram.com/taller.andino")
        self.assertEqual(user.tiktok_url, "https://www.tiktok.com/@taller_tt")
        # El teléfono del músico era distinto: queda escrito, sin el número
        self.assertIn(f"usuario {user.pk}: phone distinto en el perfil musical", salida)
        self.assertNotIn("3120000000", salida)

    def test_manda_lo_que_ya_tenia_la_cuenta(self):
        user = ArtistUserFactory(phone="3001112233", instagram_url="https://www.instagram.com/cuenta")
        ArtistProfileFactory(user=user, contact_phone="3001112233", instagram_url="https://www.instagram.com/perfil")

        salida = migrar()

        user.refresh_from_db()
        self.assertEqual((user.phone, user.instagram_url), ("3001112233", "https://www.instagram.com/cuenta"))
        # El mismo teléfono no es un conflicto; el Instagram distinto sí
        self.assertNotIn("phone distinto", salida)
        self.assertIn(f"usuario {user.pk}: instagram_url distinto en el perfil artístico", salida)

    def test_usuarios_que_no_se_pueden_convertir_y_urls_se_respetan(self):
        user = ArtistUserFactory()
        MusicianProfileFactory(user=user, instagram_handle="no vale!", tiktok_handle="https://www.tiktok.com/@ya.url")

        migrar()

        user.refresh_from_db()
        self.assertEqual((user.instagram_url, user.tiktok_url), ("", "https://www.tiktok.com/@ya.url"))

    def test_quien_no_publica_no_recibe_enlaces_pero_si_el_telefono(self):
        # Un perfil musical de antes de V-0035 podía ser de cualquier rol
        comprador = UserFactory(phone="")
        MusicianProfileFactory(user=comprador, phone="3150000000", website_url="https://x.co")

        salida = migrar()

        comprador.refresh_from_db()
        self.assertEqual((comprador.phone, comprador.website_url), ("3150000000", ""))
        self.assertIn(f"usuario {comprador.pk}: website_url no se pasa a la cuenta (su rol no publica)", salida)

    def test_sin_perfiles_no_se_toca_a_nadie(self):
        user = UserFactory(phone="")
        migrar()
        user.refresh_from_db()
        self.assertEqual(user.phone, "")
        self.assertFalse(Notification.objects.exists())


class AvisoEnLaBandejaTests(TestCase):
    def test_el_tipo_esta_declarado_para_las_bandejas(self):
        # La web y la app comparan sus tipos con los de notification_inbox
        perfil = ArtistProfileFactory(contact_phone="3110000000")
        migrar()
        self.assertIn(Notification.objects.get(recipient=perfil.user).notification_type, TIPOS_SIN_BUILDER)

    def avisos(self, user):
        return list(Notification.objects.filter(recipient=user).values_list("body", flat=True))

    def test_quien_publicaba_su_telefono_recibe_el_aviso_y_el_interruptor_sigue_apagado(self):
        perfil = ArtistProfileFactory(contact_phone="3110000000")
        migrar()
        self.assertEqual(self.avisos(perfil.user), [migracion.AVISO])
        aviso = Notification.objects.get(recipient=perfil.user)
        self.assertEqual((aviso.title, aviso.data), (migracion.AVISO_TITULO, {"url": "/profile"}))
        self.assertFalse(User.objects.get(pk=perfil.user.pk).show_public_contact)

    def test_quien_publicaba_un_correo_recibe_el_aviso_del_correo(self):
        artista = ArtistProfileFactory(contact_email="taller@ejemplo.co")
        musico = MusicianProfileFactory(booking_email="reservas@ejemplo.co")
        migrar()
        self.assertEqual(self.avisos(artista.user), [migracion.AVISO_CORREO])
        self.assertEqual(self.avisos(musico.user), [migracion.AVISO_CORREO])

    def test_quien_ya_habia_encendido_el_interruptor_no_pierde_nada_y_no_recibe_aviso(self):
        perfil = ArtistProfileFactory(instagram_url="https://www.instagram.com/x", user__show_public_contact=True)
        migrar()
        self.assertEqual(self.avisos(perfil.user), [])

    def test_un_perfil_oculto_o_inactivo_no_publicaba(self):
        oculto = ArtistProfileFactory(contact_phone="3110000000", contact_email="a@b.co", is_public=False)
        inactivo = MusicianProfileFactory(phone="3120000000", is_active=False)
        sin_contacto = ArtistProfileFactory()
        migrar()
        for perfil in (oculto, inactivo, sin_contacto):
            self.assertEqual(self.avisos(perfil.user), [])

    def test_el_musico_activo_con_enlaces_recibe_el_aviso(self):
        musico = MusicianProfileFactory(tiktok_handle="@musico", contact_email="")
        migrar()
        self.assertEqual(self.avisos(musico.user), [migracion.AVISO])
