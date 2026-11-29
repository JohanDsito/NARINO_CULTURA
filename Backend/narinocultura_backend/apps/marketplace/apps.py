from django.apps import AppConfig


class MarketplaceConfig(AppConfig):
    default_auto_field = "django.db.models.BigAutoField"
    name = "apps.marketplace"
    label = "marketplace"

    def ready(self):
        from django.db.models.signals import pre_delete

        from apps.artworks.models import Artwork

        from .signals import cancel_pending_orders_of_deleted_artwork

        pre_delete.connect(
            cancel_pending_orders_of_deleted_artwork,
            sender=Artwork,
            dispatch_uid="marketplace:cancel_pending_orders_of_deleted_artwork",
        )

