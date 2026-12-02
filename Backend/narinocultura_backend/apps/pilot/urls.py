from django.urls import path

from apps.pilot.views import (
    AdminPilotSessionDetailAPIView,
    AdminPilotSessionsAPIView,
    PilotActionAPIView,
    PilotLinkAPIView,
    PilotParticipantAPIView,
)

urlpatterns = [
    path("admin/pilot/sessions/", AdminPilotSessionsAPIView.as_view(), name="admin-pilot-sessions"),
    path("admin/pilot/sessions/<uuid:pk>/", AdminPilotSessionDetailAPIView.as_view(), name="admin-pilot-session"),
    path("pilot/<str:join_code>/", PilotParticipantAPIView.as_view(), name="pilot-session"),
    path("pilot/<str:join_code>/link/", PilotLinkAPIView.as_view(), name="pilot-link"),
    path("pilot/<str:join_code>/<str:action>/", PilotActionAPIView.as_view(), name="pilot-action"),
]
