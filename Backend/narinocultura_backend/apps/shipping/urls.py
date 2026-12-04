from django.urls import path

from apps.shipping import views

urlpatterns = [
    path("shipping/divipola/", views.DivipolaAPIView.as_view()),
    path("artists/me/shipping/", views.MyShippingSettingsAPIView.as_view()),
    path("shipping/addresses/", views.AddressListAPIView.as_view()),
    path("shipping/addresses/<uuid:pk>/", views.AddressDetailAPIView.as_view()),
    path("shipping/shipments/<uuid:pk>/ship/", views.MarkShippedAPIView.as_view()),
    path("shipping/shipments/<uuid:pk>/ready/", views.MarkReadyAPIView.as_view()),
    path("shipping/shipments/<uuid:pk>/deliver/", views.ConfirmWithCodeAPIView.as_view()),
    path("shipping/shipments/<uuid:pk>/received/", views.ConfirmReceivedAPIView.as_view()),
    path("shipping/shipments/<uuid:pk>/claim/", views.OpenClaimAPIView.as_view()),
    path("shipping/claims/<uuid:pk>/accept-cancel/", views.AcceptCancelAPIView.as_view()),
    path("shipping/claims/<uuid:pk>/artist-response/", views.ArtistResponseAPIView.as_view()),
    path("shipping/claims/<uuid:pk>/return-address/", views.ReturnAddressAPIView.as_view()),
    path("shipping/claims/<uuid:pk>/return-received/", views.ReturnReceivedAPIView.as_view()),
    path("shipping/claims/<uuid:pk>/refund-account/", views.RefundAccountAPIView.as_view()),
    path("admin/claims/", views.AdminClaimListAPIView.as_view()),
    path("admin/claims/<uuid:pk>/", views.AdminClaimDetailAPIView.as_view()),
    path("admin/claims/<uuid:pk>/resolve/", views.AdminResolveClaimAPIView.as_view()),
    path("admin/claims/<uuid:pk>/request-account/", views.AdminRequestAccountAPIView.as_view()),
    path("admin/claims/<uuid:pk>/refund/", views.AdminRegisterRefundAPIView.as_view()),
]
