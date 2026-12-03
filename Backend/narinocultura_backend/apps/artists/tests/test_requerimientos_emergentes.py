"""Requerimientos emergentes de las entrevistas (RF40 a RF44).

RF40 recordatorio para mantener el perfil activo; RF41 perfiles de taller con sus colaboradores; RF42 oficios y
servicios buscables; RF43 respaldo de Corpocarnaval, que solo marca un administrador; RF44 contacto profesional."""
from datetime import timedelta
from unittest.mock import patch

from django.test import TestCase, override_settings
from django.utils import timezone
from rest_framework.test import APITestCase

from apps.artists.models import ArtistProfile, ArtistService, PortfolioItem, WorkshopMember
from apps.artists.serializers import MEMBER_IS_SELF, MEMBER_NOT_FOUND, MEMBERS_ONLY_WORKSHOP
from apps.artists.tasks import send_profile_reminders as tarea_recordatorios
from apps.artworks.models import Artwork
from services.notification_emails import build_notification_email
from services.notification_inbox import build_inbox_items
from services.profile_reminders import due_profiles, send_profile_reminders
from tests.factories import AdminUserFactory, ArtistProfileFactory, ArtistUserFactory, ArtworkFactory, UserFactory

SEND = "services.profile_reminders.NotificationService.send"


def perfil_url(artista):
    return f"/api/v1/artists/{artista.slug}/"


class ContactoProfesionalTests(APITestCase):
    """RF44, con V-0035: el contacto del perfil sale de la cuenta y solo con el interruptor."""

    def setUp(self):
        self.artista = ArtistProfileFactory(user__phone="+57 300 123 4567", user__instagram_url="https://www.instagram.com/taller")
        self.client.force_authenticate(self.artista.user)

    def publico(self):
        self.client.force_authenticate(None)
        return self.client.get(perfil_url(self.artista)).data

    def test_sin_el_interruptor_no_se_ve_nada(self):
        publico = self.publico()
        self.assertIsNone(publico["contact"])
        for campo in ("contact_email", "contact_phone", "website_url", "instagram_url", "facebook_url", "tiktok_url"):
            self.assertNotIn(campo, publico)

    def test_con_el_interruptor_se_ve_el_de_la_cuenta_y_nunca_un_correo(self):
        user = self.artista.user
        user.show_public_contact = True
        user.save()
        contacto = self.publico()["contact"]
        self.assertEqual(contacto["phone"], "+57 300 123 4567")
        self.assertEqual(contacto["instagram_url"], "https://www.instagram.com/taller")
        self.assertNotIn("email", contacto)

    def test_un_cliente_viejo_que_manda_los_campos_de_antes_recibe_200_y_se_ignoran(self):
        # La app 1.13.x manda estos campos al guardar el perfil artístico: no se rompe nada y no se guardan
        r = self.client.patch(
            perfil_url(self.artista),
            {"contact_email": "taller@ejemplo.co", "contact_phone": "12ab", "website_url": "https://taller.co", "bio": "Nueva"},
            format="json",
        )

        self.assertEqual(r.status_code, 200, r.data)
        self.artista.refresh_from_db()
        self.assertEqual((self.artista.bio, self.artista.contact_email, self.artista.contact_phone), ("Nueva", "", ""))


