from django.apps import AppConfig
from django.db.models.signals import post_delete


class EventsConfig(AppConfig):
    default_auto_field = "django.db.models.BigAutoField"
    name = "apps.events"
    label = "events"

    def ready(self):
        from utils.file_cleanup import register_file_cleanup
        from utils.list_cache import register_list_cache_invalidation

        from .models import Event
        from .signals import delete_legacy_flyer

        register_file_cleanup(Event, "flyer")
        register_list_cache_invalidation("events", Event)
        # La agenda trae el contacto público del organizador (#512): también se invalida cuando cambian sus perfiles.
        # Los cambios de su cuenta la invalidan en users/me (MeAPIView), solo si tocan esos datos.
        from apps.artists.models import ArtistProfile
        from apps.musicians.models import MusicianProfile

        register_list_cache_invalidation("events", ArtistProfile, MusicianProfile)
        post_delete.connect(delete_legacy_flyer, sender=Event, dispatch_uid="events:delete_legacy_flyer")

