from django.apps import AppConfig


class MusiciansConfig(AppConfig):
    default_auto_field = "django.db.models.BigAutoField"
    name = "apps.musicians"
    verbose_name = "Músicos"

    def ready(self):
        from utils.file_cleanup import register_file_cleanup

        from .models import MusicalWork, MusicianProfile

        register_file_cleanup(MusicianProfile, "profile_image")
        register_file_cleanup(MusicalWork, "audio_file", "thumbnail")
