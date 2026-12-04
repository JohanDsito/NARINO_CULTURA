"""Entrega de las compras (V-0037, RF45): zona y costo del envío, cotización del carrito, la entrega de una orden de
subasta y los envíos que nacen con cada orden.

La zona y el costo los calcula siempre el servidor: el cliente elige la forma de entrega y la dirección, nunca manda
el costo. Si entre la cotización y el pago el total cambió, el checkout responde 409 con el total nuevo."""
from __future__ import annotations

import secrets
from dataclasses import dataclass, field
from datetime import date, timedelta
from decimal import Decimal
from functools import cache

import holidays
from django.conf import settings
from django.utils import timezone

from apps.shipping import divipola
from apps.shipping.models import Address, DeliveryMethod, Shipment, ShippingSettings, Zone

NO_CONFIGURA = "Este artista aún no configura sus envíos."
NO_ENVIA = "Este artista no envía por transportadora."
NO_ENVIA_A_ZONA = "Este artista no envía {destino}."
SIN_DIRECCION = "Elige una dirección para calcular el envío."
NO_RECOGE = "Este artista no ofrece recoger en persona."
SOLO_RECOGER_EN_EL_PILOTO = "Las obras de prueba del piloto se recogen en persona."
# Una obra de prueba del piloto queda «lista para recoger» al día hábil siguiente al pago
DIAS_DE_PRUEBA = 1
# Sin ambigüedad al dictarlo: sin 0/O ni 1/I/L
_ALFABETO_CODIGO = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"


class TotalChangedError(Exception):
    """El total que vio el comprador ya no es el que cobraría la plataforma (cambió una tarifa o una dirección)."""

    def __init__(self, total: Decimal):
        super().__init__("El total cambió desde que lo revisaste. Revisa el resumen antes de pagar.")
        self.total = total


@cache
def _festivos(year: int):
    return holidays.Colombia(years=year)


def es_habil(dia: date) -> bool:
    return dia.weekday() < 5 and dia not in _festivos(dia.year)


def sumar_dias_habiles(inicio: date, dias: int) -> date:
    """La fecha a `dias` hábiles después de `inicio`, sin contar sábados, domingos ni festivos de Colombia."""
    dia = inicio
    while dias > 0:
        dia += timedelta(days=1)
        if es_habil(dia):
            dias -= 1
    return dia


def fin_del_plazo_de_reclamo(entregado: date) -> date:
    """El último día para reportar un problema o ejercer el retracto: el 5.º día hábil después de la entrega, completo
    (Términos, § Problemas con un pedido). Es la única frontera del plazo: la usan los reclamos, la liberación del pago
    y `venta_cerrada`."""
    return sumar_dias_habiles(entregado, settings.PAYOUT_HOLD_BUSINESS_DAYS)


def fecha_de_liberacion(entregado: date) -> date:
    """El pago al artista se libera el día siguiente al fin del plazo de reclamo, nunca antes de que se cierre."""
    return fin_del_plazo_de_reclamo(entregado) + timedelta(days=1)


def en_plazo_de_reclamo(envio: Shipment) -> bool:
    """De un envío entregado: hoy es, a más tardar, el último día para reclamar."""
    return timezone.localdate() <= fin_del_plazo_de_reclamo(timezone.localdate(envio.delivered_at))


def venta_cerrada(envio: Shipment) -> bool:
    """La venta ya no necesita los datos de quien recibe: el envío se canceló, o se entregó y terminó el plazo de
    reclamo. Un envío con reclamo no está ENTREGADO."""
    if envio.status == Shipment.Status.CANCELADO:
        return True
    return envio.status == Shipment.Status.ENTREGADO and not en_plazo_de_reclamo(envio)


def zona(origen: str, destino: str) -> str:
    if origen == destino:
        return Zone.LOCAL
    if origen[:2] == destino[:2]:
        return Zone.DEPARTAMENTO
    return Zone.NACIONAL


@dataclass
class Opcion:
    method: str
    available: bool
    cost: Decimal | None = None
    zone: str = ""
    reason: str = ""

    def data(self) -> dict:
        return {
            "method": self.method,
            "available": self.available,
            "cost": None if self.cost is None else f"{self.cost:.2f}",
            "zone": self.zone,
            "reason": self.reason,
        }


