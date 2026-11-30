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
        post_delete.connect(delete_legacy_flyer, sender=Event, dispatch_uid="events:delete_legacy_flyer")

