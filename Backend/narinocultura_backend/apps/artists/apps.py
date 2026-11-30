from django.apps import AppConfig


class ArtistsConfig(AppConfig):
    default_auto_field = "django.db.models.BigAutoField"
    name = "apps.artists"
    label = "artists"

    def ready(self):
        from utils.file_cleanup import register_file_cleanup

        from .models import ArtistProfile, PortfolioItem

        register_file_cleanup(ArtistProfile, "profile_image")
        register_file_cleanup(PortfolioItem, "image", "video")
