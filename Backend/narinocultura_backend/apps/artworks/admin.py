from django.contrib import admin

from apps.artworks.models import Artwork, ArtworkImage, Category
from utils.admin import PaymentSafeDeleteMixin, UploadRulesAdminMixin
from utils.media import IMAGE_UPLOAD


@admin.register(Category)
class CategoryAdmin(admin.ModelAdmin):
    list_display = ("id", "name", "slug")
    search_fields = ("name", "slug")


class ArtworkImageInline(UploadRulesAdminMixin, admin.TabularInline):
    model = ArtworkImage
    upload_rules = {"image": IMAGE_UPLOAD}
    extra = 0


@admin.register(Artwork)
class ArtworkAdmin(UploadRulesAdminMixin, PaymentSafeDeleteMixin, admin.ModelAdmin):
    upload_rules = {"main_image": IMAGE_UPLOAD}
    list_display = ("title", "artist", "status", "price", "created_at")
    search_fields = ("title", "artist__slug")
    list_filter = ("status", "category")
    inlines = [ArtworkImageInline]

    def affected_artworks(self, objs):
        return Artwork.objects.filter(pk__in=[obj.pk for obj in objs])