def opciones(config: ShippingSettings | None, address: Address | None) -> list[Opcion]:
    """Las formas de entrega de un artista para una dirección: cuáles hay, cuánto cuestan y, si no hay, por qué."""
    if config is None:
        return [
            Opcion(DeliveryMethod.ENVIO, False, reason=NO_CONFIGURA),
            Opcion(DeliveryMethod.RECOGER, False, reason=NO_CONFIGURA),
        ]
    if not config.ships:
        envio = Opcion(DeliveryMethod.ENVIO, False, reason=NO_ENVIA)
    elif address is None:
        envio = Opcion(DeliveryMethod.ENVIO, False, reason=SIN_DIRECCION)
    else:
        z = zona(config.origin_municipality, address.municipality)
        tarifa = config.rate_for(z)
        if tarifa is None:
            envio = Opcion(DeliveryMethod.ENVIO, False, zone=z, reason=NO_ENVIA_A_ZONA.format(destino=_destino(z, config)))
        else:
            envio = Opcion(DeliveryMethod.ENVIO, True, cost=tarifa, zone=z)
    recoger = (
        Opcion(DeliveryMethod.RECOGER, True, cost=Decimal("0.00"))
        if config.pickup
        else Opcion(DeliveryMethod.RECOGER, False, reason=NO_RECOGE)
    )
    return [envio, recoger]


def opciones_de_prueba() -> list[Opcion]:
    """Las obras de prueba del piloto (V-0037, I) se recogen gratis en el punto de prueba, sin importar los «Envíos»
    del artista: así la T5 no pide una dirección real y marcar la obra como de prueba basta para comprarla."""
    return [
        Opcion(DeliveryMethod.ENVIO, False, reason=SOLO_RECOGER_EN_EL_PILOTO),
        Opcion(DeliveryMethod.RECOGER, True, cost=Decimal("0.00")),
    ]


def _destino(z: str, config: ShippingSettings) -> str:
    """«a Pasto», «al resto de Nariño» o «al resto de Colombia», según la zona y el origen del artista."""
    origen = divipola.municipio(config.origin_municipality)
    if z == Zone.LOCAL:
        return f"a {origen.nombre}"
    if z == Zone.DEPARTAMENTO:
        return f"al resto de {origen.departamento_nombre}"
    return "al resto de Colombia"


@dataclass
class Grupo:
    """Lo que un artista vende en el carrito o en la orden, con su entrega."""

    seller: object
    artist: object
    artist_name: str
    # (obra, precio): el precio es el del carrito o, en una subasta, la puja ganadora
    lineas: list
    config: ShippingSettings | None
    opciones: list[Opcion] = field(default_factory=list)
    elegida: Opcion | None = None

    @property
    def de_prueba(self) -> bool:
        """Todas sus obras son de prueba del piloto: se recogen en el punto de prueba."""
        return all(a.is_pilot_test for a, _ in self.lineas)

    @property
    def dias_de_despacho(self) -> int | None:
        if self.de_prueba:
            return DIAS_DE_PRUEBA
        return self.config.dispatch_days if self.config else None

    @property
    def subtotal(self) -> Decimal:
        return sum((precio for _, precio in self.lineas), Decimal("0.00"))

    def data(self) -> dict:
        return {
            "artist_id": str(self.artist.id),
            "artist_name": self.artist_name,
            "items": [{"artwork_id": str(a.id), "title": a.title, "price": f"{p:.2f}"} for a, p in self.lineas],
            "subtotal": f"{self.subtotal:.2f}",
            "dispatch_days": self.dias_de_despacho,
            # Las obras de prueba del piloto se recogen en el punto de prueba: el cliente no pide dirección por ellas
            "pilot_test": self.de_prueba,
            "options": [o.data() for o in self.opciones],
            "selected": self.elegida.method if self.elegida else None,
            "shipping_cost": None if self.elegida is None else f"{self.elegida.cost:.2f}",
        }


def config_de(artist) -> ShippingSettings | None:
    """Los «Envíos» del artista; llegan con `select_related("…artist__shipping_settings")` para no consultar uno a uno."""
    try:
        return artist.shipping_settings
    except ShippingSettings.DoesNotExist:
        return None


