"""Afiches subidos como archivo: lectura con IA, guardado y creación de eventos con imagen."""
from datetime import timedelta
from unittest.mock import patch
from urllib.parse import urljoin

from django.conf import settings
from django.core.files.base import ContentFile
from django.core.files.storage import default_storage
from django.core.files.storage.memory import InMemoryStorage
from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import SimpleTestCase, override_settings
from django.utils import timezone
from rest_framework.test import APITestCase

from apps.events.models import Event
from tests import llm_fakes
from tests.factories import AdminUserFactory, ArtistUserFactory, CulturalManagerFactory, EventFactory
from utils.media import sniff_image_type, stored_file_url

PNG = b"\x89PNG\r\n\x1a\n" + b"\x00" * 64
JPEG = b"\xff\xd8\xff\xe0" + b"\x00" * 64
EXTRACT_URL = "/api/v1/events/extract-from-flyer/"


def stored_flyers():
    """Nombres de los afiches que hay en el almacenamiento."""
    try:
        return default_storage.listdir("events/flyers")[1]
    except FileNotFoundError:
        return []


def png(name="afiche.png", data=PNG, content_type="image/png"):
    return SimpleUploadedFile(name, data, content_type=content_type)


class ImageSniffingTests(SimpleTestCase):
    def test_detects_supported_formats_by_content(self):
        self.assertEqual(sniff_image_type(PNG), "image/png")
        self.assertEqual(sniff_image_type(JPEG), "image/jpeg")
        self.assertEqual(sniff_image_type(b"RIFF\x00\x00\x00\x00WEBPVP8 "), "image/webp")
        self.assertEqual(sniff_image_type(b"\x00\x00\x00\x18ftypheic\x00\x00"), "image/heic")
        self.assertIsNone(sniff_image_type(b"%PDF-1.7"))
        self.assertIsNone(sniff_image_type(b"<svg xmlns='http://www.w3.org/2000/svg'/>"))


@override_settings(**llm_fakes.KEYS)
class FlyerUploadExtractionTests(APITestCase):
    def setUp(self):
        self.manager = CulturalManagerFactory()
        self.client.force_authenticate(user=self.manager)
        self.flyers_before = stored_flyers()

    @patch("services.ai_service._abrir_en_ip")
    @patch("services.llm._session.post")
    def test_uploaded_flyer_goes_to_gemini_and_is_not_stored(self, post, download):
        post.return_value = llm_fakes.gemini(
            {"title": "Festival Andino", "event_type": "CONCIERTO", "start_date": "2030-12-12T16:00:00-05:00"}
        )
        r = self.client.post(EXTRACT_URL, {"flyer": png()}, format="multipart")

        self.assertEqual(r.status_code, 200)
        suggested = r.data["suggested_event"]
        self.assertEqual((suggested["title"], suggested["source"]), ("Festival Andino", "ai_service"))
        # La imagen se envía tal cual a Gemini, sin descargarla de ninguna URL
        download.assert_not_called()
        part = post.call_args.kwargs["json"]["contents"][-1]["parts"][1]["inline_data"]
        self.assertEqual(part["mime_type"], "image/png")
        # Solo se lee: no se guarda ningún archivo (no quedan huérfanos si el evento nunca se crea)
        self.assertEqual(suggested["image_url"], "")
        self.assertEqual(stored_flyers(), self.flyers_before)

    @patch("services.llm._session.post")
    def test_draft_from_uploaded_flyer_keeps_the_image(self, post):
        post.return_value = llm_fakes.gemini(
            {"title": "Feria", "event_type": "FERIA", "start_date": "2030-12-12T10:00:00-05:00"}
        )
        r = self.client.post(EXTRACT_URL, {"flyer": png(), "create_draft": True}, format="multipart")
        self.assertEqual(r.status_code, 200)
        event = Event.objects.get(id=r.data["event"]["id"])
        self.assertFalse(event.is_published)
        # El borrador sí conserva el afiche, como archivo del evento
        self.assertRegex(event.flyer.name, r"^events/flyers/[0-9a-f]{32}\.png$")
        self.assertEqual(set(stored_flyers()) - set(self.flyers_before), {event.flyer.name.split("/")[-1]})
        self.assertRegex(r.data["event"]["image_url"], r"^https?://.+/events/flyers/[0-9a-f]{32}\.png$")

    @override_settings(GEMINI_API_KEY="", GROQ_API_KEY="")
    def test_without_ai_the_flyer_is_still_not_stored(self):
        r = self.client.post(EXTRACT_URL, {"flyer": png(), "flyer_text": "Taller de cerámica"}, format="multipart")
        suggested = r.data["suggested_event"]
        self.assertEqual((suggested["source"], suggested["event_type"]), ("heuristic", "TALLER"))
        self.assertEqual(suggested["image_url"], "")
        self.assertEqual(stored_flyers(), self.flyers_before)

    def test_rejects_files_that_are_not_images_even_with_image_extension(self):
        r = self.client.post(EXTRACT_URL, {"flyer": png("afiche.png", b"%PDF-1.7 ...", "image/png")}, format="multipart")
        self.assertEqual(r.status_code, 400)
        self.assertIn("flyer", r.data)

    def test_rejects_files_over_the_size_limit(self):
        grande = png("grande.png", PNG + b"\x00" * (5 * 1024 * 1024))
        r = self.client.post(EXTRACT_URL, {"flyer": grande}, format="multipart")
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["flyer"], ["El afiche no puede pesar más de 5 MB."])

    def test_an_oversized_file_is_rejected_for_its_size_whatever_it_contains(self):
        pdf = png("x.png", b"%PDF" + b"\x00" * (5 * 1024 * 1024))
        r = self.client.post(EXTRACT_URL, {"flyer": pdf}, format="multipart")
        self.assertEqual(r.data["flyer"], ["El afiche no puede pesar más de 5 MB."])

    def test_needs_some_input(self):
        r = self.client.post(EXTRACT_URL, {}, format="multipart")
        self.assertEqual(r.status_code, 400)


