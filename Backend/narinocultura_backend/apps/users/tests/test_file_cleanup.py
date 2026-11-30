"""Al eliminar la cuenta (o reemplazar un archivo) el archivo también sale del almacenamiento."""
from unittest.mock import patch

from django.core.files.base import ContentFile
from django.core.files.storage import default_storage
from django.core.files.storage.memory import InMemoryStorage
from django.db import transaction
from django.test import TestCase, TransactionTestCase
from rest_framework.test import APITestCase

from apps.artworks.models import ArtworkImage
from apps.users.models import User
from tests.factories import (
    ArtistProfileFactory,
    ArtworkFactory,
    MusicalWorkFactory,
    MusicianProfileFactory,
    UserFactory,
)

PASSWORD = "Test1234!"


def stored(name):
    return default_storage.exists(name)


def attach(field_file, name):
    field_file.save(name, ContentFile(b"datos"), save=True)
    return field_file.name


class DeleteAccountFilesTests(APITestCase):
    URL = "/api/v1/auth/delete-account/"

    def setUp(self):
        self.user = UserFactory()
        self.artist = ArtistProfileFactory(user=self.user)
        self.artwork = ArtworkFactory(artist=self.artist)
        self.musician = MusicianProfileFactory(user=self.user)
        self.work = MusicalWorkFactory(musician=self.musician)
        self.gallery = ArtworkImage.objects.create(artwork=self.artwork, order=1)
        self.names = [
            attach(self.user.avatar, "avatar.png"),
            attach(self.artist.profile_image, "artista.png"),
            attach(self.artwork.main_image, "portada.png"),
            attach(self.gallery.image, "galeria.png"),
            attach(self.musician.profile_image, "musico.png"),
            attach(self.work.audio_file, "tema.mp3"),
            attach(self.work.thumbnail, "miniatura.png"),
        ]
        self.client.force_authenticate(user=self.user)

    def test_deleting_the_account_deletes_every_uploaded_file(self):
        self.assertTrue(all(stored(n) for n in self.names))

        with self.captureOnCommitCallbacks(execute=True):
            r = self.client.delete(self.URL, {"password": PASSWORD}, format="json")

        self.assertEqual(r.status_code, 204)
        self.assertFalse(User.objects.filter(pk=self.user.pk).exists())
        self.assertEqual([n for n in self.names if stored(n)], [])

    def test_files_survive_if_the_transaction_is_rolled_back(self):
        user_id = self.user.pk
        with self.captureOnCommitCallbacks(execute=True) as callbacks:
            with self.assertRaises(RuntimeError), transaction.atomic():
                self.user.delete()
                raise RuntimeError("falla después de borrar")

        self.assertEqual(callbacks, [])
        self.assertTrue(User.objects.filter(pk=user_id).exists())
        self.assertTrue(all(stored(n) for n in self.names))

    def test_a_storage_failure_is_logged_and_does_not_break_the_response(self):
        with (
            patch.object(InMemoryStorage, "delete", side_effect=OSError("almacenamiento caído")),
            self.assertLogs("django.test", level="ERROR"),
            self.captureOnCommitCallbacks(execute=True),
        ):
            r = self.client.delete(self.URL, {"password": PASSWORD}, format="json")

        self.assertEqual(r.status_code, 204)
        self.assertFalse(User.objects.filter(pk=self.user.pk).exists())


class EmptyFieldsTests(TestCase):
    def test_deleting_rows_without_files_schedules_nothing_and_does_not_fail(self):
        user = UserFactory()
        ArtistProfileFactory(user=user)

        # Al confirmar corren otras tareas (como invalidar la caché del directorio), pero ningún borrado de archivo
        with patch("utils.file_cleanup.delete_stored_file") as cleanup, self.captureOnCommitCallbacks(execute=True):
            user.delete()

        cleanup.assert_not_called()
        self.assertFalse(User.objects.filter(pk=user.pk).exists())


