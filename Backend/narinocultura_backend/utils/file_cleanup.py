"""Borrado de archivos del almacenamiento (Cloudinary en producción) cuando su fila desaparece.

Django borra las filas pero nunca los archivos: sin esto, las fotos y el audio de una cuenta eliminada quedan
con URL pública para siempre. Cada app registra aquí sus campos desde `AppConfig.ready()`.
"""
import logging

from django.db import transaction
from django.db.models.signals import post_delete, post_save, pre_save

logger = logging.getLogger(__name__)

REPLACED_ATTR = "_replaced_files"


def delete_stored_file(storage, name):
    """Borra `name` del almacenamiento y deja un error en el log si este no pudo hacerlo.

    Cloudinary no lanza una excepción cuando falla: devuelve False. Otros almacenamientos devuelven None."""
    if storage.delete(name) is False:
        logger.error("No se pudo borrar el archivo %s del almacenamiento: quedó huérfano.", name)


def delete_on_commit(storage, name):
    transaction.on_commit(lambda: delete_stored_file(storage, name), robust=True)


def register_file_cleanup(model, *field_names):
    """Borra del almacenamiento los archivos de `field_names` al eliminar una fila o al reemplazarlos.

    El borrado se hace con `transaction.on_commit`: si la transacción se revierte, los archivos se conservan.
    Un archivo reemplazado se borra solo después de guardar la fila con el archivo nuevo (post_save): si la
    subida del nuevo falla, la fila sigue apuntando a un archivo que todavía existe. Un fallo del almacenamiento
    se registra en el log sin romper la respuesta (la fila ya cambió).
    """
    uid = f"file_cleanup:{model._meta.label_lower}"

    def delete_files(sender, instance, **kwargs):
        for name in field_names:
            file = getattr(instance, name)
            if file:
                delete_on_commit(file.storage, file.name)

    def remember_replaced_files(sender, instance, raw=False, update_fields=None, **kwargs):
        instance.__dict__[REPLACED_ATTR] = []
        if raw or instance._state.adding:
            return
        names = [name for name in field_names if update_fields is None or name in update_fields]
        if not names:
            return
        previous = sender._default_manager.filter(pk=instance.pk).values(*names).first()
        if previous is None:
            return
        instance.__dict__[REPLACED_ATTR] = [(name, previous[name]) for name in names if previous[name]]

    def delete_replaced_files(sender, instance, **kwargs):
        for name, old_name in instance.__dict__.pop(REPLACED_ATTR):
            if old_name != getattr(instance, name).name:
                delete_on_commit(sender._meta.get_field(name).storage, old_name)

    post_delete.connect(delete_files, sender=model, weak=False, dispatch_uid=f"{uid}:delete")
    pre_save.connect(remember_replaced_files, sender=model, weak=False, dispatch_uid=f"{uid}:remember")
    post_save.connect(delete_replaced_files, sender=model, weak=False, dispatch_uid=f"{uid}:replace")
