from services.marketplace_service import MarketplaceService
from utils.exceptions import AuctionInProgressError


def cancel_pending_orders_of_deleted_artwork(sender, instance, **kwargs):
    """Una obra que se elimina ya no se puede comprar: sus órdenes aún por pagar se cancelan.

    Primero, una subasta viva (activa, o cerrada con la orden del ganador o del segundo postor sin pagar) frena el
    borrado: la cascada se llevaría las pujas y esa orden. Todas las puertas de borrado (obra, perfil de artista,
    cuenta, admin de la API y de Django) pasan por esta señal."""
    from apps.auctions.models import Auction
    from apps.marketplace.models import Order

    # Se bloquea solo la fila de la subasta (sin select_related: Postgres rechaza FOR UPDATE en un outer join)
    auction = Auction.objects.select_for_update().filter(artwork_id=instance.pk).first()
    if auction is not None:
        if auction.status == Auction.Status.ACTIVA:
            raise AuctionInProgressError()
        # La orden del ganador o la oferta al segundo postor (#508), si siguen por pagar
        pending = [pk for pk in (auction.payment_order_id, auction.second_offer_order_id) if pk is not None]
        if (
            auction.status == Auction.Status.CERRADA
            and pending
            and Order.objects.filter(pk__in=pending, status=Order.Status.PENDIENTE).exists()
        ):
            raise AuctionInProgressError()
    MarketplaceService.cancel_pending_orders_for_artwork(instance)
