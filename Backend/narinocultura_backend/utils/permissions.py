from rest_framework.permissions import BasePermission

ADMIN_NO_USA = "El administrador modera la plataforma: no compra, no puja, no sigue ni guarda favoritos."


class HasRole(BasePermission):
    allowed_roles = ()

    def has_permission(self, request, view):
        if not request.user or not request.user.is_authenticated:
            return False
        return request.user.role in self.allowed_roles


class IsArtist(HasRole):
    allowed_roles = ("ARTISTA",)


class IsBuyer(HasRole):
    allowed_roles = ("COMPRADOR",)


class IsCulturalManager(HasRole):
    allowed_roles = ("GESTOR_CULTURAL", "ADMINISTRADOR")


class IsAdmin(HasRole):
    allowed_roles = ("ADMINISTRADOR",)



class NotAdmin(BasePermission):
    """V-0035: comprar, pujar, seguir y guardar favoritos son de quien usa la plataforma. El administrador solo modera
    y crea eventos institucionales. Sin sesión, 401 como el resto de la API."""

    message = ADMIN_NO_USA

    def has_permission(self, request, view):
        user = request.user
        return bool(user and user.is_authenticated and user.role != "ADMINISTRADOR")
