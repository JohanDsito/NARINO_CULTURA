"""Para vender hay que tener datos de pago y envíos (V-0037, parte E): sin los primeros no hay a dónde transferirle
al artista, y sin los segundos el comprador no puede elegir cómo recibir la obra.

Se exige al crear una obra, al abrir una subasta y cuando el administrador publica una obra. La respuesta dice qué
falta (`missing`), para que la web y la app lleven a completarlo."""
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


def faltantes(perfil) -> tuple[str, ...]:
    """Lo que le falta al perfil artístico para vender, en orden fijo; vacío si tiene todo."""
    from apps.artists.models import PayoutAccount
    from apps.shipping.models import ShippingSettings

    faltan = []
    if not PayoutAccount.objects.filter(artist=perfil).exists():
        faltan.append(DATOS_DE_PAGO)
    if not ShippingSettings.objects.filter(artist=perfil).exists():
        faltan.append(ENVIOS)
    return tuple(faltan)


def texto_para_el_admin(faltan: tuple[str, ...]) -> str:
    return _AL_ADMIN[faltan]


class FaltanDatosParaVender(APIException):
    status_code = status.HTTP_400_BAD_REQUEST
    default_code = "faltan_datos_para_vender"

    def __init__(self, faltan: tuple[str, ...], detail: str | None = None, status_code: int | None = None):
        super().__init__({"detail": detail or _AL_ARTISTA[faltan], "missing": list(faltan)})
        if status_code is not None:
            self.status_code = status_code


def exigir(perfil) -> None:
    """Lanza FaltanDatosParaVender (400) si al artista le falta algo para vender."""
    faltan = faltantes(perfil)
    if faltan:
        raise FaltanDatosParaVender(faltan)
