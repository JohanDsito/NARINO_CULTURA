"""Prueba piloto guiada (Apéndice C): la plataforma guía al participante tarea por tarea y lo que pasa en su sesión queda
aquí, sin cronómetro a mano. Las cifras van con el código del participante (P01…). El nombre, el documento y la firma
del consentimiento (#515) están solo en `PilotResponse`, los ve solo un administrador y se borran al terminar el
estudio."""

import secrets

from django.conf import settings
from django.db import models

from utils.models import TimeStampedUUIDModel

# Sin 0/O, 1/I/L: el observador lo dicta y el participante lo escribe en el celular
ALFABETO_INGRESO = "ABCDEFGHJKMNPQRSTUVWXYZ23456789"


def codigo_de_ingreso() -> str:
    return "".join(secrets.choice(ALFABETO_INGRESO) for _ in range(6))


def token_de_enlace() -> str:
    """El token del QR y del enlace `/piloto/<token>` (#515): largo, para que no se pueda adivinar."""
    return secrets.token_urlsafe(32)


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
    # QR y enlace de un solo uso (#515): vencen con la sesión (12 horas) o al usarse; el código queda de respaldo
    link_token = models.CharField(max_length=64, unique=True, default=token_de_enlace)
    link_used_at = models.DateTimeField(null=True, blank=True)
    profile = models.CharField(max_length=12, choices=Profile.choices)
    client = models.CharField(max_length=12, choices=Client.choices, default=Client.APP)
    # Los datos que el participante ve en la franja (V-0036), para que nadie se los tenga que dictar: el género y la
    # ciudad que busca en la T4, la obra sugerida de la T5 (opcional) y la subasta de la T6
    genre = models.CharField(max_length=100, blank=True)
    city = models.CharField(max_length=100, blank=True)
    artwork = models.ForeignKey(
        "artworks.Artwork", null=True, blank=True, on_delete=models.SET_NULL, related_name="+"
    )
    auction = models.ForeignKey(
        "auctions.Auction", null=True, blank=True, on_delete=models.SET_NULL, related_name="+"
    )
    # Antes se escribía a mano; desde #515 el observador es quien crea la sesión (`created_by`). Queda para las
    # sesiones anteriores.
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
    # La nota del observador en esta tarea (#515: antes quedaba solo en el navegador de la consola)
    note = models.TextField(max_length=1000, blank=True)

    class Meta:
        ordering = ["task"]
        constraints = [models.UniqueConstraint(fields=["session", "task"], name="pilot_task_unica_por_sesion")]

    def __str__(self):
        return f"{self.session.code} {self.task}"


class PilotIncident(TimeStampedUUIDModel):
    """Un incidente que anota el observador, como en el formato: tarea, módulo, qué pasó y severidad (1 a 3)."""

    session = models.ForeignKey(PilotSession, on_delete=models.CASCADE, related_name="incidents")
    task = models.CharField(max_length=2, blank=True)
    module = models.CharField(max_length=80, blank=True)
    what = models.TextField(max_length=500)
    severity = models.PositiveSmallIntegerField(default=1)

    class Meta:
        ordering = ["created_at"]


class PilotResponse(TimeStampedUUIDModel):
    """Lo que responde el participante en la plataforma (#515), en el orden del formato: el consentimiento antes de la
    T1 y, al terminar las tareas, «Sobre usted», su forma de trabajar hoy, el SUS y la utilidad.

    Datos personales (Ley 1581 de 2012): el nombre, el documento y la firma. Solo los lee un administrador, nunca van
    en una respuesta pública ni en los logs, y `PilotPersonalData.erase` los borra al terminar el estudio; las cifras
    con el código se quedan."""

    class Choice(models.TextChoices):
        SI = "Sí", "Sí"
        TAL_VEZ = "Tal vez", "Tal vez"
        NO = "No", "No"

    session = models.OneToOneField(PilotSession, on_delete=models.CASCADE, related_name="response")
    # Consentimiento
    consented_at = models.DateTimeField(null=True, blank=True)
    full_name = models.CharField(max_length=150, blank=True)
    document = models.CharField(max_length=30, blank=True)
    name_in_document = models.BooleanField(null=True, blank=True)
    photos = models.CharField(max_length=40, blank=True)
    # PNG de la firma dibujada en la pantalla. En la base, no en el almacenamiento de archivos: ahí sería pública
    signature = models.BinaryField(null=True, blank=True, editable=False)
    personal_data_erased_at = models.DateTimeField(null=True, blank=True)
    # Sobre usted y su forma de trabajar hoy (minutos, vacío si no lo hace)
    municipality = models.CharField(max_length=80, blank=True)
    app_usage = models.CharField(max_length=10, blank=True)
    minutes_artwork = models.DecimalField(max_digits=6, decimal_places=1, null=True, blank=True)
    minutes_event = models.DecimalField(max_digits=6, decimal_places=1, null=True, blank=True)
    minutes_musician = models.DecimalField(max_digits=6, decimal_places=1, null=True, blank=True)
    minutes_sale = models.DecimalField(max_digits=6, decimal_places=1, null=True, blank=True)
    # Los 10 ítems del SUS, de 1 a 5
    sus = models.JSONField(default=list, blank=True)
    useful = models.CharField(max_length=10, choices=Choice.choices, blank=True)
    useful_why = models.TextField(max_length=2000, blank=True)
    would_use = models.CharField(max_length=10, choices=Choice.choices, blank=True)
    would_use_why = models.TextField(max_length=2000, blank=True)
    most_useful = models.TextField(max_length=2000, blank=True)
    hardest = models.TextField(max_length=2000, blank=True)
    comments = models.TextField(max_length=2000, blank=True)
    answered_at = models.DateTimeField(null=True, blank=True)

    def __str__(self):
        return f"Respuestas de {self.session.code}"
