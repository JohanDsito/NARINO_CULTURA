from utils.exceptions import LeadingBidError


def que_va_ganando(user_id):
    """Las subastas activas en las que la cuenta tiene la puja más alta. La misma condición frena el borrado aquí y
    va en la lista de lo pendiente al eliminar la cuenta (V-0037, H)."""
    from apps.auctions.models import Auction

    return Auction.objects.filter(highest_bidder_id=user_id, status=Auction.Status.ACTIVA)


def frenar_borrado_de_quien_va_ganando(sender, instance, **kwargs):
    """Una cuenta con la puja más alta en una subasta activa no se elimina hasta que la subasta cierre: el borrado se
    llevaría su puja y dejaría la subasta con un precio sin pujador. Todas las puertas de borrado de cuentas (la propia,
    el admin de la API y el de Django) pasan por esta señal."""
    # Se bloquean las subastas que va ganando: una puja nueva que llegue a la vez espera a que termine el borrado
    if que_va_ganando(instance.pk).select_for_update().exists():
        raise LeadingBidError()
