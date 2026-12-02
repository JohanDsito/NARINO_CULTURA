from django.utils import timezone
from rest_framework import generics, status
from rest_framework.response import Response
from rest_framework.views import APIView

from apps.notifications.models import Notification, PushDevice
from apps.notifications.serializers import NotificationSerializer, PushDeviceSerializer

TRUTHY = {"1", "true", "si", "sí", "yes"}


class NotificationListAPIView(generics.ListAPIView):
    """Bandeja del usuario autenticado. `?unread=true` (o `?no_leidas=true`) solo trae las no leídas."""

    serializer_class = NotificationSerializer

    def get_queryset(self):
        qs = Notification.objects.filter(recipient=self.request.user)
        params = self.request.query_params
        if (params.get("unread") or params.get("no_leidas") or "").lower() in TRUTHY:
            qs = qs.filter(read_at__isnull=True)
        return qs


class NotificationUnreadCountAPIView(APIView):
    def get(self, request):
        count = Notification.objects.filter(recipient=request.user, read_at__isnull=True).count()
        return Response({"unread": count})


class NotificationMarkReadAPIView(APIView):
    def post(self, request, pk):
        notification = Notification.objects.filter(id=pk, recipient=request.user).first()
        if not notification:
            return Response({"detail": "Notificación no encontrada."}, status=status.HTTP_404_NOT_FOUND)
        if notification.read_at is None:
            notification.read_at = timezone.now()
            notification.save(update_fields=["read_at", "updated_at"])
        return Response(NotificationSerializer(notification).data)

    # La app móvil marca como leída con PATCH
    patch = post


class NotificationMarkAllReadAPIView(APIView):
    def post(self, request):
        updated = Notification.objects.filter(recipient=request.user, read_at__isnull=True).update(
            read_at=timezone.now(), updated_at=timezone.now()
        )
        return Response({"updated": updated})


class PushDeviceAPIView(APIView):
    """El celular de quien inició sesión, para recibir los avisos como notificación push.

    POST lo registra (si el FID era de otra cuenta, pasa a esta: es el mismo celular con otra sesión).
    DELETE lo quita al cerrar sesión, para que la siguiente persona no reciba los avisos de esta."""

    def post(self, request):
        serializer = PushDeviceSerializer(data=request.data)
        serializer.is_valid(raise_exception=True)
        _, creado = PushDevice.objects.update_or_create(
            fid=serializer.validated_data["fid"],
            defaults={"user": request.user, "platform": serializer.validated_data["platform"]},
        )
        return Response(status=status.HTTP_201_CREATED if creado else status.HTTP_200_OK)

    def delete(self, request):
        fid = str(request.data.get("fid") or "").strip()
        PushDevice.objects.filter(fid=fid, user=request.user).delete()
        return Response(status=status.HTTP_204_NO_CONTENT)
