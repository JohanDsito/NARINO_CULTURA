from django.apps import AppConfig


class AuctionsConfig(AppConfig):
    default_auto_field = "django.db.models.BigAutoField"
    name = "apps.auctions"
    label = "auctions"

    def ready(self):
        from django.contrib.auth import get_user_model
        from django.db.models.signals import pre_delete

        from .signals import frenar_borrado_de_quien_va_ganando

        pre_delete.connect(
            frenar_borrado_de_quien_va_ganando,
            sender=get_user_model(),
            dispatch_uid="auctions:frenar_borrado_de_quien_va_ganando",
        )
