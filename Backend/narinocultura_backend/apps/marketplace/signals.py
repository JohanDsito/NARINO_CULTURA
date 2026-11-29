from services.marketplace_service import MarketplaceService


def cancel_pending_orders_of_deleted_artwork(sender, instance, **kwargs):
    """Una obra que se elimina ya no se puede comprar: sus órdenes aún por pagar se cancelan."""
    MarketplaceService.cancel_pending_orders_for_artwork(instance)
