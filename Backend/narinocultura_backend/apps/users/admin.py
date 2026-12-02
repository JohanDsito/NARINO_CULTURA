from django.contrib import admin
from django.contrib.auth.admin import UserAdmin as DjangoUserAdmin
from django.http import HttpResponse

from apps.users.models import EmailVerification, PasswordReset, User
from utils.admin import PaymentSafeDeleteMixin, UploadRulesAdminMixin
from utils.exceptions import LeadingBidError
from utils.media import IMAGE_UPLOAD
from utils.throttling import AdminLoginThrottle


@admin.register(User)
class UserAdmin(UploadRulesAdminMixin, PaymentSafeDeleteMixin, DjangoUserAdmin):
    artworks_lookup = "artist__user"
    upload_rules = {"avatar": IMAGE_UPLOAD}

    def get_deleted_objects(self, objs, request):
        from apps.auctions.models import Auction

        deleted, model_count, perms_needed, protected = super().get_deleted_objects(objs, request)
        if Auction.objects.filter(highest_bidder__in=objs, status=Auction.Status.ACTIVA).exists():
            protected = [*protected, str(LeadingBidError.default_detail)]
        return deleted, model_count, perms_needed, protected
    ordering = ("email",)
    list_display = ("email", "role", "is_active", "is_verified", "is_staff")
    search_fields = ("email", "first_name", "last_name")
    fieldsets = (
        (None, {"fields": ("email", "password")}),
        ("Información", {"fields": ("first_name", "last_name", "role", "phone", "avatar")}),
        ("Permisos", {"fields": ("is_active", "is_verified", "is_staff", "is_superuser", "groups", "user_permissions")}),
        ("Fechas", {"fields": ("last_login",)}),
    )
    add_fieldsets = (
        (
            None,
            {
                "classes": ("wide",),
                "fields": ("email", "password1", "password2", "role"),
            },
        ),
    )
    filter_horizontal = ("groups", "user_permissions")


@admin.register(EmailVerification)
class EmailVerificationAdmin(admin.ModelAdmin):
    list_display = ("created_at", "user", "used", "expires_at")
    search_fields = ("user__email", "token")


@admin.register(PasswordReset)
class PasswordResetAdmin(admin.ModelAdmin):
    list_display = ("created_at", "user", "used", "expires_at")
    search_fields = ("user__email", "token")



# El login del panel de Django tiene el mismo límite de intentos por IP que el de la API
_login_del_panel = admin.site.login


def login_con_limite(request, extra_context=None):
    if request.method == "POST" and not AdminLoginThrottle().allow_request(request, None):
        return HttpResponse(
            "Hiciste demasiados intentos. Espera un minuto e intenta de nuevo.",
            status=429,
            content_type="text/plain; charset=utf-8",
        )
    return _login_del_panel(request, extra_context)


admin.site.login = login_con_limite
