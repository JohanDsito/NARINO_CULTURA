from rest_framework.permissions import SAFE_METHODS, BasePermission

from apps.users.models import User


class IsArtworkOwnerOrReadOnly(BasePermission):
    """Leer, cualquiera. Crear o modificar una obra: solo una cuenta con rol de artista, y modificarla, solo su dueña o
    dueño. Si la administración le cambia el rol, deja de poder hacerlo (sus obras quedan como estaban)."""

    message = "Solo una cuenta de artista puede crear o modificar obras."

    @staticmethod
    def _es_artista(request):
        user = getattr(request, "user", None)
        return bool(user and user.is_authenticated and user.role == User.Role.ARTISTA)

    def has_permission(self, request, view):
        return request.method in SAFE_METHODS or self._es_artista(request)

    def has_object_permission(self, request, view, obj):
        if request.method in SAFE_METHODS:
            return True
        return self._es_artista(request) and obj.artist.user_id == request.user.id
