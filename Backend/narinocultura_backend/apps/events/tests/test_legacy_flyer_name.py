"""Nombre del afiche legado según el almacenamiento: ida y vuelta con django-cloudinary-storage y rutas hostiles."""
import os
from contextlib import contextmanager
from unittest.mock import patch
from urllib.parse import urljoin

import cloudinary
from django.conf import settings
from django.core.files.base import ContentFile
from django.core.files.storage.memory import InMemoryStorage
from django.test import SimpleTestCase, override_settings

from utils.media import legacy_flyer_name

CLOUD = "nube"
CLOUD_URL = f"https://res.cloudinary.com/{CLOUD}/"
FAKE_ENV = {"CLOUDINARY_CLOUD_NAME": CLOUD, "CLOUDINARY_API_KEY": "k", "CLOUDINARY_API_SECRET": "s"}


@contextmanager
def real_cloudinary_storage(prefix):
    """La clase real de la librería con un cloud falso (sin red) y el PREFIX indicado (por defecto, MEDIA_URL).

    Las credenciales falsas van en el entorno durante todo el bloque: la librería vuelve a leerlas cada vez que
    cambia un setting (override_settings) y falla si no las encuentra."""
    previous = {key: getattr(cloudinary.config(), key, None) for key in ("cloud_name", "api_key", "api_secret")}
    with patch.dict(os.environ, FAKE_ENV):
        from cloudinary_storage import app_settings, storage

        cloudinary.config(cloud_name=CLOUD, api_key="k", api_secret="s", secure=True)
        try:
            with override_settings(MEDIA_URL=CLOUD_URL), patch.object(app_settings, "PREFIX", prefix):
                yield storage.MediaCloudinaryStorage()
        finally:
            cloudinary.config(**previous)

def saved_public_id(storage, name):
    """Lo que devuelve `storage.save`: el public_id = carpeta (con el prefijo de la librería) + nombre de archivo."""
    with patch("cloudinary.uploader.upload", side_effect=lambda file, **options: {"public_id": f"{options['folder']}/{file.name}"}):
        return storage.save(name, ContentFile(b"datos"))


