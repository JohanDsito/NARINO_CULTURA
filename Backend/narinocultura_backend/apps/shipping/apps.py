from django.apps import AppConfig


class ShippingConfig(AppConfig):
    default_auto_field = "django.db.models.BigAutoField"
    name = "apps.shipping"
    label = "shipping"

    def ready(self):
        from django.db.models.signals import post_save

        from apps.marketplace.models import Order
        from utils.file_cleanup import register_file_cleanup

        from .models import ClaimPhoto, Shipment
        from .signals import cancel_shipments_of_closed_order

        post_save.connect(cancel_shipments_of_closed_order, sender=Order, dispatch_uid="cancel_shipments_of_closed_order")
        # El comprobante de la guía y las fotos de un reclamo no quedan en el almacenamiento cuando su fila se borra
        # (una respuesta del artista que se reemplaza, un reclamo o un envío que desaparece)
        register_file_cleanup(Shipment, "proof_image")
        register_file_cleanup(ClaimPhoto, "image")