class OficiosYServiciosTests(APITestCase):
    """RF42."""

    def setUp(self):
        self.artista = ArtistProfileFactory()
        self.client.force_authenticate(self.artista.user)

    def test_se_guardan_en_orden_sin_repetidos_y_se_leen_como_lista(self):
        r = self.client.patch(
            perfil_url(self.artista), {"services": ["Talla en madera", "Costura de trajes", "talla en madera"]}, format="json"
        )

        self.assertEqual(r.status_code, 200, r.data)
        self.assertEqual(r.data["services"], ["Talla en madera", "Costura de trajes"])
        self.assertEqual(list(self.artista.services.values_list("position", flat=True)), [0, 1])

    def test_una_nueva_lista_reemplaza_a_la_anterior_y_omitirla_no_la_toca(self):
        self.client.patch(perfil_url(self.artista), {"services": ["Talla", "Pintura"]}, format="json")
        self.client.patch(perfil_url(self.artista), {"services": ["Barniz de Pasto"]}, format="json")
        r = self.client.patch(perfil_url(self.artista), {"bio": "Nueva biografía"}, format="json")

        self.assertEqual(r.data["services"], ["Barniz de Pasto"])
        self.assertEqual(ArtistService.objects.filter(artist=self.artista).count(), 1)

    def test_maximo_diez_y_sin_nombres_vacios_ni_largos(self):
        once = self.client.patch(perfil_url(self.artista), {"services": [f"Oficio {i}" for i in range(11)]}, format="json")
        vacio = self.client.patch(perfil_url(self.artista), {"services": [""]}, format="json")
        largo = self.client.patch(perfil_url(self.artista), {"services": ["x" * 61]}, format="json")

        self.assertEqual(once.status_code, 400)
        self.assertIn("services", once.data)
        self.assertEqual(vacio.status_code, 400)
        self.assertEqual(largo.status_code, 400)
        self.assertFalse(ArtistService.objects.exists())

    def test_el_directorio_encuentra_al_creador_por_su_oficio(self):
        otro = ArtistProfileFactory(artistic_name="Sin oficios")
        self.client.patch(perfil_url(self.artista), {"services": ["Costura de trajes", "Costura fina"]}, format="json")
        self.client.force_authenticate(None)

        r = self.client.get("/api/v1/artists/", {"search": "costura"})

        slugs = [a["slug"] for a in (r.data["results"] if isinstance(r.data, dict) else r.data)]
        # Dos oficios coinciden, pero el creador aparece una sola vez
        self.assertEqual(slugs, [self.artista.slug])
        self.assertNotIn(otro.slug, slugs)


