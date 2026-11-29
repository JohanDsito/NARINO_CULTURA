from django.db import transaction
from django.db.models import Q

from utils.file_cleanup import delete_stored_file
from utils.media import legacy_flyer_name

from .models import Event


def _flyer_storage():
    return Event._meta.get_field("flyer").storage


def delete_unused_legacy_flyer(name):
    """Borra el archivo si ningún evento lo sigue usando y todavía existe.

    Se comprueba al confirmar la transacción, no antes: dos eventos que comparten afiche y se borran juntos
    (en cascada) programan los dos el borrado, y solo el primero debe encontrar el archivo."""
    storage = _flyer_storage()
    if Event.objects.filter(Q(flyer=name) | Q(image_url__contains=name)).exists():
        return
    if storage.exists(name):
        delete_stored_file(storage, name)


def release_legacy_flyer(url):
    """Programa el borrado del afiche legado al que apuntaba `url` (si es uno nuestro).

    Un organizador podría escribir la URL de un afiche ajeno: por eso no se borra si otro evento lo usa."""
    name = legacy_flyer_name(url, _flyer_storage())
    if name is not None:
        transaction.on_commit(lambda: delete_unused_legacy_flyer(name), robust=True)


def delete_legacy_flyer(sender, instance, **kwargs):
    """Al borrar un evento, borra también su afiche legado (el que quedó como URL en `image_url`)."""
    release_legacy_flyer(instance.image_url)
