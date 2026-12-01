from django.urls import path
from rest_framework.routers import DefaultRouter, SimpleRouter

from apps.artists.views import ArtistProfileViewSet, MyPayoutAccountAPIView, MyPortfolioViewSet

# Antes que el de artistas: si no, `artists/me/portfolio/` caería en el portafolio público del slug "me"
portfolio_router = SimpleRouter()
portfolio_router.register(r"artists/me/portfolio", MyPortfolioViewSet, basename="my-portfolio")

router = DefaultRouter()
router.register(r"artists", ArtistProfileViewSet, basename="artists")

urlpatterns = [
    # Antes que el de artistas, por la misma razón que el portafolio
    path("artists/me/payout-account/", MyPayoutAccountAPIView.as_view()),
    *portfolio_router.urls,
    *router.urls,
]

