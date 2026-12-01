"""Rutas de los archivos subidos: cortas, únicas y sin el nombre original (hotfix 1.8.4).

En producción, subir la foto de perfil de un músico con un nombre largo de teléfono respondía 500:
PostgreSQL rechazaba la ruta por pasar de los 100 caracteres de la columna. SQLite no aplica ese
límite, por eso estas pruebas revisan el largo de la ruta en lugar de esperar el error de la base.
"""
import io
import re

from django.apps import apps
from django.core.files.uploadedfile import SimpleUploadedFile
from django.db import models
from django.test import SimpleTestCase
from PIL import Image
from rest_framework.test import APITestCase

from tests.factories import ArtistProfileFactory, MusicianProfileFactory
from utils.media import UPLOAD_PATH_MAX_LENGTH, UniqueUploadPath

LONG_PHONE_NAME = "WhatsApp Image 2026-11-30 at 7.36.12 PM (1) - copia de la foto de perfil para Nariño Cultura.JPEG"


def jpeg(name=LONG_PHONE_NAME):
    buf = io.BytesIO()
    Image.new("RGB", (32, 32), (200, 50, 50)).save(buf, "JPEG")
    return SimpleUploadedFile(name, buf.getvalue(), content_type="image/jpeg")


class UniqueUploadPathTests(SimpleTestCase):
    def test_uses_a_uuid_and_keeps_only_a_clean_extension(self):
        path = UniqueUploadPath("musicians/profiles/")(None, LONG_PHONE_NAME)
        self.assertRegex(path, r"^musicians/profiles/[0-9a-f]{32}\.jpeg$")

    def test_discards_odd_or_missing_extensions(self):
        upload = UniqueUploadPath("avatars")
        self.assertRegex(upload(None, "foto"), r"^avatars/[0-9a-f]{32}$")
        self.assertRegex(upload(None, "foto.tar.gz;rm -rf"), r"^avatars/[0-9a-f]{32}$")
        self.assertRegex(upload(None, "audio.Mp3"), r"^avatars/[0-9a-f]{32}\.mp3$")

    def test_equality_keeps_migrations_stable(self):
        # makemigrations compara el upload_to deconstruido: la misma carpeta no debe generar migraciones nuevas
        self.assertEqual(UniqueUploadPath("events/flyers/"), UniqueUploadPath("events/flyers"))
        self.assertNotEqual(UniqueUploadPath("events/flyers"), UniqueUploadPath("avatars"))
        self.assertNotEqual(UniqueUploadPath("avatars"), "avatars")
        self.assertEqual(UniqueUploadPath("avatars").deconstruct()[1], ("avatars",))

    def test_two_uploads_with_the_same_name_do_not_collide(self):
        upload = UniqueUploadPath("artworks/covers")
        self.assertNotEqual(upload(None, "obra.png"), upload(None, "obra.png"))

    def test_every_file_field_uses_short_unique_paths(self):
        """Ningún campo de archivo del proyecto vuelve a guardar el nombre original."""
        fields = [
            f"{model._meta.label}.{field.name}"
            for model in apps.get_models()
            if model.__module__.startswith("apps.")
            for field in model._meta.get_fields()
            if isinstance(field, models.FileField)
            and not (isinstance(field.upload_to, UniqueUploadPath) and field.max_length == UPLOAD_PATH_MAX_LENGTH)
        ]
        self.assertEqual(fields, [])


class ProfilePhotoWithLongNameTests(APITestCase):
    def assert_short_unique(self, name, folder):
        self.assertRegex(name, rf"^{re.escape(folder)}/[0-9a-f]{{32}}\.jpeg$")
        self.assertLess(len(name), 100)

    def test_musician_photo_with_long_phone_name(self):
        profile = MusicianProfileFactory()
        self.client.force_authenticate(user=profile.user)
        r = self.client.patch(f"/api/v1/musicians/{profile.slug}/", {"profile_image": jpeg()}, format="multipart")
        self.assertEqual(r.status_code, 200, r.data)
        profile.refresh_from_db()
        self.assert_short_unique(profile.profile_image.name, "musicians/profiles")
        self.assertTrue(r.data["profile_image_url"].endswith(profile.profile_image.name))

    def test_artist_photo_with_long_phone_name(self):
        artist = ArtistProfileFactory()
        self.client.force_authenticate(user=artist.user)
        r = self.client.patch(f"/api/v1/artists/{artist.slug}/", {"profile_image": jpeg()}, format="multipart")
        self.assertEqual(r.status_code, 200, r.data)
        artist.refresh_from_db()
        self.assert_short_unique(artist.profile_image.name, "artists/profiles")
