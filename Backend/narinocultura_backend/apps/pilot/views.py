import re

from django.db import IntegrityError, transaction
from django.shortcuts import get_object_or_404
from rest_framework import status
from rest_framework.exceptions import NotFound, ValidationError
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.pilot.models import PilotSession
from services.pilot_guide_service import PilotGuide, PilotStateError
from utils.permissions import IsAdmin
from utils.throttling import PilotThrottle

CODIGO_NO_VALIDO = "El código de la prueba no es válido o ya venció. Pídele uno nuevo a quien te acompaña."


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
    """Empezar la tarea que sigue, pedir ayuda, «No pude», un error de la plataforma o la búsqueda de músicos (T4)."""

    permission_classes = [AllowAny]
    throttle_classes = [PilotThrottle]
    ACCIONES = {
        "start": PilotGuide.start,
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


class AdminPilotSessionsAPIView(APIView):
    """Consola del piloto: las sesiones guiadas y crear una nueva (devuelve el código de ingreso)."""

    permission_classes = [IsAdmin]

    def get(self, request):
        sesiones = PilotSession.objects.select_related("participant").prefetch_related("tasks")
        return Response([PilotGuide.state(s, admin=True) for s in sesiones])

    def post(self, request):
        datos = request.data
        code = str(datos.get("code", "")).strip().upper()
        errores = {}
        if not re.fullmatch(r"P\d{2}", code):
            errores["code"] = "Usa el código del participante: P01, P02…"
        if datos.get("profile") not in PilotSession.Profile.values:
            errores["profile"] = "Elige el perfil del participante."
        if datos.get("client", PilotSession.Client.APP) not in PilotSession.Client.values:
            errores["client"] = "Elige App Android o Web."
        if errores:
            raise ValidationError(errores)
        try:
            session = PilotGuide.create(
                code=code,
                profile=datos["profile"],
                client=datos.get("client", PilotSession.Client.APP),
                observer=str(datos.get("observer", "")).strip()[:120],
                created_by=request.user,
            )
        except IntegrityError as exc:
            raise ValidationError({"code": f"Ya hay una sesión con el código {code}: bórrala para repetirla."}) from exc
        return Response(PilotGuide.state(session, admin=True), status=status.HTTP_201_CREATED)


class AdminPilotSessionDetailAPIView(APIView):
    permission_classes = [IsAdmin]

    def get(self, request, pk):
        with transaction.atomic():
            session = get_object_or_404(PilotSession.objects.select_for_update(), pk=pk)
            PilotGuide.refresh(session)
        return Response(PilotGuide.state(session, admin=True))

    def delete(self, request, pk):
        get_object_or_404(PilotSession, pk=pk).delete()
        return Response(status=status.HTTP_204_NO_CONTENT)
