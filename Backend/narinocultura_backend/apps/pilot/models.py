"""Prueba piloto guiada (Apéndice C): la app guía al participante tarea por tarea y lo que pasa en su sesión queda aquí,
sin cronómetro a mano. Solo lleva el código del participante (P01…): el nombre y el documento quedan en el papel."""

import secrets

from django.conf import settings
from django.db import models

from utils.models import TimeStampedUUIDModel

# Sin 0/O, 1/I/L: el observador lo dicta y el participante lo escribe en el celular
ALFABETO_INGRESO = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"


def codigo_de_ingreso() -> str:
    return "".join(secrets.choice(ALFABETO_INGRESO) for _ in range(6))


class PilotSession(TimeStampedUUIDModel):
    class Profile(models.TextChoices):
        CREADOR = "Creador", "Creador"
        COMPRADOR = "Comprador", "Comprador"
        GESTOR = "Gestor", "Gestor"
        VARIOS = "Más de uno", "Más de uno"

    class Client(models.TextChoices):
        APP = "App Android", "App Android"
        WEB = "Web", "Web"

    code = models.CharField(max_length=3, unique=True)
    join_code = models.CharField(max_length=6, unique=True, default=codigo_de_ingreso)
    profile = models.CharField(max_length=12, choices=Profile.choices)
    client = models.CharField(max_length=12, choices=Client.choices, default=Client.APP)
    observer = models.CharField(max_length=120, blank=True)
    # La cuenta de prueba del participante: se enlaza al iniciar sesión en el modo piloto. Si se borra la cuenta, los
    # tiempos se conservan con el código.
    participant = models.ForeignKey(
        settings.AUTH_USER_MODEL, null=True, blank=True, on_delete=models.SET_NULL, related_name="pilot_sessions"
    )
    created_by = models.ForeignKey(
        settings.AUTH_USER_MODEL, null=True, blank=True, on_delete=models.SET_NULL, related_name="+"
    )
    started_at = models.DateTimeField(null=True, blank=True)
    finished_at = models.DateTimeField(null=True, blank=True)

    class Meta:
        ordering = ["code"]

    def __str__(self):
        return self.code


class PilotTask(TimeStampedUUIDModel):
    session = models.ForeignKey(PilotSession, on_delete=models.CASCADE, related_name="tasks")
    task = models.CharField(max_length=2)
    started_at = models.DateTimeField(null=True, blank=True)
    finished_at = models.DateTimeField(null=True, blank=True)
    # «No pude», más de dos ayudas o el tiempo máximo: la tarea queda N y se pasa a la siguiente
    gave_up_at = models.DateTimeField(null=True, blank=True)
    helps = models.PositiveSmallIntegerField(default=0)
    errors = models.PositiveSmallIntegerField(default=0)
    # T4: la búsqueda de músicos no deja registro en la base; la app la marca al mostrar resultados
    searched_at = models.DateTimeField(null=True, blank=True)
    detail = models.CharField(max_length=300, blank=True)

    class Meta:
        ordering = ["task"]
        constraints = [models.UniqueConstraint(fields=["session", "task"], name="pilot_task_unica_por_sesion")]

    def __str__(self):
        return f"{self.session.code} {self.task}"
