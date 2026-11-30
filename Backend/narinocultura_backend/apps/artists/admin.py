from django.contrib import admin

from apps.artists.models import ArtistProfile, Follow, PortfolioItem
from utils.admin import PaymentSafeDeleteMixin


@admin.register(ArtistProfile)
class ArtistProfileAdmin(PaymentSafeDeleteMixin, admin.ModelAdmin):
    artworks_lookup = "artist"
    list_display = ("artistic_name", "slug", "user", "followers_count", "is_public")
    search_fields = ("artistic_name", "slug", "user__email")
    list_filter = ("is_public", "discipline", "city")


@admin.register(Follow)
class FollowAdmin(admin.ModelAdmin):
    list_display = ("created_at", "follower", "artist")
    search_fields = ("follower__email", "artist__slug")


@admin.register(PortfolioItem)
class PortfolioItemAdmin(admin.ModelAdmin):
    list_display = ("title", "artist", "kind", "position", "created_at")
    search_fields = ("title", "artist__slug")
    list_filter = ("kind",)

