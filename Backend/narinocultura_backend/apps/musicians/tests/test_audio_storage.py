"""El audio va al almacenamiento de video de Cloudinary (que sí admite mp3) cuando Cloudinary está configurado."""
import sys
import types
from unittest.mock import patch

from django.core.files.base import ContentFile
from django.core.files.storage import storages
from django.core.files.storage.memory import InMemoryStorage
from django.test import SimpleTestCase, TestCase, override_settings

from apps.musicians.models import MusicalWork, audio_storage
from tests.factories import MusicalWorkFactory

CLOUDINARY = {"CLOUDINARY_CLOUD_NAME": "nube", "CLOUDINARY_API_KEY": "k", "CLOUDINARY_API_SECRET": "s"}


class FakeVideoStorage(InMemoryStorage):
    """Sustituye a VideoMediaCloudinaryStorage: no hay credenciales para hablar con el Cloudinary real."""


class AudioStorageSelectionTests(SimpleTestCase):
    @override_settings(**CLOUDINARY)
    def test_with_cloudinary_configured_the_audio_uses_the_video_storage(self):
        # El paquete real exige credenciales en el entorno al importarse: se sustituye por un módulo falso
        fake_module = types.ModuleType("cloudinary_storage.storage")
        fake_module.VideoMediaCloudinaryStorage = FakeVideoStorage
        with patch.dict(sys.modules, {"cloudinary_storage.storage": fake_module}):
            self.assertIsInstance(audio_storage(), FakeVideoStorage)

    @override_settings(CLOUDINARY_CLOUD_NAME="", CLOUDINARY_API_KEY="", CLOUDINARY_API_SECRET="")
    def test_without_cloudinary_the_default_storage_is_used(self):
        self.assertIs(audio_storage(), storages["default"])

    @override_settings(CLOUDINARY_CLOUD_NAME="nube", CLOUDINARY_API_KEY="k", CLOUDINARY_API_SECRET="")
    def test_incomplete_credentials_fall_back_to_the_default_storage(self):
        self.assertIs(audio_storage(), storages["default"])


class AudioFileDeletionTests(TestCase):
    def test_the_audio_goes_through_the_field_storage_on_delete(self):
        work = MusicalWorkFactory()
        field = MusicalWork._meta.get_field("audio_file")
        fake = FakeVideoStorage()
        name = fake.save("musicians/audio/tema.mp3", ContentFile(b"mp3"))
        MusicalWork.objects.filter(pk=work.pk).update(audio_file=name)

        with patch.object(field, "storage", fake), self.captureOnCommitCallbacks(execute=True):
            MusicalWork.objects.get(pk=work.pk).delete()

        self.assertFalse(fake.exists(name))
