import posixpath
import re
from urllib.parse import unquote, urljoin, urlparse, urlsplit, urlunsplit
from uuid import uuid4

from django.conf import settings
from django.utils.deconstruct import deconstructible


def artwork_image_url(artwork, request=None) -> str:
    """URL absoluta de la imagen principal de una obra (archivo subido o URL externa)."""
    if artwork.main_image:
        url = artwork.main_image.url
        return request.build_absolute_uri(url) if request else url
    return artwork.main_image_url or ""


def public_name(user, fallback: str = "Postor") -> str:
    """Nombre visible para otros usuarios: nombre e inicial del apellido ("Ana P."). Nunca el correo."""
    initial = f" {user.last_name[:1]}." if user.last_name else ""
    return f"{user.first_name}{initial}".strip() or fallback


IMAGE_EXTENSIONS = {"image/jpeg": ".jpg", "image/png": ".png", "image/webp": ".webp", "image/heic": ".heic"}


def sniff_image_type(data: bytes) -> str | None:
    """Tipo real de la imagen según sus primeros bytes (no se confía en la extensión ni en el
    Content-Type que envía el cliente). Solo los formatos que Gemini acepta."""
    if data.startswith(b"\xff\xd8\xff"):
        return "image/jpeg"
    if data.startswith(b"\x89PNG\r\n\x1a\n"):
        return "image/png"
    if data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return "image/webp"
    if data[4:8] == b"ftyp" and data[8:12] in (b"heic", b"heix", b"hevc", b"mif1", b"msf1"):
        return "image/heic"
    return None



# Marcas de `ftyp` de los MP4 que graban los teléfonos y las cámaras (ISO base media y sus variantes)
_MP4_BRANDS = {b"isom", b"iso2", b"iso5", b"iso6", b"mp41", b"mp42", b"avc1", b"M4V ", b"dash", b"3gp4", b"3gp5", b"3gp6"}


def sniff_video_type(data: bytes) -> str | None:
    """Tipo real del video según sus primeros bytes: MP4, MOV (QuickTime) o WebM. Como `sniff_image_type`, no se
    confía en la extensión ni en el Content-Type del cliente."""
    if data.startswith(b"\x1a\x45\xdf\xa3"):
        return "video/webm"
    if data[4:8] == b"ftyp":
        brand = data[8:12]
        if brand == b"qt  ":
            return "video/quicktime"
        if brand in _MP4_BRANDS:
            return "video/mp4"
    return None


def stored_file_url(file) -> str:
    """URL absoluta de un archivo guardado (en Cloudinary ya viene completa; en disco local se completa con API_BASE_URL)."""
    url = file.url
    return url if urlparse(url).scheme else urljoin(settings.API_BASE_URL, url)


LEGACY_FLYER_DIR = "events/flyers/"
_CLOUDINARY_PATH = re.compile(r"^(?:image|video|raw)/upload/(?:v\d+/)?(?P<public_id>.+)$")


def _own_prefix_path(parts, base_url: str) -> str | None:
    """Parte de la ruta que sigue a `base_url` si `parts` es una URL de ese mismo sitio; None si es de otro."""
    base = urlsplit(base_url)
    if (parts.scheme, parts.netloc) != (base.scheme, base.netloc) or not parts.path.startswith(base.path):
        return None
    return parts.path[len(base.path):]


def legacy_flyer_name(url: str, storage) -> str | None:
    """Nombre, tal como lo usa `storage.delete`, de un afiche subido antes de existir `Event.flyer`; o None.

    Esos afiches quedaron como URL en `image_url`. Solo cuenta una URL de nuestro propio almacenamiento que
    apunte exactamente a la carpeta de afiches: el nombre se saca de la ruta (no se busca el texto dentro de
    ella) y se rechazan `..`, `\\`, `%` sin decodificar y cualquier otro sitio o cloud.

    - Disco local: la URL es API_BASE_URL + MEDIA_URL + nombre.
    - Cloudinary (django-cloudinary-storage): `save` antepone PREFIX (por defecto MEDIA_URL) al nombre y
      devuelve el public_id que Cloudinary guardó; `url()` lo muestra como `<MEDIA_URL><tipo>/upload/[v123/]<public_id>`
      y `delete()` espera ese mismo public_id, sin anteponer nada. Por eso el nombre es el public_id de la URL y
      debe empezar por el prefijo que la propia librería le pone a la carpeta de afiches.
    """
    parts = urlsplit(url)
    cloudinary = hasattr(storage, "_prepend_prefix")
    if cloudinary:
        rest = _own_prefix_path(parts, settings.MEDIA_URL)
        match = _CLOUDINARY_PATH.match(rest) if rest is not None else None
        if match:
            raw = match["public_id"]
        elif rest is not None:
            # Con PREFIX = MEDIA_URL (la configuración de producción) el public_id empieza por una URL y
            # Cloudinary lo trata como remoto: `url()` devuelve el propio public_id, sin `<tipo>/upload/`.
            raw = urlunsplit(parts._replace(query="", fragment=""))
        else:
            raw = None
        prefix = storage._prepend_prefix(LEGACY_FLYER_DIR)
    else:
        raw = _own_prefix_path(parts, urljoin(settings.API_BASE_URL, settings.MEDIA_URL))
        prefix = LEGACY_FLYER_DIR
    if raw is None:
        return None
    name = unquote(raw)
    segments = name.split("/")
    unsafe = "%" in name or "\\" in name or "\x00" in name or ".." in segments
    if unsafe or not name.startswith(prefix) or (not cloudinary and posixpath.normpath(name) != name):
        return None
    return name


# Largo máximo de la ruta guardada en la base para los archivos subidos (FileField/ImageField)
UPLOAD_PATH_MAX_LENGTH = 255


@deconstructible
class UniqueUploadPath:
    """``upload_to`` que guarda cada archivo como ``<carpeta>/<uuid>.<extensión>``.

    El nombre original no se usa: los de los teléfonos ("WhatsApp Image 2026-11-30 at 7.36.12 PM (1).jpeg")
    hacían pasar la ruta del límite de la columna y el guardado fallaba con un 500 en PostgreSQL. Además
    evita nombres con espacios, tildes o datos personales en las URL públicas.
    """

    def __init__(self, folder: str):
        self.folder = folder.strip("/")

    def __call__(self, instance, filename: str) -> str:
        extension = posixpath.splitext(filename or "")[1].lower()
        extension = extension if re.fullmatch(r"\.[a-z0-9]{1,5}", extension) else ""
        return f"{self.folder}/{uuid4().hex}{extension}"

    def __eq__(self, other):
        return isinstance(other, UniqueUploadPath) and other.folder == self.folder
