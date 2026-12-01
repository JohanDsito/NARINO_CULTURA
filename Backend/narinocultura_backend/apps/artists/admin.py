from django.contrib import admin

from apps.artists.models import ArtistProfile, Follow, PortfolioItem
from utils.admin import PaymentSafeDeleteMixin, UploadRulesAdminMixin
from utils.media import IMAGE_UPLOAD, VIDEO_UPLOAD


@admin.register(ArtistProfile)
class ArtistProfileAdmin(UploadRulesAdminMixin, PaymentSafeDeleteMixin, admin.ModelAdmin):
    upload_rules = {"profile_image": IMAGE_UPLOAD}
    artworks_lookup = "artist"
    list_display = ("artistic_name", "slug", "user", "followers_count", "is_public")
    search_fields = ("artistic_name", "slug", "user__email")
    list_filter = ("is_public", "discipline", "city")


@admin.register(Follow)
class FollowAdmin(admin.ModelAdmin):
    list_display = ("created_at", "follower", "artist")
    search_fields = ("follower__email", "artist__slug")


@admin.register(PortfolioItem)
class PortfolioItemAdmin(UploadRulesAdminMixin, admin.ModelAdmin):
    upload_rules = {"image": IMAGE_UPLOAD, "video": VIDEO_UPLOAD}
    list_display = ("title", "artist", "kind", "position", "created_at")
    search_fields = ("title", "artist__slug")
    list_filter = ("kind",)