def agrupar(lineas, address: Address | None) -> list[Grupo]:
    """Las obras `(obra, precio)` por artista, en el orden en que aparecen, con sus formas de entrega para la
    dirección."""
    grupos: dict = {}
    for artwork, precio in lineas:
        artist = artwork.artist
        if artist.id not in grupos:
            config = config_de(artist)
            grupos[artist.id] = Grupo(artist.user, artist, artist.artistic_name, [], config, opciones(config, address))
        grupos[artist.id].lineas.append((artwork, precio))
    for grupo in grupos.values():
        if grupo.de_prueba:
            grupo.opciones = opciones_de_prueba()
    return list(grupos.values())


def elegir(grupos: list[Grupo], entregas: dict[str, str] | None) -> None:
    """Aplica la forma de entrega elegida para cada artista (`{artist_id: método}`). Si falta una o no está
    disponible, ValueError con el motivo."""
    if entregas is None:
        return
    for grupo in grupos:
        metodo = entregas.get(str(grupo.artist.id))
        if metodo is None:
            raise ValueError(f"Elige cómo recibir las obras de {grupo.artist_name}.")
        opcion = {o.method: o for o in grupo.opciones}[metodo]
        if not opcion.available:
            raise ValueError(f"{grupo.artist_name}: {opcion.reason}")
        grupo.elegida = opcion


def resumen(grupos: list[Grupo]) -> dict:
    obras = sum((g.subtotal for g in grupos), Decimal("0.00"))
    envio = sum((g.elegida.cost for g in grupos if g.elegida), Decimal("0.00"))
    completo = all(g.elegida for g in grupos)
    return {
        "groups": [g.data() for g in grupos],
        "items_total": f"{obras:.2f}",
        "shipping_total": f"{envio:.2f}" if completo else None,
        "total": f"{obras + envio:.2f}" if completo else None,
    }


def total(grupos: list[Grupo]) -> Decimal:
    return sum((g.subtotal + g.elegida.cost for g in grupos), Decimal("0.00"))


def direccion_de(user, address_id) -> Address | None:
    if address_id is None:
        return None
    address = Address.objects.filter(user=user, id=address_id).first()
    if address is None:
        raise ValueError("La dirección no existe.")
    return address


def crear_envios(order, grupos: list[Grupo], address: Address | None) -> list[Shipment]:
    """Un envío por artista con la copia inmutable de la entrega elegida."""
    envios = []
    for grupo in grupos:
        opcion, config = grupo.elegida, grupo.config
        envio = Shipment(
            order=order,
            seller=grupo.seller,
            artist_name=grupo.artist_name,
            method=opcion.method,
            zone=opcion.zone,
            cost=opcion.cost,
            dispatch_days=grupo.dias_de_despacho,
        )
        if opcion.method == DeliveryMethod.ENVIO:
            municipio = divipola.municipio(address.municipality)
            envio.recipient_name = address.recipient_name
            envio.recipient_phone = address.recipient_phone
            envio.municipality = address.municipality
            envio.municipality_name = municipio.nombre
            envio.department_name = municipio.departamento_nombre
            envio.address_line = address.address_line
            envio.neighborhood = address.neighborhood
            envio.instructions = address.instructions
        elif grupo.de_prueba:
            envio.pickup_address = settings.PILOT_PICKUP_POINT
        else:
            envio.pickup_address = config.pickup_address
            envio.pickup_schedule = config.pickup_schedule
        envio.save()
        envios.append(envio)
    return envios


def al_pagarse(order) -> None:
    """La orden se pagó: corre el plazo de despacho de cada envío y se genera el código para recoger."""
    hoy = timezone.localdate()
    for envio in order.shipments.filter(dispatch_due_date=None):
        envio.dispatch_due_date = sumar_dias_habiles(hoy, envio.dispatch_days)
        if envio.method == DeliveryMethod.RECOGER:
            envio.pickup_code = "".join(secrets.choice(_ALFABETO_CODIGO) for _ in range(6))
        envio.save(update_fields=["dispatch_due_date", "pickup_code", "updated_at"])
