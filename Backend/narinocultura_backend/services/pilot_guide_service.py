"""Prueba piloto guiada en la app (Apéndice C, sección 7): el participante ve cada tarea con su instrucción, la empieza
él mismo y la plataforma detecta que la terminó con los criterios de la Tabla 38 (`PilotService`). El tiempo va del
«Empezar» a la hora del registro que cumple el criterio; las ayudas las pide el participante con un botón y los errores
los reporta la app (cada dato que la plataforma rechaza).

Reglas del protocolo (7.1): con más de dos ayudas, al llegar al tiempo máximo o con «No pude», la tarea queda N y se
pasa a la siguiente. Terminada a tiempo es S sin ayudas y A con ayudas. En las N se anota el tiempo máximo."""

from __future__ import annotations

from dataclasses import dataclass
from datetime import timedelta

from django.db import transaction
from django.utils import timezone
from django.utils.dateparse import parse_datetime

from services import pilot_task_data
from services.pilot_service import PilotService

MAX_AYUDAS = 2
# El código de ingreso deja de servir después de esto: una sesión del piloto dura unos 40 minutos
HORAS_VIGENCIA = 12


@dataclass(frozen=True)
class DefTarea:
    id: str
    nombre: str
    instruccion: str
    maximo: int
    perfiles: tuple[str, ...]


_TODOS = ("Creador", "Comprador", "Gestor", "Más de uno")

# Instrucciones de la tabla 7.2 del protocolo: nombran el objetivo, no los pasos ni los botones. Lo que antes dictaba
# el observador («el género que le indiquen») va en los datos de cada tarea, debajo (V-0036)
TAREAS = (
    DefTarea(
        "T1",
        "Registrarse y verificar la cuenta",
        "Cree una cuenta nueva en la aplicación y entre con ella.",
        240,
        _TODOS,
    ),
    DefTarea(
        "T2",
        "Crear el perfil artístico",
        "Complete su perfil de artista para que otras personas lo conozcan: su nombre artístico, una descripción breve "
        "y de qué trabaja.",
        180,
        ("Creador", "Más de uno"),
    ),
    DefTarea(
        "T3",
        "Publicar una obra con imágenes y mejorar su descripción con IA",
        "Publique una de sus obras con una foto.",
        240,
        ("Creador", "Más de uno"),
    ),
    DefTarea(
        "T4",
        "Seguir a un artista y buscar un músico en lenguaje natural",
        "Siga a un artista que le llame la atención. Luego, busque un músico del género y la ciudad que aparecen en los "
        "datos de abajo, escribiéndolo como se lo diría a un amigo.",
        180,
        _TODOS,
    ),
    DefTarea(
        "T5",
        "Comprar una obra: carrito y pago de prueba",
        "Compre la obra de los datos de abajo: agréguela al carrito y pague con la tarjeta de prueba.",
        180,
        ("Comprador", "Más de uno"),
    ),
    DefTarea(
        "T6",
        "Pujar en una subasta activa",
        "Entre a la subasta de los datos de abajo y haga una oferta.",
        120,
        ("Comprador", "Más de uno"),
    ),
    DefTarea(
        "T7",
        "Crear un evento a partir de un afiche",
        "Cree un evento a partir del afiche de los datos de abajo: súbalo, revise lo que la aplicación llena sola y "
        "envíelo a revisión.",
        180,
        ("Creador", "Gestor", "Más de uno"),
    ),
)
DEF = {d.id: d for d in TAREAS}


class PilotStateError(Exception):
    """La acción no cabe en el estado de la sesión (p. ej. pedir ayuda sin una tarea en curso)."""


def _iso(moment):
    return moment.isoformat() if moment else None


