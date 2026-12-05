from django.urls import path

from apps.marketplace import views

urlpatterns = [
    path("marketplace/cart/", views.CartAPIView.as_view()),
    path("marketplace/cart/items/", views.CartItemsAPIView.as_view()),
    path("marketplace/checkout/", views.CheckoutAPIView.as_view()),
    path("marketplace/quote/", views.QuoteAPIView.as_view()),
    path("marketplace/orders/", views.OrdersAPIView.as_view()),
    path("marketplace/orders/<uuid:pk>/", views.OrderDetailAPIView.as_view()),
    path("marketplace/orders/<uuid:pk>/decline-offer/", views.DeclineAuctionOfferAPIView.as_view()),
    path("marketplace/orders/<uuid:pk>/quote/", views.OrderQuoteAPIView.as_view()),
    path("marketplace/orders/<uuid:pk>/delivery/", views.OrderDeliveryAPIView.as_view()),
    path("marketplace/sales/", views.SalesAPIView.as_view()),
    path("marketplace/favorites/", views.FavoritesAPIView.as_view()),
]

