import posixpath
import re
from collections.abc import Callable
from dataclasses import dataclass
from urllib.parse import unquote, urljoin, urlparse, urlsplit, urlunsplit
from uuid import uuid4

from django.conf import settings
from django.utils.deconstruct import deconstructible
from rest_framework import serializers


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


def _is_mp3_frame(data: bytes) -> bool:
    """Cabecera de un cuadro MPEG de capa III: 11 bits de sincronía, versión y capa válidas, y una tasa de bits y una
    frecuencia que existen. Revisar las cuatro partes evita tomar por MP3 cualquier archivo que empiece por 0xFF."""
    if len(data) < 4 or data[0] != 0xFF or data[1] & 0xE0 != 0xE0:
        return False
    version, layer = (data[1] >> 3) & 0b11, (data[1] >> 1) & 0b11
    bitrate, frequency = data[2] >> 4, (data[2] >> 2) & 0b11
    return version != 0b01 and layer == 0b01 and bitrate != 0b1111 and frequency != 0b11


def sniff_audio_type(data: bytes) -> str | None:
    """Tipo real del audio según sus primeros bytes: MP3 (etiqueta ID3 o cuadro MPEG), M4A/AAC (`ftyp` con la marca
    `M4A `), OGG o WAV. Como `sniff_image_type`, no se confía en la extensión ni en el Content-Type del cliente."""
    if data.startswith(b"ID3") or _is_mp3_frame(data):
        return "audio/mpeg"
    if data[4:8] == b"ftyp" and data[8:12] == b"M4A ":
        return "audio/mp4"
    if data.startswith(b"OggS"):
        return "audio/ogg"
    if data[:4] == b"RIFF" and data[8:12] == b"WAVE":
        return "audio/wav"
    return None


MB = 1024 * 1024
# Bytes del comienzo del archivo que bastan para reconocer cualquiera de los formatos de arriba
SNIFF_BYTES = 16


@dataclass(frozen=True)
class MediaKind:
    """Una clase de archivo: cómo se reconoce por sus bytes y qué formatos se nombran en los mensajes."""

    sniff: Callable[[bytes], str | None]
    formats: str


IMAGE = MediaKind(sniff_image_type, "JPEG, PNG, WebP o HEIC")
VIDEO = MediaKind(sniff_video_type, "MP4, MOV o WebM")
AUDIO = MediaKind(sniff_audio_type, "MP3, M4A, OGG o WAV")


@dataclass(frozen=True)
class UploadRule:
    """Lo que admite un campo de subida: la clase de archivo, el tope en MB y cómo se nombra en los mensajes.

    Se puede usar como validador de un campo de DRF (`validators=[IMAGE_UPLOAD]`); `check_upload` es el que decide.
    """

    kind: MediaKind
    max_mb: int
    subject: str
    wrong_type: str = ""

    @property
    def max_bytes(self) -> int:
        return self.max_mb * MB

    @property
    def too_big_message(self) -> str:
        return f"{self.subject} no puede pesar más de {self.max_mb} MB."

    @property
    def wrong_type_message(self) -> str:
        return self.wrong_type or f"{self.subject} debe ser {self.kind.formats}."

    def __call__(self, upload) -> None:
        check_upload(upload, self)


def check_upload(upload, *rules: UploadRule, wrong_type: str = "") -> tuple[UploadRule, str]:
    """Valida un archivo subido contra las reglas de su campo y devuelve la regla que cumple y su tipo real.

    - El tipo se reconoce por los primeros bytes; gana la primera regla cuya clase lo reconozca.
    - Con una sola regla, el tope no depende del tipo: un archivo que lo pasa se rechaza por el peso antes de leerlo.
    - Con varias (el portafolio admite imágenes y videos), primero se reconoce el tipo y después se aplica su tope.

    El archivo queda al principio, listo para guardarse o leerse completo.
    """
    if len(rules) == 1 and upload.size > rules[0].max_bytes:
        raise serializers.ValidationError(rules[0].too_big_message)
    head = upload.read(SNIFF_BYTES)
    upload.seek(0)
    for rule in rules:
        mime_type = rule.kind.sniff(head)
        if mime_type:
            break
    else:
        raise serializers.ValidationError(wrong_type or rules[0].wrong_type_message)
    if upload.size > rule.max_bytes:
        raise serializers.ValidationError(rule.too_big_message)
    return rule, mime_type


# Reglas de cada campo. Los topes y los mensajes son los mismos que muestran la web (`limites.ts`) y la app
# (`limites.dart`) antes de subir.
IMAGE_UPLOAD = UploadRule(IMAGE, 10, "La imagen")
THUMBNAIL_UPLOAD = UploadRule(IMAGE, 5, "La imagen")
AUDIO_UPLOAD = UploadRule(AUDIO, 20, "El audio")
VIDEO_UPLOAD = UploadRule(VIDEO, 50, "El video")
FLYER_UPLOAD = UploadRule(IMAGE, 5, "El afiche", wrong_type=f"El afiche debe ser una imagen {IMAGE.formats}.")
PORTFOLIO_WRONG_TYPE = f"El archivo debe ser una imagen ({IMAGE.formats}) o un video ({VIDEO.formats})."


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
