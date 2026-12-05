"""Ayudantes de las pruebas de la logística de compra (V-0037): los «Envíos» de un artista, una dirección del
comprador y el cuerpo del checkout con la entrega elegida."""
from decimal import Decimal

from apps.shipping.models import Address, ShippingSettings

PASTO = "52001"
IPIALES = "52356"
CALI = "76001"


def envios(perfil, **campos) -> ShippingSettings:
    """Despacha desde Pasto: $8.000 en Pasto, $15.000 en el resto de Nariño y $25.000 en el resto de Colombia, y deja
    recoger en el taller."""
    datos = {
        "origin_municipality": PASTO,
        "ships": True,
        "rate_local": Decimal("8000.00"),
        "rate_department": Decimal("15000.00"),
        "rate_national": Decimal("25000.00"),
        "pickup": True,
        "pickup_address": "Taller de la calle 18 # 25-40, Pasto",
        "pickup_schedule": "Lunes a viernes, de 9 a. m. a 5 p. m.",
        "dispatch_days": 5,
        **campos,
    }
    return ShippingSettings.objects.update_or_create(artist=perfil, defaults=datos)[0]


def direccion(user, municipality=PASTO, **campos) -> Address:
    datos = {
        "recipient_name": "Carmen Rosero",
        "recipient_phone": "300 123 4567",
        "municipality": municipality,
        "address_line": "Carrera 27 # 14-50",
        "neighborhood": "Las Cuadras",
        "instructions": "Timbre del segundo piso",
        "is_default": not Address.objects.filter(user=user).exists(),
        **campos,
    }
    return Address.objects.create(user=user, **datos)


def entrega(artistas, method="RECOGER", address=None, total=None) -> dict:
    """El cuerpo del checkout con la misma forma de entrega para cada artista y el total esperado."""
    body = {"deliveries": [{"artist_id": str(a.id), "method": method} for a in artistas]}
    if address is not None:
        body["address_id"] = str(address.id)
    if total is not None:
        body["expected_total"] = str(total)
    return body


def comprar(user, method="RECOGER", address=None):
    """El checkout del carrito como lo hace un cliente: cotiza, elige la misma entrega para cada artista y confirma el
    total. Los artistas del carrito deben tener sus «Envíos» (`envios`)."""
    from apps.marketplace.models import Order
    from services.marketplace_service import MarketplaceService

    address_id = address.id if address else None
    grupos = MarketplaceService.quote(user=user, address_id=address_id)["groups"]
    elegidas = {g["artist_id"]: method for g in grupos}
    total = MarketplaceService.quote(user=user, address_id=address_id, deliveries=elegidas)["total"]
    return MarketplaceService.checkout(
        user=user,
        order_type=Order.Type.COMPRA_DIRECTA,
        address_id=address_id,
        deliveries=elegidas,
        expected_total=Decimal(total),
    )


def con_entrega(order, method="RECOGER"):
    """Le pone a una orden armada a mano el envío de cada artista (recoger en persona, sin costo), como si el
    comprador lo hubiera elegido: sin él no se puede pagar."""
    from apps.shipping.models import Shipment

    # Una orden de prueba sin renglones lleva un envío sin artista: basta para que se pueda pagar
    vendedores = {item.seller_id: item.artist_name for item in order.items.exclude(seller=None)} or {None: ""}
    for seller_id, nombre in vendedores.items():
        Shipment.objects.create(order=order, seller_id=seller_id, artist_name=nombre, method=method)
    return order


def listo_para_vender(perfil):
    """Le pone al artista lo que hace falta para vender (V-0037, parte E): sus datos de pago y sus «Envíos»."""
    from apps.artists.models import PayoutAccount

    PayoutAccount.objects.update_or_create(
        artist=perfil,
        defaults={
            "holder_name": perfil.artistic_name or "Titular",
            "document_type": PayoutAccount.DocumentType.CC,
            "document_number": "1085123456",
            "method": PayoutAccount.Method.BANCO,
            "bank_name": "Banco de Bogotá",
            "account_type": PayoutAccount.AccountType.AHORROS,
            "account_number": "0012345678",
        },
    )
    envios(perfil)
    return perfil
