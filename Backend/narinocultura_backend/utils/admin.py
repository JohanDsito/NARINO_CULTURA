from django.contrib import messages
from django.db import transaction

from apps.artworks.models import Artwork
from utils.exceptions import PaymentInProgressError


class PaymentSafeDeleteMixin:
    """Borrar desde /admin/ algo que arrastra obras (la obra, su perfil de artista o su usuario) no puede cancelar
    una compra que se está pagando: el servicio lanza PaymentInProgressError, que el admin de Django no conoce y
    terminaría en un 500.

    - En la pantalla de confirmación (y en la acción "eliminar seleccionados") el pago en curso aparece como objeto
      protegido, igual que Django trata cualquier otro objeto protegido: no ofrece borrar.
    - Si aun así el pago se inicia entre la confirmación y el borrado, el error se muestra como mensaje del admin.
    """

    # Ruta desde Artwork hasta el objeto que se borra (p. ej. "artist" o "artist__user")
    artworks_lookup = None

    def affected_artworks(self, objs):
        return Artwork.objects.filter(**{f"{self.artworks_lookup}__in": objs})

    def get_deleted_objects(self, objs, request):
        from services.marketplace_service import MarketplaceService

        deleted, model_count, perms_needed, protected = super().get_deleted_objects(objs, request)
        if MarketplaceService.payment_in_progress_for(self.affected_artworks(objs)):
            protected = [*protected, str(PaymentInProgressError.default_detail)]
        return deleted, model_count, perms_needed, protected

    def delete_model(self, request, obj):
        try:
            # Con su propio savepoint: el admin ya corre dentro de una transacción y el error no debe romperla
            with transaction.atomic():
                super().delete_model(request, obj)
        except PaymentInProgressError as exc:
            self.message_user(request, str(exc.detail), level=messages.ERROR)

    def delete_queryset(self, request, queryset):
        try:
            with transaction.atomic():
                super().delete_queryset(request, queryset)
        except PaymentInProgressError as exc:
            self.message_user(request, str(exc.detail), level=messages.ERROR)
