from django.urls import path

from apps.pilot.views import (
    AdminPilotIncidentAPIView,
    AdminPilotIncidentsAPIView,
    AdminPilotNoteAPIView,
    AdminPilotOptionsAPIView,
    AdminPilotPdfAPIView,
    AdminPilotPersonalDataAPIView,
    AdminPilotResultsAPIView,
    AdminPilotSessionDetailAPIView,
    AdminPilotSessionsAPIView,
    AdminPilotTestAuctionAPIView,
    PilotActionAPIView,
    PilotAnswerAPIView,
    PilotLinkAPIView,
    PilotParticipantAPIView,
    PilotQuestionnaireAPIView,
    PilotRedeemAPIView,
)

urlpatterns = [
    path("admin/pilot/sessions/", AdminPilotSessionsAPIView.as_view(), name="admin-pilot-sessions"),
    path("admin/pilot/options/", AdminPilotOptionsAPIView.as_view(), name="admin-pilot-options"),
    path("admin/pilot/test-auction/", AdminPilotTestAuctionAPIView.as_view(), name="admin-pilot-test-auction"),
    path("admin/pilot/sessions/<uuid:pk>/", AdminPilotSessionDetailAPIView.as_view(), name="admin-pilot-session"),
    path("admin/pilot/sessions/<uuid:pk>/notes/<str:task>/", AdminPilotNoteAPIView.as_view(), name="admin-pilot-note"),
    path(
        "admin/pilot/sessions/<uuid:pk>/incidents/", AdminPilotIncidentsAPIView.as_view(), name="admin-pilot-incidents"
    ),
    path(
        "admin/pilot/sessions/<uuid:pk>/incidents/<uuid:incident_id>/",
        AdminPilotIncidentAPIView.as_view(),
        name="admin-pilot-incident",
    ),
    path("admin/pilot/sessions/<uuid:pk>/pdf/", AdminPilotPdfAPIView.as_view(), name="admin-pilot-pdf"),
    path("admin/pilot/results/", AdminPilotResultsAPIView.as_view(), name="admin-pilot-results"),
    path("admin/pilot/personal-data/", AdminPilotPersonalDataAPIView.as_view(), name="admin-pilot-personal-data"),
    # Antes que «pilot/<código>/…»: si no, «questionnaire» y «link» se leerían como códigos de ingreso
    path("pilot/questionnaire/", PilotQuestionnaireAPIView.as_view(), name="pilot-questionnaire"),
    path("pilot/link/<str:token>/", PilotRedeemAPIView.as_view(), name="pilot-redeem"),
    path("pilot/<str:join_code>/", PilotParticipantAPIView.as_view(), name="pilot-session"),
    path("pilot/<str:join_code>/link/", PilotLinkAPIView.as_view(), name="pilot-link"),
    path("pilot/<str:join_code>/consent/", PilotAnswerAPIView.as_view(), {"step": "consent"}, name="pilot-consent"),
    path("pilot/<str:join_code>/answers/", PilotAnswerAPIView.as_view(), {"step": "answers"}, name="pilot-answers"),
    path("pilot/<str:join_code>/<str:action>/", PilotActionAPIView.as_view(), name="pilot-action"),
]
