from utils.exceptions import LeadingBidError


def frenar_borrado_de_quien_va_ganando(sender, instance, **kwargs):
    """Una cuenta con la puja más alta en una subasta activa no se elimina hasta que la subasta cierre: el borrado se
    llevaría su puja y dejaría la subasta con un precio sin pujador. Todas las puertas de borrado de cuentas (la propia,
    el admin de la API y el de Django) pasan por esta señal."""
    from apps.auctions.models import Auction

    # Se bloquean las subastas que va ganando: una puja nueva que llegue a la vez espera a que termine el borrado
    if Auction.objects.select_for_update().filter(highest_bidder_id=instance.pk, status=Auction.Status.ACTIVA).exists():
        raise LeadingBidError()
