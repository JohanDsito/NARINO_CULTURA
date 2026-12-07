from django.conf import settings
from django.db import models

from utils.models import TimeStampedUUIDModel


class AuditLog(TimeStampedUUIDModel):
    """Registro de auditoría (HU-07, HU-31, HU-42): qué hizo la administración, quién, cuándo, sobre qué y qué cambió.

    Solo se escribe; nadie lo edita ni lo borra desde la plataforma. Guarda el correo de quien actuó y el nombre de lo
    que se tocó para que el registro se siga leyendo aunque después se borre la cuenta o la obra."""

    class Action(models.TextChoices):
        USUARIO_CREADO = "USUARIO_CREADO", "Creó una cuenta"
        USUARIO_EDITADO = "USUARIO_EDITADO", "Editó una cuenta"
        USUARIO_ELIMINADO = "USUARIO_ELIMINADO", "Eliminó una cuenta"
        PUJAS_HABILITADAS = "PUJAS_HABILITADAS", "Habilitó las pujas"
        OBRA_APROBADA = "OBRA_APROBADA", "Aprobó una obra"
        OBRA_RECHAZADA = "OBRA_RECHAZADA", "Rechazó una obra"
        OBRA_RETIRADA = "OBRA_RETIRADA", "Retiró una obra del catálogo"
        OBRA_ELIMINADA = "OBRA_ELIMINADA", "Eliminó una obra"
        SUBASTA_APROBADA = "SUBASTA_APROBADA", "Aprobó una subasta"
        SUBASTA_RECHAZADA = "SUBASTA_RECHAZADA", "Rechazó una subasta"
        EVENTO_APROBADO = "EVENTO_APROBADO", "Aprobó un evento"
        EVENTO_RECHAZADO = "EVENTO_RECHAZADO", "Rechazó un evento"
        RECLAMO_RESUELTO = "RECLAMO_RESUELTO", "Resolvió un reclamo"
        RECLAMO_CUENTA_PEDIDA = "RECLAMO_CUENTA_PEDIDA", "Pidió la cuenta para un reembolso"
        RECLAMO_REEMBOLSADO = "RECLAMO_REEMBOLSADO", "Registró el reembolso de un reclamo"
        COBRO_REEMBOLSADO = "COBRO_REEMBOLSADO", "Registró la devolución de un cobro"
        PAGO_A_ARTISTA = "PAGO_A_ARTISTA", "Registró un pago a un artista"

    actor = models.ForeignKey(settings.AUTH_USER_MODEL, on_delete=models.SET_NULL, null=True, related_name="+")
    actor_email = models.EmailField(blank=True)
    action = models.CharField(max_length=30, choices=Action.choices)
    target_type = models.CharField(max_length=30)
    target_id = models.CharField(max_length=64)
    target_label = models.CharField(max_length=255, blank=True)
    # {"campo": [antes, después]}: solo lo que cambió
    changes = models.JSONField(default=dict, blank=True)
    detail = models.TextField(blank=True)

    class Meta:
        ordering = ["-created_at"]
        indexes = [models.Index(fields=["action", "-created_at"]), models.Index(fields=["target_type", "target_id"])]

    def __str__(self):
        return f"{self.actor_email} · {self.get_action_display()} · {self.target_label}"