class ReplacedFilesTests(TestCase):
    def setUp(self):
        self.user = UserFactory()
        self.old = attach(self.user.avatar, "viejo.png")

    def test_replacing_a_file_deletes_the_previous_one(self):
        with self.captureOnCommitCallbacks(execute=True):
            new = attach(self.user.avatar, "nuevo.png")

        self.assertNotEqual(new, self.old)
        self.assertFalse(stored(self.old))
        self.assertTrue(stored(new))

    def test_saving_without_changing_the_file_keeps_it(self):
        with self.captureOnCommitCallbacks(execute=True) as callbacks:
            self.user.first_name = "Otra"
            self.user.save()

        self.assertEqual(callbacks, [])
        self.assertTrue(stored(self.old))

    def test_clearing_the_field_deletes_the_previous_file(self):
        with self.captureOnCommitCallbacks(execute=True):
            self.user.avatar = None
            self.user.save()

        self.assertFalse(stored(self.old))

    def test_a_replaced_file_survives_a_rolled_back_save(self):
        with self.captureOnCommitCallbacks(execute=True):
            with self.assertRaises(RuntimeError), transaction.atomic():
                self.user.avatar = "otro/archivo.png"
                self.user.save()
                raise RuntimeError("revertida")

        self.assertTrue(stored(self.old))

    def test_a_row_that_no_longer_exists_has_nothing_to_replace(self):
        User.objects.filter(pk=self.user.pk)._raw_delete(using="default")

        with self.captureOnCommitCallbacks(execute=True) as callbacks:
            self.user.avatar = "otro/archivo.png"
            self.user.save()

        self.assertEqual(callbacks, [])

class NoFilesLeftBehindTests(TestCase):
    def test_a_failed_deletion_in_the_storage_is_logged_as_an_error(self):
        user = UserFactory()
        name = attach(user.avatar, "avatar.png")

        with (
            patch.object(InMemoryStorage, "delete", return_value=False),
            self.assertLogs("utils.file_cleanup", level="ERROR") as logs,
            self.captureOnCommitCallbacks(execute=True),
        ):
            user.delete()

        self.assertIn(name, logs.output[0])

    def test_a_replaced_file_that_cannot_be_deleted_is_also_logged(self):
        user = UserFactory()
        old = attach(user.avatar, "viejo.png")

        with (
            patch.object(InMemoryStorage, "delete", return_value=False),
            self.assertLogs("utils.file_cleanup", level="ERROR") as logs,
            self.captureOnCommitCallbacks(execute=True),
        ):
            attach(user.avatar, "nuevo.png")

        self.assertIn(old, logs.output[0])

    def test_saving_other_fields_does_not_query_the_previous_row(self):
        user = UserFactory()
        attach(user.avatar, "avatar.png")

        with self.assertNumQueries(1):
            user.save(update_fields=["last_login"])

    def test_saving_the_file_field_with_update_fields_still_replaces_it(self):
        user = UserFactory()
        old = attach(user.avatar, "viejo.png")
        user.avatar = ContentFile(b"nuevo", name="nuevo.png")

        with self.captureOnCommitCallbacks(execute=True):
            user.save(update_fields=["avatar"])

        self.assertFalse(stored(old))
        self.assertTrue(stored(user.avatar.name))

    def test_loading_fixtures_does_not_touch_files(self):
        user = UserFactory()
        old = attach(user.avatar, "viejo.png")
        user.avatar = "otro/archivo.png"

        with self.captureOnCommitCallbacks(execute=True) as callbacks:
            User.save_base(user, raw=True)

        self.assertEqual(callbacks, [])
        self.assertTrue(stored(old))


class UploadFailureTests(TransactionTestCase):
    """Sin ATOMIC_REQUESTS, on_commit corre al instante: el archivo viejo no puede borrarse antes de subir el nuevo."""

    def test_if_the_new_upload_fails_the_previous_file_still_exists(self):
        user = UserFactory()
        old = attach(user.avatar, "viejo.png")
        user.avatar = ContentFile(b"nuevo", name="nuevo.png")

        with patch.object(InMemoryStorage, "save", side_effect=OSError("subida fallida")):
            with self.assertRaises(OSError):
                user.save()

        self.assertTrue(stored(old))
        self.assertEqual(User.objects.get(pk=user.pk).avatar.name, old)

    def test_after_a_successful_upload_the_previous_file_is_deleted(self):
        user = UserFactory()
        old = attach(user.avatar, "viejo.png")

        new = attach(user.avatar, "nuevo.png")

        self.assertFalse(stored(old))
        self.assertTrue(stored(new))