class CloudinaryRoundTripTests(SimpleTestCase):
    def check_round_trip(self, prefix):
        with real_cloudinary_storage(prefix) as storage:
            saved = saved_public_id(storage, "events/flyers/abc123")
            # save antepone el prefijo; delete NO lo antepone: debe recibir exactamente este nombre
            self.assertEqual(saved, storage._prepend_prefix("events/flyers/abc123"))
            self.assertNotEqual(saved, "events/flyers/abc123")

            url = storage.url(saved)
            self.assertTrue(url.startswith(CLOUD_URL))
            name = legacy_flyer_name(url, storage)

            self.assertEqual(name, saved)
            with patch("cloudinary.uploader.destroy", return_value={"result": "ok"}) as destroy:
                self.assertIs(storage.delete(name), True)
            destroy.assert_called_once_with(saved, invalidate=True, resource_type="image")

    def test_with_the_default_prefix_which_is_the_media_url(self):
        self.check_round_trip(CLOUD_URL)

    def test_with_the_production_prefix_the_url_is_the_public_id_itself(self):
        with real_cloudinary_storage(CLOUD_URL) as storage:
            saved = saved_public_id(storage, "events/flyers/abc123")

            # La librería de Cloudinary trata un public_id que empieza por https:// como remoto
            self.assertEqual(storage.url(saved), saved)

    def test_with_the_production_prefix_rejects_other_clouds_and_traversal(self):
        with real_cloudinary_storage(CLOUD_URL) as storage:
            good = f"{CLOUD_URL}events/flyers/abc"
            self.assertEqual(legacy_flyer_name(f"{good}?x=1", storage), good)
            for bad in (
                "https://res.cloudinary.com/otro/events/flyers/abc",
                f"{CLOUD_URL}events/flyers/../../avatars/x",
                f"{CLOUD_URL}events/flyers/%2e%2E/x",
                f"{CLOUD_URL}otra/events/flyers/abc",
            ):
                self.assertIsNone(legacy_flyer_name(bad, storage), bad)

    def test_with_a_folder_prefix(self):        self.check_round_trip("media/")

    def test_a_url_with_version_query_string_and_extension_resolves_the_same_name(self):
        with real_cloudinary_storage("media/") as storage:
            saved = saved_public_id(storage, "events/flyers/abc123")
            url = storage.url(saved)

            self.assertEqual(legacy_flyer_name(f"{url}?_a=1", storage), saved)
            self.assertEqual(legacy_flyer_name(url.replace("/v1/", "/v987/"), storage), saved)
            self.assertEqual(legacy_flyer_name(f"{url}#frag", storage), saved)

    def test_rejects_another_cloud_other_hosts_and_other_folders(self):
        with real_cloudinary_storage("media/") as storage:
            valid = "image/upload/v1/media/events/flyers/abc"
            self.assertIsNotNone(legacy_flyer_name(f"{CLOUD_URL}{valid}", storage))
            for bad in (
                f"https://res.cloudinary.com/otro/{valid}",
                f"https://evil.test/{CLOUD}/{valid}",
                f"http://res.cloudinary.com/{CLOUD}/{valid}",
                f"{CLOUD_URL}image/upload/v1/media/otra/events/flyers/abc",
                f"{CLOUD_URL}image/upload/v1/events/flyers/abc",
                f"{CLOUD_URL}image/fetch/v1/media/events/flyers/abc",
                f"{CLOUD_URL}media/events/flyers/abc",
            ):
                self.assertIsNone(legacy_flyer_name(bad, storage), bad)

    def test_rejects_traversal_literal_and_encoded(self):
        with real_cloudinary_storage("media/") as storage:
            base = f"{CLOUD_URL}image/upload/v1/media/events/flyers/"
            for tail in (
                "../../avatars/x",
                "%2e%2e/%2E%2E/avatars/x",
                "%2E%2e/x",
                "%252e%252e/x",
                "..%5Cx",
                "a\\b",
            ):
                self.assertIsNone(legacy_flyer_name(base + tail, storage), tail)


class LocalDiskTests(SimpleTestCase):
    storage = InMemoryStorage()

    def own(self, name):
        return urljoin(settings.API_BASE_URL, settings.MEDIA_URL) + name

    def test_the_valid_case_returns_the_exact_stored_name(self):
        self.assertEqual(
            legacy_flyer_name(self.own("events/flyers/abc.png"), self.storage), "events/flyers/abc.png"
        )

    def test_a_query_string_is_ignored(self):
        self.assertEqual(
            legacy_flyer_name(self.own("events/flyers/abc.png") + "?v=2", self.storage), "events/flyers/abc.png"
        )

    def test_rejects_traversal_literal_and_encoded(self):
        for tail in (
            "events/flyers/../../avatars/x.png",
            "events/flyers/%2e%2e/%2e%2e/avatars/x.png",
            "events/flyers/%2E%2E/x.png",
            "events/flyers/%252e%252e/x.png",
            "events/flyers/..%5Cx.png",
            "events/flyers/a\\b.png",
            "events/flyers/./x.png",
            "events/flyers//x.png",
        ):
            self.assertIsNone(legacy_flyer_name(self.own(tail), self.storage), tail)

    def test_rejects_the_flyers_folder_in_the_middle_of_another_path(self):
        for tail in ("otra/events/flyers/x.png", "avatars/events/flyers/x.png", "x/../events/flyers/y.png"):
            self.assertIsNone(legacy_flyer_name(self.own(tail), self.storage), tail)

    def test_rejects_other_sites_and_relative_urls(self):
        name = "events/flyers/x.png"
        for url in (
            f"https://img.test{settings.MEDIA_URL}{name}",
            f"https://img.test/{name}",
            f"{settings.MEDIA_URL}{name}",
            "https://img.test/a.png",
            "",
        ):
            self.assertIsNone(legacy_flyer_name(url, self.storage), url)