class TallerTests(APITestCase):
    """RF41."""

    def setUp(self):
        self.taller = ArtistProfileFactory(artistic_name="Taller del Carnaval")
        self.costurera = ArtistProfileFactory(artistic_name="Rosa la costurera")
        self.client.force_authenticate(self.taller.user)

    def miembros(self, miembros, **extra):
        return self.client.patch(perfil_url(self.taller), {"members": miembros, **extra}, format="json")

    def test_un_taller_lista_colaboradores_con_su_oficio_y_enlaza_a_los_que_tienen_perfil(self):
        r = self.miembros(
            [{"name": "Rosa", "trade": "Costurera", "artist_slug": self.costurera.slug}, {"name": "Don Luis", "trade": "Maestro", "artist_slug": ""}],
            profile_type="TALLER",
        )

        self.assertEqual(r.status_code, 200, r.data)
        self.assertEqual(r.data["profile_type"], "TALLER")
        self.assertEqual(
            r.data["members"],
            [
                {"name": "Rosa", "trade": "Costurera", "artist": {"slug": self.costurera.slug, "artistic_name": "Rosa la costurera"}},
                {"name": "Don Luis", "trade": "Maestro", "artist": None},
            ],
        )

    def test_un_creador_individual_no_puede_listar_colaboradores(self):
        r = self.miembros([{"name": "Rosa", "trade": "Costurera"}])

        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["members"], [MEMBERS_ONLY_WORKSHOP])

    def test_el_enlace_debe_ser_de_un_perfil_publico_y_no_del_propio_taller(self):
        privado = ArtistProfileFactory(is_public=False)
        a_privado = self.miembros([{"name": "X", "trade": "Y", "artist_slug": privado.slug}], profile_type="TALLER")
        a_si_mismo = self.miembros([{"name": "X", "trade": "Y", "artist_slug": self.taller.slug}], profile_type="TALLER")

        self.assertEqual(a_privado.status_code, 400)
        self.assertEqual(a_privado.data["members"][0]["artist_slug"], [MEMBER_NOT_FOUND])
        self.assertEqual(a_si_mismo.status_code, 400)
        self.assertEqual(a_si_mismo.data["members"], [MEMBER_IS_SELF])

    def test_nombre_y_oficio_son_obligatorios(self):
        r = self.miembros([{"name": "", "trade": ""}], profile_type="TALLER")

        self.assertEqual(r.status_code, 400)
        self.assertEqual(set(r.data["members"][0]), {"name", "trade"})

    def test_si_el_colaborador_oculta_su_perfil_queda_su_nombre_sin_enlace(self):
        self.miembros([{"name": "Rosa", "trade": "Costurera", "artist_slug": self.costurera.slug}], profile_type="TALLER")
        ArtistProfile.objects.filter(pk=self.costurera.pk).update(is_public=False)

        r = self.client.get(perfil_url(self.taller))

        self.assertEqual(r.data["members"], [{"name": "Rosa", "trade": "Costurera", "artist": None}])

    def test_al_volver_a_creador_individual_se_quitan_los_colaboradores(self):
        self.miembros([{"name": "Rosa", "trade": "Costurera"}], profile_type="TALLER")

        r = self.client.patch(perfil_url(self.taller), {"profile_type": "INDIVIDUAL"}, format="json")

        self.assertEqual(r.data["members"], [])
        self.assertFalse(WorkshopMember.objects.exists())

    def test_cambiar_otro_dato_del_taller_no_borra_sus_colaboradores(self):
        self.miembros([{"name": "Rosa", "trade": "Costurera"}], profile_type="TALLER")

        r = self.client.patch(perfil_url(self.taller), {"city": "Pasto"}, format="json")

        self.assertEqual(len(r.data["members"]), 1)

    def test_los_modelos_se_muestran_con_su_nombre(self):
        oficio = ArtistService.objects.create(artist=self.taller, name="Talla en madera")
        miembro = WorkshopMember.objects.create(workshop=self.taller, name="Rosa", trade="Costurera")

        self.assertEqual((str(oficio), str(miembro)), ("Talla en madera", "Rosa (Costurera)"))

    def test_maximo_treinta_colaboradores(self):
        r = self.miembros([{"name": f"P{i}", "trade": "Oficio"} for i in range(31)], profile_type="TALLER")

        self.assertEqual(r.status_code, 400)

    def test_se_puede_crear_el_perfil_ya_como_taller_con_oficios_y_colaboradores(self):
        usuario = ArtistUserFactory()
        self.client.force_authenticate(usuario)

        r = self.client.post(
            "/api/v1/artists/",
            {"artistic_name": "Taller Nuevo", "profile_type": "TALLER", "services": ["Carrozas"], "members": [{"name": "Ana", "trade": "Pintora"}]},
            format="json",
        )

        self.assertEqual(r.status_code, 201, r.data)
        self.assertEqual(r.data["services"], ["Carrozas"])
        self.assertEqual(r.data["members"], [{"name": "Ana", "trade": "Pintora", "artist": None}])

    def test_el_perfil_nuevo_por_defecto_es_individual_sin_oficios(self):
        self.client.force_authenticate(ArtistUserFactory())

        r = self.client.post("/api/v1/artists/", {"artistic_name": "Solista"}, format="json")

        self.assertEqual((r.data["profile_type"], r.data["services"], r.data["members"]), ("INDIVIDUAL", [], []))


