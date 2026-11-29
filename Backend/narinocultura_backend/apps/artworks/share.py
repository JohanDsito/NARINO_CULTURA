"""Página pública para compartir una obra: /compartir/obras/<id>/ (fuera de /api/v1).

HTML con plantilla Django escapada y sin JavaScript. Lleva las etiquetas Open Graph y Twitter card para que
WhatsApp, Facebook y similares muestren una vista previa; las personas la ven como una tarjeta simple con los
botones "Ver en la web" y "Descargar la app"."""
from urllib.parse import urlparse

from django.conf import settings
from django.shortcuts import get_object_or_404, render
from django.views.decorators.cache import cache_control
from django.views.decorators.http import require_GET

from apps.artworks.models import PUBLIC_ARTWORK_STATUSES, Artwork

LOCAL_HOSTS = {"localhost", "127.0.0.1", "::1", "0.0.0.0"}


def share_price(value) -> str:
    """"$410.000": sin espacio ni decimales ("COP" va aparte, donde haga falta)."""
    return "$" + f"{value:,.0f}".replace(",", ".")


def public_web_url() -> str:
    """Origen de la web si es público (https y no localhost); si no, vacío y el botón no sale."""
    parsed = urlparse(settings.FRONTEND_URL)
    if parsed.scheme != "https" or not parsed.hostname or parsed.hostname in LOCAL_HOSTS:
        return ""
    return settings.FRONTEND_URL.rstrip("/")


def apk_url() -> str:
    """Solo http(s): un valor mal puesto (p. ej. javascript:) nunca llega al href."""
    url = (settings.APK_DOWNLOAD_URL or "").strip()
    return url if urlparse(url).scheme in {"http", "https"} else ""


def _image_url(request, artwork) -> str:
    if artwork.main_image:
        return request.build_absolute_uri(artwork.main_image.url)
    if artwork.main_image_url:
        return artwork.main_image_url
    gallery = next(iter(artwork.images.all()), None)
    if gallery and gallery.image:
        return request.build_absolute_uri(gallery.image.url)
    return gallery.image_url if gallery else ""


@require_GET
@cache_control(public=True, max_age=300)
def share_artwork(request, pk):
    artwork = get_object_or_404(
        Artwork.objects.select_related("artist").prefetch_related("images"),
        pk=pk,
        status__in=PUBLIC_ARTWORK_STATUSES,
    )
    web = public_web_url()
    price = share_price(artwork.price)
    artist = artwork.artist.artistic_name
    return render(
        request,
        "share/artwork.html",
        {
            "artwork": artwork,
            "price": price,
            "artist": artist,
            "description": f"{price} · por {artist}",
            "image_url": _image_url(request, artwork),
            "page_url": request.build_absolute_uri(),
            "web_url": f"{web}/artworks/{artwork.id}" if web else "",
            "apk_url": apk_url(),
            "sold": artwork.status == Artwork.Status.VENDIDA,
        },
    )