class EventCreateWithFlyerTests(APITestCase):
    """La web envía el afiche como archivo ``flyer`` al crear el evento; antes se ignoraba."""

    def payload(self, **extra):
        start = timezone.now() + timedelta(days=10)
        return {
            "title": "Noche andina",
            "description": "Música en vivo",
            "event_type": "CONCIERTO",
            "start_date": start.isoformat(),
            "end_date": (start + timedelta(hours=3)).isoformat(),
            "location": "Pasto",
            "is_published": "false",
            **extra,
        }

    def test_artist_creates_event_with_uploaded_flyer(self):
        self.client.force_authenticate(user=ArtistUserFactory())
        r = self.client.post("/api/v1/events/", self.payload(flyer=png("afiche.jpg", JPEG, "image/jpeg")), format="multipart")
        self.assertEqual(r.status_code, 201, r.data)
        self.assertNotIn("flyer", r.data)
        self.assertRegex(r.data["image_url"], r"/events/flyers/[0-9a-f]{32}\.jpg$")
        event = Event.objects.get(id=r.data["id"])
        self.assertEqual(event.image_url, "")
        self.assertEqual(stored_file_url(event.flyer), r.data["image_url"])

    def test_invalid_flyer_is_rejected_and_no_event_is_created(self):
        self.client.force_authenticate(user=ArtistUserFactory())
        r = self.client.post("/api/v1/events/", self.payload(flyer=png("a.png", b"no soy imagen")), format="multipart")
        self.assertEqual(r.status_code, 400)
        self.assertFalse(Event.objects.exists())

    def test_json_with_image_url_still_works(self):
        self.client.force_authenticate(user=CulturalManagerFactory())
        data = {**self.payload(image_url="https://res.cloudinary.com/x/afiche.png"), "is_published": False}
        r = self.client.post("/api/v1/events/", data, format="json")
        self.assertEqual(r.status_code, 201)
        self.assertEqual(r.data["image_url"], "https://res.cloudinary.com/x/afiche.png")

    def test_organizer_replaces_the_flyer_on_update(self):
        manager = CulturalManagerFactory()
        event = EventFactory(organizer=manager, image_url="https://res.cloudinary.com/x/viejo.png")
        self.client.force_authenticate(user=manager)
        r = self.client.patch(f"/api/v1/events/{event.id}/", {"flyer": png()}, format="multipart")
        self.assertEqual(r.status_code, 200, r.data)
        event.refresh_from_db()
        self.assertEqual(event.image_url, "")
        self.assertRegex(r.data["image_url"], r"/events/flyers/[0-9a-f]{32}\.png$")
        self.assertRegex(event.flyer.name, r"^events/flyers/[0-9a-f]{32}\.png$")


