def cancel_shipments_of_closed_order(sender, instance, **kwargs):
    """Una orden cancelada (no se pagó a tiempo, el pago se rechazó o la obra se borró) o reembolsada ya no se envía:
    sus envíos sin entregar quedan CANCELADOS. Todas las puertas que cancelan una orden la guardan con `save()`."""
    from apps.marketplace.models import Order
    from apps.shipping.models import Shipment

    if instance.status in (Order.Status.CANCELADO, Order.Status.REEMBOLSADO):
        Shipment.objects.filter(order=instance).exclude(
            status__in=(Shipment.Status.ENTREGADO, Shipment.Status.CANCELADO)
        ).update(status=Shipment.Status.CANCELADO)
