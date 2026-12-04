"""Compras y pujas del piloto (V-0036): las obras de prueba solo se compran dentro de una sesión del piloto, y quien
está en una sesión solo compra obras de prueba. Así el pago de prueba de Wompi nunca vende una obra real ni deja una
venta falsa en los datos de un artista.

Una sesión está activa mientras su participante no termina y dura lo mismo que el código de ingreso (12 horas)."""

from __future__ import annotations

from datetime import timedelta

from django.utils import timezone

EN_EL_PILOTO = "En la prueba piloto, compra la obra de los datos de la tarea."
PUJA_EN_EL_PILOTO = "En la prueba piloto, puja en la subasta de los datos de la tarea."
SOLO_EN_EL_PILOTO = "Esta obra es de prueba del piloto: solo se compra dentro de una sesión del piloto."
PUJA_SOLO_EN_EL_PILOTO = "Esta subasta es de prueba del piloto: solo se puja dentro de una sesión del piloto."


def en_sesion_activa(user) -> bool:
    """`True` si la cuenta está enlazada a una sesión del piloto que todavía no termina."""
    from apps.pilot.models import PilotSession
    from services.pilot_guide_service import HORAS_VIGENCIA

    if not getattr(user, "is_authenticated", False):
        return False
    return PilotSession.objects.filter(
        participant=user,
        finished_at__isnull=True,
        created_at__gte=timezone.now() - timedelta(hours=HORAS_VIGENCIA),
    ).exists()


def revisar_compra(user, artworks) -> bool:
    """Lanza `ValueError` si la compra mezcla el piloto con lo real. Devuelve si la compra es de prueba."""
    de_prueba = [a.is_pilot_test for a in artworks]
    if en_sesion_activa(user):
        if not all(de_prueba):
            raise ValueError(EN_EL_PILOTO)
        return True
    if any(de_prueba):
        raise ValueError(SOLO_EN_EL_PILOTO)
    return False


def revisar_puja(user, auction) -> None:
    """Lo mismo para pujar: la subasta de una obra de prueba es solo del piloto, y en el piloto solo se puja en ella."""
    if en_sesion_activa(user):
        if not auction.artwork.is_pilot_test:
            raise ValueError(PUJA_EN_EL_PILOTO)
    elif auction.artwork.is_pilot_test:
        raise ValueError(PUJA_SOLO_EN_EL_PILOTO)
