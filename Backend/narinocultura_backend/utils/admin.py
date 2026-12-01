from django.contrib import messages
from django.core.exceptions import ValidationError as DjangoValidationError
from django.db import transaction
from django.db.models import Q
from rest_framework import serializers

from apps.artworks.models import Artwork
from utils.exceptions import AuctionInProgressError, PaymentInProgressError
from utils.media import check_upload


class PaymentSafeDeleteMixin:
    """Borrar desde /admin/ algo que arrastra obras (la obra, su perfil de artista o su usuario) no puede cancelar
    una compra que se está pagando ni una subasta viva: el servicio lanza PaymentInProgressError (o la señal
    AuctionInProgressError), que el admin de Django no conoce y terminarían en un 500.

    - En la pantalla de confirmación (y en la acción "eliminar seleccionados") el pago en curso aparece como objeto
      protegido, igual que Django trata cualquier otro objeto protegido: no ofrece borrar.
    - Si aun así el pago se inicia entre la confirmación y el borrado, el error se muestra como mensaje del admin.
    """

    # Ruta desde Artwork hasta el objeto que se borra (p. ej. "artist" o "artist__user")
    artworks_lookup = None

    def affected_artworks(self, objs):
        return Artwork.objects.filter(**{f"{self.artworks_lookup}__in": objs})

    @staticmethod
    def live_auction_for(artworks) -> bool:
        """True si alguna obra tiene una subasta activa, o cerrada con la orden del ganador sin pagar.
        Solo informa (sin bloquear): la decisión definitiva la toma la señal de borrado de la obra."""
        from apps.auctions.models import Auction
        from apps.marketplace.models import Order

        return Auction.objects.filter(artwork__in=artworks).filter(
            Q(status=Auction.Status.ACTIVA)
            | Q(status=Auction.Status.CERRADA, payment_order__status=Order.Status.PENDIENTE)
        ).exists()

    def get_deleted_objects(self, objs, request):
        from services.marketplace_service import MarketplaceService

        deleted, model_count, perms_needed, protected = super().get_deleted_objects(objs, request)
        if MarketplaceService.payment_in_progress_for(self.affected_artworks(objs)):
            protected = [*protected, str(PaymentInProgressError.default_detail)]
        if self.live_auction_for(self.affected_artworks(objs)):
            protected = [*protected, str(AuctionInProgressError.default_detail)]
        return deleted, model_count, perms_needed, protected

    def delete_model(self, request, obj):
        try:
            # Con su propio savepoint: el admin ya corre dentro de una transacción y el error no debe romperla
            with transaction.atomic():
                super().delete_model(request, obj)
        except (PaymentInProgressError, AuctionInProgressError) as exc:
            self.message_user(request, str(exc.detail), level=messages.ERROR)

    def delete_queryset(self, request, queryset):
        try:
            with transaction.atomic():
                super().delete_queryset(request, queryset)
        except (PaymentInProgressError, AuctionInProgressError) as exc:
            self.message_user(request, str(exc.detail), level=messages.ERROR)


class UploadRulesAdminMixin:
    """Los archivos que se suben desde /admin/ pasan por la misma regla que en la API (`utils/media.py`): formato
    reconocido por los primeros bytes y tope por campo, con los mismos mensajes.

    `upload_rules` dice la regla de cada campo de archivo del modelo (`{"main_image": IMAGE_UPLOAD}`). Un archivo que
    no cambia no se vuelve a revisar: Django solo valida lo que se acaba de subir."""

    upload_rules: dict = {}

    def formfield_for_dbfield(self, db_field, request, **kwargs):
        formfield = super().formfield_for_dbfield(db_field, request, **kwargs)
        rule = self.upload_rules.get(db_field.name)
        if rule is not None and formfield is not None:
            formfield.validators = [*formfield.validators, _admin_upload_validator(rule)]
        return formfield


def _admin_upload_validator(rule):
    def validar(upload):
        try:
            check_upload(upload, rule)
        except serializers.ValidationError as exc:
            raise DjangoValidationError(str(exc.detail[0])) from None

    return validar
