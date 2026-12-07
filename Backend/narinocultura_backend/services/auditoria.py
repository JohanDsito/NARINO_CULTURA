"""Registro de auditoría de la administración (HU-07, HU-31, HU-42). Ver apps.administration.models.AuditLog."""
from __future__ import annotations

from apps.administration.models import AuditLog

Accion = AuditLog.Action

# El tipo de cada objeto como lo lee la administración en el panel
TIPOS = {
    "user": "cuenta",
    "artwork": "obra",
    "auction": "subasta",
    "event": "evento",
    "claim": "reclamo",
    "transaction": "cobro",
    "payout": "pago a artista",
}


def etiqueta(objeto) -> str:
    """Cómo se reconoce el objeto en el registro aunque después se borre."""
    for campo in ("email", "title", "reference"):
        valor = getattr(objeto, campo, "")
        if valor:
            return str(valor)[:255]
    obra = getattr(objeto, "artwork", None)
    if obra is not None:
        return obra.title[:255]
    # Cobros y pagos a artistas: la orden a la que pertenecen
    if getattr(objeto, "order_id", None):
        return f"Orden {str(objeto.order_id)[:8].upper()}"
    return str(objeto.pk)


def cambios(antes: dict, despues: dict) -> dict:
    """{campo: [antes, después]} de los campos que cambiaron."""
    return {campo: [antes.get(campo), valor] for campo, valor in despues.items() if antes.get(campo) != valor}


def registrar(actor, accion: str, objeto, *, cambios: dict | None = None, detalle: str = "") -> AuditLog:
    return AuditLog.objects.create(
        actor=actor,
        actor_email=actor.email,
        action=accion,
        target_type=TIPOS[objeto._meta.model_name],
        target_id=str(objeto.pk),
        target_label=etiqueta(objeto),
        changes=cambios or {},
        detail=detalle,
    )
