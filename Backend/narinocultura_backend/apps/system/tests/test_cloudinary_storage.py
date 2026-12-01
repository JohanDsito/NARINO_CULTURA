"""django-cloudinary-storage con la configuración de producción (PREFIX vacío, hotfix 1.8.5).

Con el PREFIX por defecto (MEDIA_URL) la librería pedía a Cloudinary la carpeta
"https://res.cloudinary.com/<cloud>/musicians/profiles". Cloudinary guardó "https:/..." (una barra) en el
public_id y url() le volvió a anteponer el dominio: la foto quedaba con la URL duplicada y respondía 404.
"""
from unittest.mock import patch

from django.core.files.base import ContentFile
from django.test import SimpleTestCase

from apps.events.tests.test_legacy_flyer_name import CLOUD, CLOUD_URL, real_cloudinary_storage
from utils.media import legacy_flyer_name


def upload_like_cloudinary(storage, name):
    """Sube con la clase real de la librería; Cloudinary responde como en producción: carpeta (sin barras
    dobles) + nombre del archivo + sufijo aleatorio. Devuelve (carpeta enviada, nombre guardado)."""
    sent = {}

    def fake_upload(file, **options):
        sent.update(options)
        folder = "/".join(part for part in options["folder"].split("/") if part)
        stem = file.name.rsplit("/", 1)[-1].rsplit(".", 1)[0]
        return {"public_id": f"{folder}/{stem}_abc123"}

    with patch("cloudinary.uploader.upload", side_effect=fake_upload):
        saved = storage.save(name, ContentFile(b"\xff\xd8\xffdatos"))
    return sent["folder"], saved


class EmptyPrefixTests(SimpleTestCase):
    def test_the_folder_is_the_relative_path_and_the_url_is_the_standard_one(self):
        with real_cloudinary_storage("") as storage:
            folder, saved = upload_like_cloudinary(storage, "musicians/profiles/6bd36cbd28a54ab5b4837fd4ff95fe65.jpg")
            self.assertEqual(folder, "musicians/profiles")
            self.assertEqual(saved, "musicians/profiles/6bd36cbd28a54ab5b4837fd4ff95fe65_abc123")
            self.assertEqual(
                storage.url(saved), f"{CLOUD_URL}image/upload/v1/musicians/profiles/6bd36cbd28a54ab5b4837fd4ff95fe65_abc123"
            )

    def test_the_old_media_url_prefix_produced_the_duplicated_url(self):
        """El error que corrige el hotfix, reproducido con la librería real."""
        with real_cloudinary_storage(CLOUD_URL) as storage:
            folder, saved = upload_like_cloudinary(storage, "musicians/profiles/foto.jpg")
            self.assertEqual(folder, f"{CLOUD_URL}musicians/profiles")
            self.assertTrue(saved.startswith("https:/res.cloudinary.com/"))
            self.assertTrue(storage.url(saved).startswith(f"{CLOUD_URL}https:/"))

    def test_files_uploaded_before_keep_working(self):
        with real_cloudinary_storage("") as storage:
            # Guardados con la URL completa: la librería los trata como remotos y devuelve la misma URL
            old = f"{CLOUD_URL}musicians/profiles/descarga_1_yoxzec"
            self.assertEqual(storage.url(old), old)
            # Guardados como public_id relativo: URL estándar del mismo recurso
            self.assertEqual(
                storage.url("artworks/covers/luna__xe7xyp"), f"{CLOUD_URL}image/upload/v1/artworks/covers/luna__xe7xyp"
            )

    def test_legacy_flyer_name_round_trip_with_empty_prefix(self):
        with real_cloudinary_storage("") as storage:
            _, saved = upload_like_cloudinary(storage, "events/flyers/afiche.png")
            url = storage.url(saved)
            self.assertEqual(legacy_flyer_name(url, storage), saved)
            self.assertIsNone(legacy_flyer_name(url.replace(f"/{CLOUD}/", "/otro/"), storage))
            with patch("cloudinary.uploader.destroy", return_value={"result": "ok"}) as destroy:
                self.assertIs(storage.delete(saved), True)
            destroy.assert_called_once_with(saved, invalidate=True, resource_type="image")