class PilotGuide:
    @staticmethod
    def next_code() -> str:
        """El siguiente código libre: P01, P02… (#515: ya no se escribe a mano)."""
        from apps.pilot.models import PilotSession

        usados = set(PilotSession.objects.values_list("code", flat=True))
        for n in range(1, 100):
            if f"P{n:02d}" not in usados:
                return f"P{n:02d}"
        raise PilotStateError("Ya se usaron los 99 códigos de participante: borra una sesión para crear otra.")

    @staticmethod
    @transaction.atomic
    def create(*, profile, client, created_by, code=None, genre="", city="", artwork=None, auction=None):
        """La sesión con sus tareas y los datos que verá el participante (V-0036). El observador es quien la crea; el
        código, el siguiente libre."""
        from apps.pilot.models import PilotSession, PilotTask

        session = PilotSession.objects.create(
            code=code or PilotGuide.next_code(),
            profile=profile,
            client=client,
            created_by=created_by,
            genre=genre,
            city=city,
            artwork=artwork,
            auction=auction,
        )
        PilotTask.objects.bulk_create([PilotTask(session=session, task=d.id) for d in TAREAS if profile in d.perfiles])
        return session

    @staticmethod
    def for_participant(join_code: str):
        """La sesión de ese código de ingreso, si todavía sirve; si no, `None`."""
        from apps.pilot.models import PilotSession

        vigentes = PilotSession.objects.filter(created_at__gte=timezone.now() - timedelta(hours=HORAS_VIGENCIA))
        return vigentes.filter(join_code=(join_code or "").strip().upper()).first()

    @staticmethod
    def redeem_link(token: str):
        """El QR o el enlace `/piloto/<token>` (#515): sirve una sola vez y dentro de las mismas 12 horas. Devuelve la
        sesión, con la que el cliente sigue por su código de ingreso; si ya se usó o venció, `None`."""
        from apps.pilot.models import PilotSession

        limite = timezone.now() - timedelta(hours=HORAS_VIGENCIA)
        with transaction.atomic():
            session = (
                PilotSession.objects.select_for_update()
                .filter(link_token=token or "", link_used_at__isnull=True, created_at__gte=limite)
                .first()
            )
            if session is not None:
                session.link_used_at = timezone.now()
                session.save(update_fields=["link_used_at", "updated_at"])
        return session

    # Estado

    @staticmethod
    def current(session):
        """La tarea que sigue: la primera que no terminó ni quedó N."""
        return session.tasks.filter(finished_at__isnull=True, gave_up_at__isnull=True).first()

    @staticmethod
    def _running(session):
        tarea = PilotGuide.current(session)
        return tarea if tarea and tarea.started_at else None

    @staticmethod
    def refresh(session) -> None:
        """Comprueba la tarea en curso: si ya cumple el criterio la da por terminada; si pasó del tiempo máximo, la deja
        N. Al no quedar tareas, la sesión termina."""
        with transaction.atomic():
            tarea = PilotGuide._running(session)
            if tarea is not None:
                PilotGuide._detect(session, tarea)
                if tarea.finished_at is None:
                    limite = tarea.started_at + timedelta(seconds=DEF[tarea.task].maximo)
                    if timezone.now() > limite:
                        tarea.gave_up_at = limite
                        tarea.save(update_fields=["gave_up_at", "updated_at"])
            PilotGuide._close_if_done(session)

    @staticmethod
    def _detect(session, tarea) -> str:
        """Da la tarea por terminada si la cuenta enlazada cumple el criterio. Devuelve "" si la terminó o, si no, por
        qué todavía no (lo ve el participante al tocar «Tarea finalizada, siguiente»)."""
        user = session.participant
        if user is None:
            return "Todavía no hay una cuenta en la prueba: inicia sesión con la tuya."
        evidencia = PilotService.task_evidence(tarea.task, user, since=tarea.started_at)
        momento = parse_datetime(evidencia["at"]) if evidencia["at"] else None
        if not evidencia["ok"]:
            return evidencia["detail"]
        if tarea.task == "T4":
            # Seguir a un artista y, además, la búsqueda de músicos que marcó la app
            if tarea.searched_at is None:
                return "Falta buscar músicos en lenguaje natural y ver resultados."
            momento = max(momento, tarea.searched_at) if momento else None
        if momento is None or momento < tarea.started_at:
            return "Lo que se encontró es de antes de empezar la tarea: hazlo de nuevo."
        tarea.finished_at = momento
        tarea.detail = evidencia["detail"][:300]
        tarea.save(update_fields=["finished_at", "detail", "updated_at"])
        return ""

    @staticmethod
    def _close_if_done(session) -> None:
        if session.finished_at is None and session.started_at and PilotGuide.current(session) is None:
            ultima = max(t.finished_at or t.gave_up_at for t in session.tasks.all())
            session.finished_at = ultima
            session.save(update_fields=["finished_at", "updated_at"])

    # Acciones del participante

    @staticmethod
    def consented(session) -> bool:
        from apps.pilot.models import PilotResponse

        return PilotResponse.objects.filter(session=session, consented_at__isnull=False).exists()

    @staticmethod
    def start(session) -> None:
        tarea = PilotGuide.current(session)
        if tarea is None:
            raise PilotStateError("La prueba ya terminó.")
        if not PilotGuide.consented(session):
            raise PilotStateError("Primero lea y firme el consentimiento informado.")
        if tarea.started_at is None:
            tarea.started_at = timezone.now()
            tarea.save(update_fields=["started_at", "updated_at"])
        if session.started_at is None:
            session.started_at = tarea.started_at
            session.save(update_fields=["started_at", "updated_at"])

    @staticmethod
    def _require_running(session):
        tarea = PilotGuide._running(session)
        if tarea is None:
            raise PilotStateError("No hay una tarea en curso.")
        return tarea

    @staticmethod
    def help(session) -> None:
        """Una ayuda en la tarea en curso; con más de dos, la tarea queda N."""
        tarea = PilotGuide._require_running(session)
        tarea.helps += 1
        if tarea.helps > MAX_AYUDAS:
            tarea.gave_up_at = timezone.now()
        tarea.save(update_fields=["helps", "gave_up_at", "updated_at"])

    @staticmethod
    def finish(session) -> None:
        """«Tarea finalizada, siguiente» (6-dic): por si la comprobación automática no se vio, se revisa en ese momento
        lo que hizo la cuenta. Si cumple el criterio, la tarea termina y sigue la próxima; si no, se guarda por qué para
        el observador y se le dice al participante qué falta (puede seguir intentando o pasar con «No pude»)."""
        tarea = PilotGuide._running(session)
        if tarea is None:
            # La comprobación de antes ya la dio por terminada (o se acabó el tiempo): la prueba sigue
            return
        falta = PilotGuide._detect(session, tarea)
        if falta:
            tarea.detail = f"Tocó «Tarea finalizada», pero no se encontró: {falta}"[:300]
            tarea.save(update_fields=["detail", "updated_at"])
            raise PilotStateError(f"Todavía no vemos la tarea terminada. {falta}")
        PilotGuide._close_if_done(session)

    @staticmethod
    def give_up(session) -> None:
        tarea = PilotGuide._require_running(session)
        tarea.gave_up_at = timezone.now()
        tarea.save(update_fields=["gave_up_at", "updated_at"])

    @staticmethod
    def error(session) -> None:
        """Un dato rechazado o un mensaje de error de la plataforma. Fuera de una tarea no cuenta."""
        tarea = PilotGuide._running(session)
        if tarea is not None:
            tarea.errors += 1
            tarea.save(update_fields=["errors", "updated_at"])

    @staticmethod
    def search(session) -> None:
        """La búsqueda de músicos de la T4 mostró resultados. En otra tarea no cuenta."""
        tarea = PilotGuide._running(session)
        if tarea is not None and tarea.task == "T4" and tarea.searched_at is None:
            tarea.searched_at = timezone.now()
            tarea.save(update_fields=["searched_at", "updated_at"])

    @staticmethod
    def link(session, user) -> None:
        """La prueba queda a nombre de la cuenta que entra. Hasta que la plataforma detecte una tarea, pasa a la cuenta
        que entre después (6-dic: en un computador compartido la prueba quedaba con la cuenta abierta de la persona
        anterior y la T1 de la nueva nunca se detectaba); desde ahí, ya no cambia."""
        if session.participant_id == user.id:
            return
        if session.participant_id is not None and session.tasks.filter(finished_at__isnull=False).exists():
            raise PilotStateError("Esta prueba ya está enlazada a otra cuenta.")
        session.participant = user
        session.save(update_fields=["participant", "updated_at"])

    # Lo que se muestra

    @staticmethod
    def result(tarea) -> str:
        d = DEF[tarea.task]
        if tarea.gave_up_at or tarea.helps > MAX_AYUDAS:
            return "N"
        if tarea.finished_at is None:
            return ""
        if (tarea.finished_at - tarea.started_at).total_seconds() > d.maximo:
            return "N"
        return "A" if tarea.helps else "S"

    @staticmethod
    def seconds(tarea):
        """Como en el formato: en una tarea N se anota el tiempo máximo."""
        if PilotGuide.result(tarea) == "N":
            return DEF[tarea.task].maximo
        if tarea.finished_at is None:
            return None
        return round((tarea.finished_at - tarea.started_at).total_seconds())

    @staticmethod
    def _status(tarea) -> str:
        if tarea.gave_up_at:
            return "no_pudo"
        if tarea.finished_at:
            return "terminada"
        return "en_curso" if tarea.started_at else "pendiente"

    @staticmethod
    def observer_name(session) -> str:
        """Quien creó la sesión, con su nombre completo; las sesiones anteriores a #515 traen el que se escribió."""
        creador = session.created_by
        if creador is not None:
            return f"{creador.first_name} {creador.last_name}".strip() or creador.email
        return session.observer

    @staticmethod
    def state(session, *, admin: bool = False) -> dict:
        from services.pilot_response_service import PilotAnswers

        actual = PilotGuide.current(session)
        respuesta = PilotAnswers.of(session)
        estado = {
            "code": session.code,
            "profile": session.profile,
            "client": session.client,
            "linked": session.participant_id is not None,
            "started_at": _iso(session.started_at),
            "finished_at": _iso(session.finished_at),
            "current": actual.task if actual else None,
            # El cuestionario (#515): el consentimiento antes de la T1 y lo demás al terminar las tareas
            "consented": bool(respuesta and respuesta.consented_at),
            "answered": bool(respuesta and respuesta.answered_at),
            "max_helps": MAX_AYUDAS,
            # La hora del servidor: la app mide el tiempo con ella, no con el reloj del celular
            "now": _iso(timezone.now()),
            "tasks": [
                {
                    "id": t.task,
                    "name": DEF[t.task].nombre,
                    "instruction": DEF[t.task].instruccion,
                    "max_seconds": DEF[t.task].maximo,
                    "status": PilotGuide._status(t),
                    "started_at": _iso(t.started_at),
                    "finished_at": _iso(t.finished_at),
                    "gave_up_at": _iso(t.gave_up_at),
                    "seconds": PilotGuide.seconds(t),
                    "result": PilotGuide.result(t),
                    "helps": t.helps,
                    "errors": t.errors,
                    "searched": t.searched_at is not None,
                    "detail": t.detail,
                    "data": pilot_task_data.para_tarea(session, t.task),
                }
                for t in session.tasks.all()
            ],
        }
        if admin:
            notas = {t.task: t.note for t in session.tasks.all()}
            for tarea in estado["tasks"]:
                tarea["note"] = notas[tarea["id"]]
            estado |= {
                "id": str(session.id),
                "join_code": session.join_code,
                "link_token": session.link_token,
                "link_used": session.link_used_at is not None,
                "observer": PilotGuide.observer_name(session),
                "participant_email": session.participant.email if session.participant_id else None,
                "created_at": _iso(session.created_at),
                "genre": session.genre,
                "city": session.city,
                "artwork": str(session.artwork_id) if session.artwork_id else None,
                "auction": str(session.auction_id) if session.auction_id else None,
                "warnings": pilot_task_data.avisos(session),
                "incidents": [
                    {"id": str(i.id), "task": i.task, "module": i.module, "what": i.what, "severity": i.severity}
                    for i in session.incidents.all()
                ],
                "response": PilotAnswers.admin_view(respuesta),
            }
        return estado