class RespaldoCorpocarnavalTests(APITestCase):
    """RF43."""

    def setUp(self):
        self.artista = ArtistProfileFactory()
        self.url = f"/api/v1/admin/artists/{self.artista.slug}/endorsement/"

    def test_el_administrador_lo_marca_y_lo_quita(self):
        self.client.force_authenticate(AdminUserFactory())
        antes = self.artista.updated_at

        marcado = self.client.put(self.url, {"endorsed": True}, format="json")
        self.artista.refresh_from_db()
        fecha = self.artista.endorsed_at
        repetido = self.client.put(self.url, {"endorsed": True}, format="json")
        quitado = self.client.put(self.url, {"endorsed": False}, format="json")

        self.assertEqual(marcado.status_code, 200)
        self.assertTrue(marcado.data["is_endorsed"])
        self.assertIsNotNone(fecha)
        # Marcarlo otra vez no cambia la fecha del respaldo
        self.assertEqual(repetido.data["endorsed_at"], fecha)
        self.assertEqual((quitado.data["is_endorsed"], quitado.data["endorsed_at"]), (False, None))
        self.artista.refresh_from_db()
        # El respaldo no cuenta como actividad del artista (RF40)
        self.assertEqual(self.artista.updated_at, antes)

    def test_el_perfil_publico_muestra_el_respaldo(self):
        self.client.force_authenticate(AdminUserFactory())
        self.client.put(self.url, {"endorsed": True}, format="json")
        self.client.force_authenticate(None)

        self.assertTrue(self.client.get(perfil_url(self.artista)).data["is_endorsed"])

    def test_solo_acepta_un_booleano(self):
        self.client.force_authenticate(AdminUserFactory())

        for valor in ("true", 1, None):
            r = self.client.put(self.url, {"endorsed": valor}, format="json")
            self.assertEqual(r.status_code, 400)
            self.assertEqual(r.data, {"endorsed": ["Indica true o false."]})

    def test_un_perfil_que_no_existe_responde_404(self):
        self.client.force_authenticate(AdminUserFactory())

        self.assertEqual(self.client.put("/api/v1/admin/artists/no-existe/endorsement/", {"endorsed": True}, format="json").status_code, 404)

    def test_nadie_mas_puede_marcarlo_ni_el_propio_artista(self):
        sin_sesion = self.client.put(self.url, {"endorsed": True}, format="json")
        self.client.force_authenticate(self.artista.user)
        propio = self.client.put(self.url, {"endorsed": True}, format="json")
        por_patch = self.client.patch(perfil_url(self.artista), {"is_endorsed": True}, format="json")

        self.assertEqual(sin_sesion.status_code, 401)
        self.assertEqual(propio.status_code, 403)
        self.assertEqual(por_patch.status_code, 200)
        self.artista.refresh_from_db()
        self.assertFalse(self.artista.is_endorsed)


