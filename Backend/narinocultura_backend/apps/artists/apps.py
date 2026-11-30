from django.apps import AppConfig


class ArtistsConfig(AppConfig):
    default_auto_field = "django.db.models.BigAutoField"
    name = "apps.artists"
    label = "artists"

    def ready(self):
        from apps.artworks.models import Artwork, ArtworkImage, Category
        from utils.file_cleanup import register_file_cleanup
        from utils.list_cache import register_list_cache_invalidation

        from .models import ArtistProfile, Follow, PortfolioItem

        register_file_cleanup(ArtistProfile, "profile_image")
        register_file_cleanup(PortfolioItem, "image", "video")
        register_list_cache_invalidation("artists", ArtistProfile, Follow, Artwork)
        # El catálogo se registra aquí y no en apps/artworks (zona de V, C-0002): muestra el nombre del artista
        register_list_cache_invalidation("artworks", Artwork, ArtworkImage, ArtistProfile, Category)
