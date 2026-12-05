"""Para vender hay que tener datos de pago y envíos (V-0037, parte E): sin los primeros no hay a dónde transferirle
al artista, y sin los segundos el comprador no puede elegir cómo recibir la obra.

Se exige al crear una obra, al abrir una subasta y cuando el administrador publica una obra. La respuesta dice qué
falta (`missing`), para que la web y la app lleven a completarlo.

Las obras de prueba del piloto (V-0036) no generan liquidaciones: no piden datos de pago. Los envíos sí, porque quien
la compra en la prueba elige «Recoger en persona»."""
from __future__ import annotations

from rest_framework import status
from rest_framework.exceptions import APIException

DATOS_DE_PAGO = "payout_account"
ENVIOS = "shipping"

_AL_ARTISTA = {
    (DATOS_DE_PAGO, ENVIOS): "Para vender, primero completa tus datos de pago y tus envíos en tu perfil.",
    (DATOS_DE_PAGO,): "Para vender, primero completa tus datos de pago en tu perfil: así sabemos a dónde transferirte.",
    (ENVIOS,): "Para vender, primero configura tus envíos en tu perfil: cómo entregas tus obras y cuánto cobras.",
}
_AL_ADMIN = {
    (DATOS_DE_PAGO, ENVIOS): "sus datos de pago y sus envíos",
    (DATOS_DE_PAGO,): "sus datos de pago",
    (ENVIOS,): "sus envíos",
}
_LO_QUE_TE_FALTA = {
    (DATOS_DE_PAGO, ENVIOS): "tus datos de pago y tus envíos",
    (DATOS_DE_PAGO,): "tus datos de pago",
    (ENVIOS,): "tus envíos",
}


def faltantes(perfil, *, de_prueba: bool = False) -> tuple[str, ...]:
    """Lo que le falta al perfil artístico para vender, en orden fijo; vacío si tiene todo. Una obra de prueba del
    piloto (`de_prueba`) no pide datos de pago, porque no genera liquidación, ni envíos, porque se recoge en el punto de
    prueba (V-0037, I); lo que se sume a la lista sí se le pide."""
    from apps.artists.models import PayoutAccount
    from apps.shipping.models import ShippingSettings

    faltan = []
    if not de_prueba and not PayoutAccount.objects.filter(artist=perfil).exists():
        faltan.append(DATOS_DE_PAGO)
    if not de_prueba and not ShippingSettings.objects.filter(artist=perfil).exists():
        faltan.append(ENVIOS)
    return tuple(faltan)


def texto_para_el_admin(faltan: tuple[str, ...]) -> str:
    return _AL_ADMIN[faltan]


def texto_para_el_artista(faltan: tuple[str, ...]) -> str:
    """«tus datos de pago y tus envíos», como en el aviso de la bandeja."""
    return _LO_QUE_TE_FALTA[faltan]


def seccion_del_perfil(faltan: tuple[str, ...]) -> str:
    """Dónde se completa lo primero que falta, en «Mi perfil» del artista (los mismos anclas de la web)."""
    return "/dashboard/profile#datos-de-pago" if DATOS_DE_PAGO in faltan else "/dashboard/profile#envios"


class FaltanDatosParaVender(APIException):
    status_code = status.HTTP_400_BAD_REQUEST
    default_code = "faltan_datos_para_vender"

    def __init__(self, faltan: tuple[str, ...], detail: str | None = None, status_code: int | None = None):
        super().__init__({"detail": detail or _AL_ARTISTA[faltan], "missing": list(faltan)})
        if status_code is not None:
            self.status_code = status_code


def exigir(perfil, *, de_prueba: bool = False) -> None:
    """Lanza FaltanDatosParaVender (400) si al artista le falta algo para vender."""
    faltan = faltantes(perfil, de_prueba=de_prueba)
    if faltan:
        raise FaltanDatosParaVender(faltan)


def vendedores_sin_datos():
    """Los artistas con obras a la venta o en subasta a los que les falta algo para venderlas, por nombre, cada uno
    con `for_sale` (cuántas) y `faltan`. Sus compradores no pueden pagarles hasta que lo completen."""
    from django.db.models import Count, Exists, OuterRef, Q

    from apps.artists.models import ArtistProfile, PayoutAccount
    from apps.artworks.models import Artwork
    from apps.shipping.models import ShippingSettings

    a_la_venta = Q(artworks__status__in=(Artwork.Status.DISPONIBLE, Artwork.Status.EN_SUBASTA))
    perfiles = (
        ArtistProfile.objects.annotate(
            for_sale=Count("artworks", filter=a_la_venta, distinct=True),
            reales=Count("artworks", filter=a_la_venta & Q(artworks__is_pilot_test=False), distinct=True),
            tiene_pago=Exists(PayoutAccount.objects.filter(artist=OuterRef("pk"))),
            tiene_envios=Exists(ShippingSettings.objects.filter(artist=OuterRef("pk"))),
        )
        .filter(Q(reales__gt=0, tiene_pago=False) | Q(for_sale__gt=0, tiene_envios=False))
        .select_related("user")
        .order_by("artistic_name")
    )
    for perfil in perfiles:
        perfil.faltan = tuple(
            clave for clave, falta in ((DATOS_DE_PAGO, perfil.reales and not perfil.tiene_pago),
                                       (ENVIOS, not perfil.tiene_envios))
            if falta
        )
        yield perfil
