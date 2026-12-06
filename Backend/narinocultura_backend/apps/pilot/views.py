from django.core.exceptions import ValidationError as DjangoValidationError
from django.db import IntegrityError, transaction
from django.http import HttpResponse
from django.shortcuts import get_object_or_404
from rest_framework import status
from rest_framework.exceptions import NotFound, ValidationError
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.artworks.models import Artwork
from apps.auctions.models import Auction
from apps.pilot.models import PilotIncident, PilotSession, PilotTask
from services import pilot_task_data
from services.pilot_guide_service import DEF, PilotGuide, PilotStateError
from services.pilot_report_service import PilotReports, link_url, qr_data_uri
from services.pilot_response_service import PilotAnswerError, PilotAnswers, PilotPersonalData
from utils.permissions import IsAdmin
from utils.throttling import PilotThrottle

CODIGO_NO_VALIDO = "El código de la prueba no es válido o ya venció. Pídele uno nuevo a quien te acompaña."
ENLACE_NO_VALIDO = (
    "Este enlace de la prueba ya se usó o venció. Pídele a quien te acompaña el código de respaldo o un enlace nuevo."
)


def _sesion_del_participante(join_code):
    """La sesión bloqueada para esta petición: las acciones (ayudas, errores) no se pisan entre sí."""
    session = PilotGuide.for_participant(join_code)
    if session is None:
        raise NotFound(CODIGO_NO_VALIDO)
    return PilotSession.objects.select_for_update().get(pk=session.pk)


class PilotParticipantAPIView(APIView):
    """El participante, con el código de ingreso que le da el observador: ver la prueba (y comprobar la tarea en curso)."""

    permission_classes = [AllowAny]
    throttle_classes = [PilotThrottle]

    def get(self, request, join_code):
        with transaction.atomic():
            session = _sesion_del_participante(join_code)
            PilotGuide.refresh(session)
        return Response(PilotGuide.state(session))


class PilotActionAPIView(APIView):
    """Empezar la tarea que sigue, «Tarea finalizada, siguiente», pedir ayuda, «No pude», un error de la plataforma o la búsqueda de músicos (T4)."""

    permission_classes = [AllowAny]
    throttle_classes = [PilotThrottle]
    ACCIONES = {
        "start": PilotGuide.start,
        "finish": PilotGuide.finish,
        "help": PilotGuide.help,
        "give-up": PilotGuide.give_up,
        "error": PilotGuide.error,
        "search": PilotGuide.search,
    }

    def post(self, request, join_code, action):
        if action not in self.ACCIONES:
            raise NotFound("Acción desconocida.")
        with transaction.atomic():
            session = _sesion_del_participante(join_code)
            PilotGuide.refresh(session)
            try:
                self.ACCIONES[action](session)
            except PilotStateError as exc:
                return Response({"detail": str(exc)}, status=status.HTTP_409_CONFLICT)
            PilotGuide.refresh(session)
        return Response(PilotGuide.state(session))


class PilotRedeemAPIView(APIView):
    """El QR o el enlace `/piloto/<token>` (#515): una sola vez. Devuelve la prueba con su código de ingreso, con el que
    el cliente sigue."""

    permission_classes = [AllowAny]
    throttle_classes = [PilotThrottle]

    def post(self, request, token):
        session = PilotGuide.redeem_link(token)
        if session is None:
            raise NotFound(ENLACE_NO_VALIDO)
        with transaction.atomic():
            session = PilotSession.objects.select_for_update().get(pk=session.pk)
            PilotGuide.refresh(session)
        return Response(PilotGuide.state(session) | {"join_code": session.join_code})


class PilotQuestionnaireAPIView(APIView):
    """Los textos del consentimiento y del cuestionario (#515), los mismos para la web y la app."""

    permission_classes = [AllowAny]

    def get(self, request):
        return Response(PilotAnswers.questionnaire())


class PilotAnswerAPIView(APIView):
    """El consentimiento (antes de la T1) o el cuestionario (al terminar las tareas). Lo que se manda no vuelve en la
    respuesta: el nombre, el documento y la firma no salen de aquí."""

    permission_classes = [AllowAny]
    throttle_classes = [PilotThrottle]
    PASOS = {"consent": PilotAnswers.consent, "answers": PilotAnswers.answer}

    def post(self, request, join_code, step):
        datos = request.data if isinstance(request.data, dict) else {}
        with transaction.atomic():
            session = _sesion_del_participante(join_code)
            PilotGuide.refresh(session)
            try:
                self.PASOS[step](session, datos)
            except PilotAnswerError as exc:
                raise ValidationError(exc.errors) from exc
            except PilotStateError as exc:
                return Response({"detail": str(exc)}, status=status.HTTP_409_CONFLICT)
        return Response(PilotGuide.state(session))


