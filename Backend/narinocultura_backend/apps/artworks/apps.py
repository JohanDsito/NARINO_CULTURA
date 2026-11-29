from django.apps import AppConfig


class ArtworksConfig(AppConfig):
    default_auto_field = "django.db.models.BigAutoField"
    name = "apps.artworks"
    label = "artworks"

    def ready(self):
        from utils.file_cleanup import register_file_cleanup

        from .models import Artwork, ArtworkImage

        register_file_cleanup(Artwork, "main_image")
        register_file_cleanup(ArtworkImage, "image")
