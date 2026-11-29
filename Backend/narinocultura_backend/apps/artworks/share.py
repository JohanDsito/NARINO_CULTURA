"""Página pública para compartir una obra: /compartir/obras/<id>/ (fuera de /api/v1).

HTML con plantilla Django escapada y sin JavaScript. Lleva las etiquetas Open Graph y Twitter card para que
WhatsApp, Facebook y similares muestren una vista previa; las personas la ven como una tarjeta simple con los
botones "Ver en la web" y "Descargar la app"."""
import uuid
from urllib.parse import urlparse

from django.conf import settings
from django.shortcuts import render
from django.views.decorators.cache import cache_control
from django.views.decorators.http import require_safe

from apps.artworks.models import PUBLIC_ARTWORK_STATUSES, Artwork
from apps.auctions.models import Auction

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


def _public_artwork(raw_id):
    """La obra si el id es un UUID y está en un estado público; si no, None."""
    try:
        pk = uuid.UUID(str(raw_id))
    except ValueError:
        return None
    return (
        Artwork.objects.select_related("artist")
        .prefetch_related("images")
        .filter(pk=pk, status__in=PUBLIC_ARTWORK_STATUSES)
        .first()
    )


@require_safe
@cache_control(public=True, max_age=300)
def share_artwork(request, pk):
    artwork = _public_artwork(pk)
    if artwork is None:
        # Página con la marca (no el 404 pelado): la obra se vendió, se ocultó o el enlace está mal
        return render(request, "share/not_found.html", {"apk_url": apk_url()}, status=404)
    web = public_web_url()
    artist = artwork.artist.artistic_name
    auction = Auction.objects.filter(artwork=artwork, status=Auction.Status.ACTIVA).first()
    if auction:
        # En subasta se muestra la puja actual (si nadie pujó, es el precio base) y el botón va a la subasta
        price_label = "Puja actual"
        price = share_price(auction.current_price)
        web_path = f"/auctions/{auction.id}"
    else:
        price_label = ""
        price = share_price(artwork.price)
        web_path = f"/artworks/{artwork.id}"
    description = f"{price_label} {price} · por {artist}".strip()
    return render(
        request,
        "share/artwork.html",
        {
            "artwork": artwork,
            "price": price,
            "price_label": price_label,
            "artist": artist,
            "description": description,
            "image_url": _image_url(request, artwork),
            # Sin la cadena de consulta (?utm=...): la URL canónica es una sola
            "page_url": request.build_absolute_uri(request.path),
            "web_url": f"{web}{web_path}" if web else "",
            "apk_url": apk_url(),
            # DISPONIBLE no lleva pastilla; EN_SUBASTA y VENDIDA sí, con la etiqueta del glosario
            "status_label": artwork.get_status_display() if artwork.status != Artwork.Status.DISPONIBLE else "",
        },
    )