class PilotLinkAPIView(APIView):
    """Al iniciar sesión en el modo piloto: la prueba queda a nombre de esa cuenta, para comprobar sus tareas."""

    permission_classes = [IsAuthenticated]
    throttle_classes = [PilotThrottle]

    def post(self, request, join_code):
        with transaction.atomic():
            session = _sesion_del_participante(join_code)
            try:
                PilotGuide.link(session, request.user)
            except PilotStateError as exc:
                return Response({"detail": str(exc)}, status=status.HTTP_409_CONFLICT)
            PilotGuide.refresh(session)
        return Response(PilotGuide.state(session))


def _con_enlace(session) -> dict:
    """La sesión para la consola, con el enlace y el QR de ingreso (solo en el detalle: la lista no los necesita)."""
    return PilotGuide.state(session, admin=True) | {"link_url": link_url(session), "qr_data_uri": qr_data_uri(session)}


class AdminPilotSessionsAPIView(APIView):
    """Consola del piloto: las sesiones guiadas y crear una nueva (devuelve el código de ingreso)."""

    permission_classes = [IsAdmin]

    def get(self, request):
        sesiones = PilotSession.objects.select_related("participant", "artwork", "auction__artwork").prefetch_related(
            "tasks"
        )
        return Response([PilotGuide.state(s, admin=True) for s in sesiones])

    def post(self, request):
        """El perfil, el cliente y los datos de las tareas (V-0036). El código es el siguiente libre y el observador,
        quien crea la sesión. Lo que no venga toma el valor por defecto de la consola."""
        datos = request.data
        errores = {}
        if datos.get("profile") not in PilotSession.Profile.values:
            errores["profile"] = "Elige el perfil del participante."
        if datos.get("client", PilotSession.Client.APP) not in PilotSession.Client.values:
            errores["client"] = "Elige App Android o Web."
        por_defecto = pilot_task_data.opciones()["defaults"]
        textos = {}
        for campo in ("genre", "city"):
            texto = str(datos.get(campo, por_defecto[campo]) or "").strip()
            if len(texto) > 100:
                errores[campo] = "Escribe máximo 100 caracteres."
            textos[campo] = texto
        # La obra (T5) y la subasta (T6) solo las llevan los perfiles que compran y pujan
        compra = datos.get("profile") in DEF["T5"].perfiles
        artwork = auction = None
        if compra:
            artwork = _elegida(
                Artwork, datos.get("artwork", por_defecto["artwork"]), "artwork", pilot_task_data.OBRA_NO_DE_PRUEBA, errores
            )
            auction = _elegida(
                Auction, datos.get("auction", por_defecto["auction"]), "auction", pilot_task_data.SUBASTA_NO_ACTIVA, errores
            )
        errores = pilot_task_data.validar(artwork=artwork, auction=auction, compra=compra) | errores
        if errores:
            raise ValidationError(errores)
        try:
            with transaction.atomic():
                if artwork is not None:
                    pilot_task_data.poner_a_la_venta(artwork)
                session = PilotGuide.create(
                    profile=datos["profile"],
                    client=datos.get("client", PilotSession.Client.APP),
                    created_by=request.user,
                    artwork=artwork,
                    auction=auction,
                    **textos,
                )
        except ValueError as exc:
            raise ValidationError({"artwork": str(exc)}) from exc
        except PilotStateError as exc:
            raise ValidationError({"code": str(exc)}) from exc
        except IntegrityError as exc:
            # Otra consola tomó el mismo código al mismo tiempo: se puede volver a intentar
            raise ValidationError({"code": "Se creó otra sesión al mismo tiempo. Vuelve a intentarlo."}) from exc
        return Response(_con_enlace(session), status=status.HTTP_201_CREATED)


class AdminPilotOptionsAPIView(APIView):
    """Lo que la consola ofrece al crear una sesión (V-0036): géneros, ciudades, subastas activas y obras disponibles,
    con los valores por defecto."""

    permission_classes = [IsAdmin]

    def get(self, request):
        return Response(pilot_task_data.opciones())


class AdminPilotTestAuctionAPIView(APIView):
    """POST {"except_artwork"?}: abre una subasta de prueba para la T6 con una obra de prueba libre, distinta de la
    elegida para la T5. Sin ella, la consola no tenía qué elegir: solo lista subastas de obras de prueba, para que las
    pujas del piloto no caigan en obras reales."""

    permission_classes = [IsAdmin]

    def post(self, request):
        excepto = request.data.get("except_artwork") or None
        try:
            subasta = pilot_task_data.crear_subasta_de_prueba(excepto)
        except DjangoValidationError as exc:
            raise ValidationError({"except_artwork": "La obra no es válida."}) from exc
        if subasta is None:
            raise ValidationError({"detail": pilot_task_data.SIN_OBRA_PARA_SUBASTA})
        return Response({"id": str(subasta.id), "title": subasta.artwork.title}, status=status.HTTP_201_CREATED)


