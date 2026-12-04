"""Lo que una cuenta tiene por cerrar antes de eliminarse (V-0037, parte H).

Eliminar la cuenta con una venta sin entregar deja al comprador sin a quién reclamarle; con una compra sin entregar o
un reclamo abierto, deja el caso a medias; con una subasta viva, se llevaría las pujas de otros; con un pago en curso,
Wompi podría aprobarlo sin cuenta ni obra. Por eso
`DeleteAccountAPIView` responde 409 con esta lista, en frases para la persona, antes de borrar nada. Las señales de
borrado siguen como respaldo si algo cambia entre la revisión y el borrado."""
from __future__ import annotations

from django.db.models import Q

_EN_CURSO = ("POR_DESPACHAR", "ENVIADO", "LISTO_PARA_RECOGER")


def _frase(n: int, singular: str, plural: str) -> str:
    return (singular if n == 1 else plural).format(n=n)


def pendientes(user) -> list[str]:
    """Las frases de lo que falta cerrar, en orden fijo; vacía si la cuenta se puede eliminar."""
    from apps.auctions.models import Auction
    from apps.auctions.signals import que_va_ganando
    from apps.marketplace.models import Order
    from apps.shipping.models import Claim, Shipment
    from services.marketplace_service import MarketplaceService

    # V-0037 (I): una compra de prueba del piloto no se entrega nunca; si contara, nadie del piloto podría irse
    pagadas = Shipment.objects.filter(order__status=Order.Status.PAGADO, order__is_pilot_test=False)
    ventas = pagadas.filter(seller=user, status__in=_EN_CURSO).count()
    compras = pagadas.filter(order__buyer=user, status__in=_EN_CURSO).count()
    # Las mismas condiciones que frenan el borrado en las señales: su orden por pagar o una obra suya en la de otro
    pagos = (
        MarketplaceService.pagos_en_curso()
        .filter(Q(order__buyer=user) | Q(order__items__artwork__artist__user=user))
        .values("order").distinct().count()
    )
    reclamos = pagadas.filter(Q(seller=user) | Q(order__buyer=user), status=Shipment.Status.EN_RECLAMO).count()
    # V-0037 (F): a quien se le debe un reembolso hay que mandarle la referencia
    reembolsos = Claim.objects.filter(shipment__order__buyer=user, status=Claim.Status.POR_REEMBOLSAR).count()

    propias = Auction.objects.filter(artwork__artist__user=user)
    activas = propias.filter(status=Auction.Status.ACTIVA).count()
    por_pagar = Order.objects.filter(status=Order.Status.PENDIENTE, order_type=Order.Type.SUBASTA)
    esperan_pago = (
        propias.filter(status=Auction.Status.CERRADA)
        .filter(Q(payment_order__in=por_pagar) | Q(second_offer_order__in=por_pagar))
        .count()
    )
    va_ganando = que_va_ganando(user.pk).count()
    ganadas = por_pagar.filter(buyer=user, auction__isnull=False).count()
    ofertas = por_pagar.filter(buyer=user, auction_second_offer__isnull=False).count()

    frases = []
    if ventas:
        frases.append(_frase(ventas, "Tienes 1 venta por entregar: entrégala antes de eliminar tu cuenta.",
                             "Tienes {n} ventas por entregar: entrégalas antes de eliminar tu cuenta."))
    if compras:
        frases.append(_frase(compras, "Tienes 1 compra sin entregar: espera a recibirla antes de eliminar tu cuenta.",
                             "Tienes {n} compras sin entregar: espera a recibirlas antes de eliminar tu cuenta."))
    if pagos:
        frases.append(_frase(pagos,
                             "Hay 1 pago en curso: espera a que Wompi lo confirme o lo rechace antes de eliminar tu "
                             "cuenta.",
                             "Hay {n} pagos en curso: espera a que Wompi los confirme o los rechace antes de eliminar "
                             "tu cuenta."))
    if reclamos:
        frases.append(_frase(reclamos,
                             "Tienes 1 reclamo abierto: espera a que se resuelva antes de eliminar tu cuenta.",
                             "Tienes {n} reclamos abiertos: espera a que se resuelvan antes de eliminar tu cuenta."))
    if reembolsos:
        frases.append(_frase(reembolsos,
                             "Tienes 1 reembolso en curso: espera a recibirlo antes de eliminar tu cuenta.",
                             "Tienes {n} reembolsos en curso: espera a recibirlos antes de eliminar tu cuenta."))
    if activas:
        frases.append(_frase(activas, "Tienes 1 subasta activa: espera a que termine antes de eliminar tu cuenta.",
                             "Tienes {n} subastas activas: espera a que terminen antes de eliminar tu cuenta."))
    if esperan_pago:
        frases.append(_frase(esperan_pago,
                             "1 obra tuya subastada espera el pago: espera a que se pague o venza el plazo antes de "
                             "eliminar tu cuenta.",
                             "{n} obras tuyas subastadas esperan el pago: espera a que se paguen o venza el plazo "
                             "antes de eliminar tu cuenta."))
    if va_ganando:
        frases.append(_frase(va_ganando, "Vas ganando 1 subasta: espera a que cierre antes de eliminar tu cuenta.",
                             "Vas ganando {n} subastas: espera a que cierren antes de eliminar tu cuenta."))
    if ganadas:
        frases.append(_frase(ganadas, "Tienes 1 subasta ganada sin pagar: págala antes de eliminar tu cuenta.",
                             "Tienes {n} subastas ganadas sin pagar: págalas antes de eliminar tu cuenta."))
    if ofertas:
        frases.append(_frase(ofertas,
                             "Tienes 1 oferta por tu puja sin responder: págala o recházala antes de eliminar tu "
                             "cuenta.",
                             "Tienes {n} ofertas por tu puja sin responder: págalas o recházalas antes de eliminar "
                             "tu cuenta."))
    return frases
