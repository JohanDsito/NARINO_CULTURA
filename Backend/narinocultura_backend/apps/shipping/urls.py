from django.urls import path

from apps.shipping import views

urlpatterns = [
    path("shipping/divipola/", views.DivipolaAPIView.as_view()),
    path("artists/me/shipping/", views.MyShippingSettingsAPIView.as_view()),
    path("shipping/addresses/", views.AddressListAPIView.as_view()),
    path("shipping/addresses/<uuid:pk>/", views.AddressDetailAPIView.as_view()),
]
