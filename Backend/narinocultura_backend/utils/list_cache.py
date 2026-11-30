"""Caché en Redis de los listados públicos más pedidos (#152): catálogo, eventos y artistas.

Solo se cachea el `list` de las peticiones **sin sesión**: con sesión, los listados llevan campos de cada persona
(`is_following`, `is_registered`). La clave lleva el host y la URL completa (filtros, orden y página) y una versión por
recurso. Guardar o borrar un modelo del que depende el listado sube esa versión, así que lo cacheado deja de leerse:

- **al guardar**, para que la misma petición ya vea el cambio;
- **otra vez al confirmar la transacción**, para descartar lo que otra petición haya cacheado mientras la transacción
  seguía abierta (todavía con los datos viejos).

El tiempo de vida corto es solo un respaldo para los cambios que no pasan por las señales (`QuerySet.update`).
"""
from django.core.cache import cache
from django.db import transaction
from django.db.models.signals import post_delete, post_save
from rest_framework.response import Response

LIST_CACHE_TIMEOUT = 120


def _version_key(namespace: str) -> str:
    return f"publist:{namespace}:version"


def list_cache_version(namespace: str) -> int:
    return cache.get(_version_key(namespace), 0)


def bump_list_cache(namespace: str) -> None:
    try:
        cache.incr(_version_key(namespace))
    except ValueError:
        # Primera vez (o la clave se perdió): sin vencimiento, para que la versión no vuelva a empezar
        cache.set(_version_key(namespace), 1, None)


def invalidate_list_cache(namespace: str) -> None:
    bump_list_cache(namespace)
    transaction.on_commit(lambda: bump_list_cache(namespace), robust=True)


def register_list_cache_invalidation(namespace: str, *models) -> None:
    """Invalida el listado `namespace` cuando se guarda o se borra una fila de `models`."""

    def handler(sender, **kwargs):
        invalidate_list_cache(namespace)

    for model in models:
        uid = f"publist:{namespace}:{model._meta.label_lower}"
        post_save.connect(handler, sender=model, weak=False, dispatch_uid=f"{uid}:save")
        post_delete.connect(handler, sender=model, weak=False, dispatch_uid=f"{uid}:delete")


class PublicListCacheMixin:
    """Para un ViewSet: cachea su `list` sin sesión bajo `list_cache_namespace`."""

    list_cache_namespace: str

    def list(self, request, *args, **kwargs):
        if request.user.is_authenticated:
            return super().list(request, *args, **kwargs)
        namespace = self.list_cache_namespace
        key = f"publist:{namespace}:v{list_cache_version(namespace)}:{request.get_host()}{request.get_full_path()}"
        cached = cache.get(key)
        if cached is not None:
            return Response(cached)
        response = super().list(request, *args, **kwargs)
        cache.set(key, response.data, LIST_CACHE_TIMEOUT)
        return response
