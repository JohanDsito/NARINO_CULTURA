from django.conf import settings
from django.core.files.storage import storages


def video_storage():
    """Almacenamiento del audio y del video. Cloudinary los guarda como recurso `video` (el almacenamiento por
    defecto solo sube imágenes y fallaría con un mp3 o un mp4). Es un callable para que las migraciones no dependan
    del entorno: sin Cloudinary configurado se usa el almacenamiento por defecto."""
    if settings.CLOUDINARY_CLOUD_NAME and settings.CLOUDINARY_API_KEY and settings.CLOUDINARY_API_SECRET:
        from cloudinary_storage.storage import VideoMediaCloudinaryStorage

        return VideoMediaCloudinaryStorage()
    return storages["default"]