class EventFlyerFilesTests(APITestCase):
    """El afiche es un archivo del evento: se reemplaza, se sustituye por una URL y se borra con él."""

    def setUp(self):
        self.manager = CulturalManagerFactory()
        self.client.force_authenticate(user=self.manager)

    def event_with_flyer(self):
        event = EventFactory(organizer=self.manager)
        event.flyer.save("viejo.png", ContentFile(PNG), save=True)
        return event

    def test_replacing_the_flyer_deletes_the_previous_file(self):
        event = self.event_with_flyer()
        old = event.flyer.name

        with self.captureOnCommitCallbacks(execute=True):
            r = self.client.patch(f"/api/v1/events/{event.id}/", {"flyer": png()}, format="multipart")

        self.assertEqual(r.status_code, 200, r.data)
        event.refresh_from_db()
        self.assertNotEqual(event.flyer.name, old)
        self.assertFalse(default_storage.exists(old))
        self.assertTrue(default_storage.exists(event.flyer.name))

    def test_switching_to_an_external_url_deletes_the_file_and_serves_the_url(self):
        event = self.event_with_flyer()
        old = event.flyer.name

        with self.captureOnCommitCallbacks(execute=True):
            r = self.client.patch(
                f"/api/v1/events/{event.id}/", {"image_url": "https://img.test/otro.png"}, format="json"
            )

        self.assertEqual(r.status_code, 200, r.data)
        self.assertEqual(r.data["image_url"], "https://img.test/otro.png")
        event.refresh_from_db()
        self.assertFalse(event.flyer)
        self.assertFalse(default_storage.exists(old))

    def test_a_legacy_url_keeps_working_untouched(self):
        event = EventFactory(organizer=self.manager, image_url="https://res.cloudinary.com/x/events/flyers/a.png")

        r = self.client.get(f"/api/v1/events/{event.id}/")

        self.assertEqual(r.data["image_url"], "https://res.cloudinary.com/x/events/flyers/a.png")

    def test_deleting_the_event_deletes_its_flyer(self):
        event = self.event_with_flyer()
        old = event.flyer.name

        with self.captureOnCommitCallbacks(execute=True):
            event.delete()

        self.assertFalse(default_storage.exists(old))

    def test_rejecting_a_pending_event_deletes_its_flyer(self):
        event = self.event_with_flyer()
        Event.objects.filter(pk=event.pk).update(is_published=False)
        self.client.force_authenticate(user=AdminUserFactory())
        old = event.flyer.name

        with self.captureOnCommitCallbacks(execute=True):
            r = self.client.post(f"/api/v1/events/{event.id}/reject/")

        self.assertEqual(r.status_code, 200, r.data)
        self.assertFalse(default_storage.exists(old))

    def test_resending_the_url_it_received_does_not_delete_the_file(self):
        event = self.event_with_flyer()
        name = event.flyer.name
        url = self.client.get(f"/api/v1/events/{event.id}/").data["image_url"]

        with self.captureOnCommitCallbacks(execute=True):
            r = self.client.patch(f"/api/v1/events/{event.id}/", {"image_url": url, "title": "Nuevo"}, format="json")

        self.assertEqual(r.status_code, 200, r.data)
        self.assertEqual(r.data["image_url"], url)
        event.refresh_from_db()
        self.assertEqual((event.flyer.name, event.title), (name, "Nuevo"))
        self.assertTrue(default_storage.exists(name))