@override_settings(PROFILE_REMINDER_DAYS=30)
class RecordatorioDePerfilTests(TestCase):
    """RF40."""

    def setUp(self):
        self.ahora = timezone.now()
        self.viejo = self.ahora - timedelta(days=31)
        self.artista = ArtistProfileFactory()
        self.envejecer(self.artista)

    def envejecer(self, perfil):
        ArtistProfile.objects.filter(pk=perfil.pk).update(updated_at=self.viejo)

    def test_un_perfil_sin_actividad_en_el_plazo_recibe_un_recordatorio_una_sola_vez(self):
        with patch(SEND) as send:
            primero = send_profile_reminders(self.ahora)
            segundo = send_profile_reminders(self.ahora + timedelta(days=1))

        self.assertEqual((primero, segundo), (1, 0))
        tipo, payload = send.call_args.args
        self.assertEqual(tipo, "PROFILE_REMINDER")
        self.assertEqual(payload["artist_id"], str(self.artista.id))
        self.assertEqual(payload["days"], 30)
        self.assertEqual(payload["user_email"], self.artista.user.email)
        self.assertEqual(send.call_args.kwargs["user"], self.artista.user)
        self.artista.refresh_from_db()
        self.assertEqual(self.artista.last_reminder_at, self.ahora)
        # El recordatorio no cuenta como actividad
        self.assertEqual(self.artista.updated_at, self.viejo)

    def test_pasado_otro_plazo_sin_actividad_llega_el_siguiente(self):
        with patch(SEND):
            send_profile_reminders(self.ahora)
            self.assertEqual(send_profile_reminders(self.ahora + timedelta(days=31)), 1)

    def test_la_actividad_reciente_en_el_perfil_las_obras_o_el_portafolio_evita_el_recordatorio(self):
        con_obra, con_portafolio, reciente = ArtistProfileFactory(), ArtistProfileFactory(), ArtistProfileFactory()
        self.envejecer(con_obra)
        self.envejecer(con_portafolio)
        ArtworkFactory(artist=con_obra, status=Artwork.Status.DISPONIBLE)
        PortfolioItem.objects.create(artist=con_portafolio, kind=PortfolioItem.Kind.IMAGEN, title="Mural")
        # El portafolio y la obra se guardaron: el perfil sigue viejo
        self.envejecer(con_obra)
        self.envejecer(con_portafolio)

        pendientes = set(due_profiles(self.ahora))

        self.assertEqual(pendientes, {self.artista})
        self.assertNotIn(reciente, pendientes)

    def test_una_obra_vieja_no_cuenta_como_actividad(self):
        obra = ArtworkFactory(artist=self.artista, status=Artwork.Status.DISPONIBLE)
        Artwork.objects.filter(pk=obra.pk).update(updated_at=self.viejo)
        self.envejecer(self.artista)

        self.assertEqual(list(due_profiles(self.ahora)), [self.artista])

    def test_una_cuenta_desactivada_no_recibe_recordatorios(self):
        type(self.artista.user).objects.filter(pk=self.artista.user.pk).update(is_active=False)

        self.assertEqual(list(due_profiles(self.ahora)), [])

    def test_si_otro_proceso_ya_lo_reclamo_no_se_envia_dos_veces(self):
        pendientes = list(due_profiles(self.ahora))
        ArtistProfile.objects.filter(pk=self.artista.pk).update(last_reminder_at=self.ahora)

        with patch("services.profile_reminders.due_profiles", return_value=pendientes), patch(SEND) as send:
            self.assertEqual(send_profile_reminders(self.ahora), 0)
        send.assert_not_called()

    def test_la_tarea_de_celery_usa_el_servicio(self):
        with patch("services.profile_reminders.send_profile_reminders", return_value=3) as servicio:
            self.assertEqual(tarea_recordatorios(), 3)
        servicio.assert_called_once_with()

    def test_sin_hora_usa_la_actual(self):
        with patch(SEND):
            self.assertEqual(send_profile_reminders(), 1)

    def test_correo_y_aviso_en_la_bandeja(self):
        usuario = UserFactory(first_name="Rosa", last_name="")
        payload = {"artist_id": "a1", "artistic_name": "Taller Rosa", "days": 30, "user_id": str(usuario.id),
                   "user_email": usuario.email, "user_name": "Rosa"}
        log = type("Log", (), {"notification_type": "PROFILE_REMINDER", "payload": payload})()

        correo = build_notification_email(log)
        aviso = build_inbox_items("PROFILE_REMINDER", payload)
        sin_dias = build_inbox_items("PROFILE_REMINDER", {**payload, "days": None})
        sin_usuario = build_inbox_items("PROFILE_REMINDER", {"days": 30})

        self.assertEqual(correo.to, usuario.email)
        self.assertEqual(correo.subject, "Mantén tu perfil al día en Nariño Cultura")
        self.assertTrue(correo.context["profile_url"].endswith("/dashboard/profile"))
        self.assertEqual(aviso[0].title, "Mantén tu perfil al día")
        self.assertTrue(aviso[0].body.startswith("Hace 30 días que tu perfil no tiene novedades."))
        self.assertEqual(aviso[0].data, {"artist_id": "a1", "url": "/dashboard/profile"})
        self.assertTrue(sin_dias[0].body.startswith("Tu perfil no tiene novedades."))
        self.assertEqual(sin_usuario, [])

    def test_el_correo_se_renderiza_con_la_plantilla(self):
        from django.template.loader import render_to_string

        html = render_to_string(
            "emails/notifications/profile_reminder.html",
            {"name": "Rosa", "artistic_name": "Taller Rosa", "days": 30, "profile_url": "https://x/dashboard/profile"},
        )

        self.assertIn("Hace 30 días que <strong", html)
        self.assertIn("Taller Rosa", html)
        self.assertIn("https://x/dashboard/profile", html)