def _elegida(modelo, valor, campo, error, errores):
    """La obra o la subasta de ese id. Vacío es ninguna; si el id no existe o no es válido, anota `error` en el campo."""
    if not valor:
        return None
    try:
        return modelo.objects.get(pk=valor)
    except (modelo.DoesNotExist, DjangoValidationError):
        errores[campo] = error
        return None


class AdminPilotSessionDetailAPIView(APIView):
    permission_classes = [IsAdmin]

    def get(self, request, pk):
        with transaction.atomic():
            session = get_object_or_404(PilotSession.objects.select_for_update(), pk=pk)
            PilotGuide.refresh(session)
        return Response(_con_enlace(session))

    def delete(self, request, pk):
        get_object_or_404(PilotSession, pk=pk).delete()
        return Response(status=status.HTTP_204_NO_CONTENT)


class AdminPilotNoteAPIView(APIView):
    """La nota del observador en una tarea de la sesión (#515: antes quedaba solo en el navegador de la consola)."""

    permission_classes = [IsAdmin]

    def put(self, request, pk, task):
        tarea = get_object_or_404(PilotTask, session_id=pk, task=task)
        nota = str(request.data.get("note") or "").strip()
        if len(nota) > 1000:
            raise ValidationError({"note": "Usa máximo 1000 caracteres."})
        tarea.note = nota
        tarea.save(update_fields=["note", "updated_at"])
        return Response({"task": tarea.task, "note": tarea.note})


class AdminPilotIncidentsAPIView(APIView):
    """Los incidentes de la sesión: tarea, módulo, qué pasó y severidad (1 a 3), como en el formato."""

    permission_classes = [IsAdmin]

    def post(self, request, pk):
        session = get_object_or_404(PilotSession, pk=pk)
        datos = request.data
        errores = {}
        tarea = str(datos.get("task") or "").strip().upper()
        if tarea and tarea not in DEF:
            errores["task"] = "Elige una tarea de la sesión o déjala vacía."
        que_paso = str(datos.get("what") or "").strip()
        if not que_paso or len(que_paso) > 500:
            errores["what"] = "Escribe qué pasó (máximo 500 caracteres)."
        modulo = str(datos.get("module") or "").strip()
        if len(modulo) > 80:
            errores["module"] = "Usa máximo 80 caracteres."
        severidad = datos.get("severity")
        # En Python `True == 1`: un `true` del JSON no es la severidad 1
        if isinstance(severidad, bool) or severidad not in (1, 2, 3):
            errores["severity"] = "La severidad va de 1 a 3."
        if errores:
            raise ValidationError(errores)
        incidente = PilotIncident.objects.create(
            session=session, task=tarea, module=modulo, what=que_paso, severity=severidad
        )
        return Response({"id": str(incidente.id)}, status=status.HTTP_201_CREATED)


class AdminPilotIncidentAPIView(APIView):
    permission_classes = [IsAdmin]

    def delete(self, request, pk, incident_id):
        get_object_or_404(PilotIncident, session_id=pk, pk=incident_id).delete()
        return Response(status=status.HTTP_204_NO_CONTENT)


class AdminPilotPersonalDataAPIView(APIView):
    """«Borrar datos personales del piloto»: el nombre, el documento y la firma de todas las respuestas."""

    permission_classes = [IsAdmin]

    def delete(self, request):
        return Response({"erased": PilotPersonalData.erase()})


class AdminPilotPdfAPIView(APIView):
    """El formato del participante en PDF, con la firma de la pantalla y todo lo de la sesión."""

    permission_classes = [IsAdmin]

    def get(self, request, pk):
        session = get_object_or_404(PilotSession, pk=pk)
        respuesta = HttpResponse(PilotReports.participant_pdf(session), content_type="application/pdf")
        respuesta["Content-Disposition"] = f'attachment; filename="piloto-{session.code}.pdf"'
        respuesta["Cache-Control"] = "no-store"
        return respuesta


class AdminPilotResultsAPIView(APIView):
    """«Descargar resultados (.xlsx)»: la plantilla de resultados llena con todas las sesiones, solo con el código."""

    permission_classes = [IsAdmin]

    def get(self, request):
        sesiones = PilotSession.objects.prefetch_related("tasks", "incidents")
        respuesta = HttpResponse(
            PilotReports.results_xlsx(sesiones),
            content_type="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
        )
        respuesta["Content-Disposition"] = 'attachment; filename="resultados-piloto.xlsx"'
        respuesta["Cache-Control"] = "no-store"
        return respuesta