class LegacyFlyerFilesTests(APITestCase):
    """Los afiches subidos antes de existir `Event.flyer` quedaron como URL en `image_url`."""

    def own_url(self, name):
        return urljoin(settings.API_BASE_URL, settings.MEDIA_URL) + name

    def legacy_event(self, name, url=None):
        default_storage.save(name, ContentFile(PNG))
        return EventFactory(image_url=url or self.own_url(name))

    def delete(self, event):
        with self.captureOnCommitCallbacks(execute=True):
            event.delete()

    def test_the_legacy_flyer_is_deleted_with_the_event(self):
        event = self.legacy_event("events/flyers/legado1.png")

        self.delete(event)

        self.assertFalse(default_storage.exists("events/flyers/legado1.png"))

    def test_an_external_url_is_not_touched(self):
        default_storage.save("events/flyers/ajeno.png", ContentFile(PNG))
        event = EventFactory(image_url="https://img.test/events/flyers/ajeno.png")

        self.delete(event)

        self.assertTrue(default_storage.exists("events/flyers/ajeno.png"))

    def test_an_own_url_outside_the_flyers_folder_is_not_touched(self):
        default_storage.save("avatars/otro.png", ContentFile(PNG))
        event = EventFactory(image_url=self.own_url("avatars/otro.png"))

        self.delete(event)

        self.assertTrue(default_storage.exists("avatars/otro.png"))

    def test_a_flyer_still_used_by_another_event_is_kept(self):
        event = self.legacy_event("events/flyers/compartido.png")
        EventFactory(image_url=self.own_url("events/flyers/compartido.png"))

        self.delete(event)

        self.assertTrue(default_storage.exists("events/flyers/compartido.png"))

    def test_an_event_without_image_has_nothing_to_delete(self):
        event = EventFactory()

        # Al confirmar corren otras tareas (como invalidar la caché de la agenda), pero ningún borrado de archivo
        with patch("utils.file_cleanup.delete_stored_file") as cleanup, patch(
            "apps.events.signals.delete_stored_file"
        ) as legacy, self.captureOnCommitCallbacks(execute=True):
            event.delete()

        cleanup.assert_not_called()
        legacy.assert_not_called()

    def test_replacing_the_legacy_flyer_with_a_new_file_deletes_the_old_one(self):
        manager = CulturalManagerFactory()
        event = self.legacy_event("events/flyers/reemplazo1.png")
        Event.objects.filter(pk=event.pk).update(organizer=manager)
        self.client.force_authenticate(user=manager)

        with self.captureOnCommitCallbacks(execute=True):
            r = self.client.patch(f"/api/v1/events/{event.id}/", {"flyer": png()}, format="multipart")

        self.assertEqual(r.status_code, 200, r.data)
        self.assertFalse(default_storage.exists("events/flyers/reemplazo1.png"))

    def test_replacing_the_legacy_flyer_with_another_url_deletes_the_old_one(self):
        manager = CulturalManagerFactory()
        event = self.legacy_event("events/flyers/reemplazo2.png")
        Event.objects.filter(pk=event.pk).update(organizer=manager)
        self.client.force_authenticate(user=manager)

        with self.captureOnCommitCallbacks(execute=True):
            r = self.client.patch(f"/api/v1/events/{event.id}/", {"image_url": "https://img.test/a.png"}, format="json")

        self.assertEqual(r.status_code, 200, r.data)
        self.assertFalse(default_storage.exists("events/flyers/reemplazo2.png"))

    def test_clearing_the_image_url_deletes_the_legacy_flyer(self):
        manager = CulturalManagerFactory()
        event = self.legacy_event("events/flyers/reemplazo3.png")
        Event.objects.filter(pk=event.pk).update(organizer=manager)
        self.client.force_authenticate(user=manager)

        with self.captureOnCommitCallbacks(execute=True):
            self.client.patch(f"/api/v1/events/{event.id}/", {"image_url": ""}, format="json")

        self.assertFalse(default_storage.exists("events/flyers/reemplazo3.png"))

    def test_a_shared_legacy_flyer_survives_when_one_event_replaces_it(self):
        manager = CulturalManagerFactory()
        event = self.legacy_event("events/flyers/compartido2.png")
        EventFactory(image_url=self.own_url("events/flyers/compartido2.png"))
        Event.objects.filter(pk=event.pk).update(organizer=manager)
        self.client.force_authenticate(user=manager)

        with self.captureOnCommitCallbacks(execute=True):
            self.client.patch(f"/api/v1/events/{event.id}/", {"image_url": "https://img.test/a.png"}, format="json")

        self.assertTrue(default_storage.exists("events/flyers/compartido2.png"))

    def test_editing_other_fields_keeps_the_legacy_flyer(self):
        manager = CulturalManagerFactory()
        event = self.legacy_event("events/flyers/intacto.png")
        Event.objects.filter(pk=event.pk).update(organizer=manager)
        self.client.force_authenticate(user=manager)

        with patch("utils.file_cleanup.delete_stored_file") as cleanup, patch(
            "apps.events.signals.delete_stored_file"
        ) as legacy, self.captureOnCommitCallbacks(execute=True):
            self.client.patch(f"/api/v1/events/{event.id}/", {"title": "Otro"}, format="json")

        cleanup.assert_not_called()
        legacy.assert_not_called()
        self.assertTrue(default_storage.exists("events/flyers/intacto.png"))

    def test_two_events_sharing_a_legacy_flyer_delete_it_once_when_the_account_goes(self):
        manager = CulturalManagerFactory()
        name = "events/flyers/doble.png"
        default_storage.save(name, ContentFile(PNG))
        EventFactory(organizer=manager, image_url=self.own_url(name))
        EventFactory(organizer=manager, image_url=self.own_url(name))

        with (
            patch.object(InMemoryStorage, "delete", autospec=True, side_effect=InMemoryStorage.delete) as spy,
            self.assertNoLogs("utils.file_cleanup", level="ERROR"),
            self.captureOnCommitCallbacks(execute=True),
        ):
            manager.delete()

        self.assertFalse(default_storage.exists(name))
        self.assertEqual(spy.call_count, 1)
