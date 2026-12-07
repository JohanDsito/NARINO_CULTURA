from django.db import transaction
from django.db.models import Exists, OuterRef
from django.utils import timezone
from rest_framework import status, viewsets
from rest_framework.decorators import action
from rest_framework.permissions import AllowAny, IsAuthenticated
from rest_framework.response import Response
from rest_framework.throttling import UserRateThrottle

from apps.events.filters import EventFilter
from apps.events.models import Event, EventRegistration
from apps.events.permissions import IsEventManagerOrReadOnly
from apps.events.serializers import (
    EventFlyerExtractionResultSerializer,
    EventFlyerExtractSerializer,
    EventSerializer,
)
from services import auditoria, avisos_de_evento
from services.event_service import EventService
from services.notification_service import NotificationService
from utils.list_cache import PublicListCacheMixin
from utils.permissions import IsAdmin
from utils.throttling import AIBurstThrottle


class EventViewSet(PublicListCacheMixin, viewsets.ModelViewSet):
    # La agenda sin sesión se cachea (#152); se invalida al guardar un evento (EventsConfig.ready)
    list_cache_namespace = "events"
    serializer_class = EventSerializer
    permission_classes = [IsEventManagerOrReadOnly]
    filterset_class = EventFilter
    search_fields = ("title", "description", "location")
    ordering_fields = ("start_date", "created_at")

    def get_permissions(self):
        if self.action in {"list", "retrieve"}:
            return [AllowAny()]
        return super().get_permissions()

    def get_queryset(self):
        # El contacto público del organizador (#512) lee sus perfiles artístico y musical en la misma consulta
        qs = Event.objects.select_related("organizer", "organizer__artistprofile", "organizer__musician_profile")
        user = self.request.user
        if user.is_authenticated and user.role in {"GESTOR_CULTURAL", "ADMINISTRADOR"}:
            pass
        elif user.is_authenticated and user.role == "ARTISTA":
            qs = qs.filter(is_published=True) | qs.filter(organizer=user)
        else:
            qs = qs.filter(is_published=True)
        if user.is_authenticated:
            # is_registered en la misma consulta del listado, sin una consulta extra por evento
            qs = qs.annotate(
                user_registered=Exists(EventRegistration.objects.filter(event=OuterRef("pk"), user=user))
            )
        return qs

    def perform_create(self, serializer):
        serializer.instance = EventService.create_event(
            organizer=self.request.user,
            validated_data=dict(serializer.validated_data),
        )

    @transaction.atomic
    def perform_update(self, serializer):
        was_published = bool(serializer.instance.is_published)
        antes = avisos_de_evento.foto(serializer.instance)
        event = serializer.save()
        avisos_de_evento.avisar_cambio(event, antes)
        if event.is_published and not was_published:
            NotificationService.send(
                "EVENT_PUBLISHED",
                {"event_id": str(event.id), "title": event.title, "start_date": event.start_date.isoformat()},
                user=self.request.user,
            )

    @transaction.atomic
    def perform_destroy(self, instance):
        avisos_de_evento.avisar_cancelacion(instance)
        instance.delete()

    @action(
        detail=False, methods=["post"], url_path="extract-from-flyer",
        throttle_classes=[AIBurstThrottle, UserRateThrottle],
    )
    def extract_from_flyer(self, request):
        """Lee un afiche con IA: JSON con ``image_url``/``flyer_text`` o multipart con ``flyer``."""
        serializer = EventFlyerExtractSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)

        extracted = EventService.extract_from_flyer(
            organizer=request.user,
            image_url=serializer.validated_data.get("image_url", ""),
            flyer_text=serializer.validated_data.get("flyer_text", ""),
            flyer=serializer.validated_data.get("flyer"),
        )

        response_data = {
            "suggested_event": EventFlyerExtractionResultSerializer(extracted).data,
            "draft_created": False,
            "event": None,
        }

        if serializer.validated_data["create_draft"]:
            try:
                event = EventService.create_draft_from_extraction(
                    organizer=request.user,
                    extracted_data=extracted,
                    flyer=serializer.validated_data.get("flyer"),
                )
            except ValueError as e:
                return Response(
                    {
                        "detail": str(e),
                        "suggested_event": EventFlyerExtractionResultSerializer(extracted).data,
                        "draft_created": False,
                        "event": None,
                    },
                    status=status.HTTP_400_BAD_REQUEST,
                )
            response_data["draft_created"] = True
            response_data["event"] = EventSerializer(event, context={"request": request}).data

        return Response(response_data, status=status.HTTP_200_OK)

    @action(detail=True, methods=["post"], url_path="approve", permission_classes=[IsAdmin])
    def approve(self, request, pk=None):
        event = self.get_object()
        if event.is_published:
            return Response({"detail": "El evento ya está publicado."}, status=400)
        event.is_published = True
        event.save(update_fields=["is_published", "updated_at"])
        auditoria.registrar(request.user, auditoria.Accion.EVENTO_APROBADO, event)
        NotificationService.send(
            "EVENT_PUBLISHED",
            {"event_id": str(event.id), "title": event.title, "start_date": event.start_date.isoformat()},
            user=request.user,
        )
        return Response({"detail": "Evento aprobado y publicado."})

    @action(detail=True, methods=["post"], url_path="reject", permission_classes=[IsAdmin])
    def reject(self, request, pk=None):
        event = self.get_object()
        if event.is_published:
            return Response({"detail": "No se puede rechazar un evento ya publicado."}, status=400)
        auditoria.registrar(request.user, auditoria.Accion.EVENTO_RECHAZADO, event)
        event.delete()
        return Response({"detail": "Evento rechazado y eliminado."}, status=200)

    # Inscribirse no es gestionar el evento: basta con tener sesión, sin importar el rol.
    @action(detail=True, methods=["post", "delete"], url_path="register", permission_classes=[IsAuthenticated])
    @transaction.atomic
    def register(self, request, pk=None):
        event = self.get_object()
        if request.method == "DELETE":
            return self._unregister(request, event)
        if not event.is_published:
            return Response({"detail": "Solo puedes inscribirte en eventos publicados."}, status=400)
        if event.end_date < timezone.now():
            return Response({"detail": "El evento ya finalizó."}, status=400)
        reg, created = EventRegistration.objects.get_or_create(event=event, user=request.user)
        if not created:
            return Response({"detail": "Ya estás inscrito en este evento."}, status=400)
        NotificationService.send(
            "EVENT_REGISTRATION",
            {
                "event_id": str(event.id),
                "event_title": event.title,
                "event_date": event.start_date.isoformat(),
                "event_location": event.location or "",
                "user_email": request.user.email,
                "user_name": f"{request.user.first_name} {request.user.last_name}".strip() or request.user.email,
            },
            user=request.user,
        )
        return Response({"detail": "Inscripción realizada."}, status=status.HTTP_201_CREATED)

    def _unregister(self, request, event):
        """DELETE /events/{id}/register/: cancela la inscripción del usuario autenticado."""
        if event.end_date < timezone.now():
            return Response({"detail": "El evento ya finalizó."}, status=400)
        deleted, _ = EventRegistration.objects.filter(event=event, user=request.user).delete()
        if not deleted:
            return Response({"detail": "No estás inscrito en este evento."}, status=400)
        return Response({"detail": "Inscripción cancelada."})
