from django.apps import AppConfig


class ShippingConfig(AppConfig):
    default_auto_field = "django.db.models.BigAutoField"
    name = "apps.shipping"
    label = "shipping"

    def ready(self):
        from django.db.models.signals import post_save

        from apps.marketplace.models import Order

        from .signals import cancel_shipments_of_closed_order

        post_save.connect(cancel_shipments_of_closed_order, sender=Order, dispatch_uid="cancel_shipments_of_closed_order")
