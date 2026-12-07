from django.urls import path

from apps.administration import views

urlpatterns = [
    path("admin/users/", views.AdminCreateUserAPIView.as_view()),
    path("admin/users/<uuid:pk>/", views.AdminUserDetailAPIView.as_view()),
    path("admin/users/<uuid:pk>/enable-bids/", views.AdminEnableBidsAPIView.as_view()),
    path("admin/artists/<slug:slug>/endorsement/", views.ArtistEndorsementAPIView.as_view()),
    path("admin/artworks/pending/", views.PendingArtworksAPIView.as_view()),
    path("admin/sellers/missing-data/", views.SellersMissingDataAPIView.as_view()),
    path("admin/artworks/<uuid:pk>/moderate/", views.ModerateArtworkAPIView.as_view()),
    path("admin/artworks/<uuid:pk>/pilot-test/", views.PilotTestArtworkAPIView.as_view()),
    path("admin/transactions/", views.AdminTransactionsAPIView.as_view()),
    path("admin/transactions/<uuid:pk>/refund/", views.AdminTransactionRefundAPIView.as_view()),
    path("admin/notifications/log/", views.AdminNotificationLogAPIView.as_view()),
    path("admin/audit-log/", views.AdminAuditLogAPIView.as_view()),
    path("admin/metrics/", views.AdminMetricsAPIView.as_view()),
    path("admin/pilot/evidence/", views.AdminPilotEvidenceAPIView.as_view()),
]

