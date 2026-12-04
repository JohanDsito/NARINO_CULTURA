"""Datos para cada tarea del piloto (V-0036): lo que el participante necesita para hacerla sin que nadie se lo dicte.

La instrucción sigue nombrando solo el objetivo, como manda el método de usabilidad; debajo, la franja muestra estos
datos mientras la tarea está en curso. Se configuran en la consola al crear la sesión. Los valores por defecto salen de
lo que hay en la plataforma, para que la búsqueda de la T4 encuentre a alguien y la subasta de la T6 esté activa.

Los textos dependen del cliente (`App Android` o `Web`): en el celular la foto está en la galería y en la web, en el
computador. El back los arma para que la web y la app muestren lo mismo."""

from __future__ import annotations

from django.conf import settings
from django.db.models import Count
from django.utils import timezone

from utils.money import format_price

TITULO_PAGO = "Pago de prueba: no se cobra dinero real"
# Los datos de tarjeta que documenta Wompi para su sandbox (llave `pub_test_`), con una tarjeta que sale aprobada. Si el
# checkout pide algo más, lo cubre `OTROS_DATOS`: aquí no va ningún campo que no se haya visto en la pantalla real
PAGO_DE_PRUEBA = (
    ("Número de tarjeta", "4242 4242 4242 4242"),
    ("Vencimiento", "Cualquier fecha futura, por ejemplo 12/30"),
    ("CVC", "Cualquiera de 3 dígitos, por ejemplo 123"),
    ("Nombre del titular", "Cualquiera, por ejemplo el tuyo"),
)
# Wompi se abre aparte (otra pestaña de la web o el navegador del celular) y allí no está la franja
ANTES_DE_PAGAR = (
    "Wompi se abre en otra página, donde no ves estos datos. La tarjeta es 4242 cuatro veces; la fecha y el CVC, los "
    "que quieras."
)
OTROS_DATOS = (
    "Si el pago te pide otros datos (documento, correo o teléfono), escribe los tuyos o datos de ejemplo: es un pago de "
    "prueba y no se cobra."
)
TRAS_PAGAR = (
    "Al pagar, Wompi te devuelve a la plataforma. Espera unos segundos hasta que diga «¡Pago confirmado!»."
)
PUJA = "Puja más que la oferta actual."

SUBASTA_NO_ACTIVA = "Esa subasta ya no está activa: elige otra."
OBRA_NO_DISPONIBLE = "Esa obra ya no está disponible: elige otra."
SIN_SUBASTA = "No hay ninguna subasta activa: la T6 no se podrá hacer. Crea o aprueba una antes de la sesión."
SUBASTA_VENCIDA = "La subasta «{}» ya no está activa: crea otra sesión con una subasta activa."
OBRA_VENDIDA = "La obra sugerida «{}» ya no está disponible: el participante elegirá otra."

AFICHE = "afiche-ejemplo.png"
IMAGENES = ("obra-ejemplo-1.jpg", "obra-ejemplo-2.jpg")


def _material(nombre: str) -> str:
    """El material de ejemplo está en la web y se descarga igual desde el computador o el celular. No va en `/piloto/`:
    esas direcciones son el enlace del QR y en el celular abren la app (App Link), no el navegador."""
    return f"{settings.FRONTEND_URL.rstrip('/')}/material-piloto/{nombre}"


def subastas_activas():
    from apps.auctions.models import Auction

    return (
        Auction.objects.filter(status=Auction.Status.ACTIVA, ends_at__gt=timezone.now())
        .select_related("artwork")
        .order_by("-ends_at")
    )


def obras_disponibles():
    from apps.artworks.models import Artwork

    return Artwork.objects.filter(status=Artwork.Status.DISPONIBLE).order_by("-created_at")


def opciones() -> dict:
    """Lo que la consola ofrece al crear la sesión, con sus valores por defecto.

    El género y la ciudad por defecto son la pareja con más músicos activos; la subasta, la activa que dura más."""
    from apps.musicians.models import MusicGenre, MusicianProfile

    parejas = (
        MusicianProfile.objects.filter(is_active=True, genres__isnull=False)
        .values("genres__name", "city")
        .annotate(n=Count("id"))
        .order_by("-n", "genres__name", "city")
    )
    pareja = parejas.first()
    subastas = list(subastas_activas()[:20])
    ciudades = MusicianProfile.objects.filter(is_active=True).values_list("city", flat=True)
    return {
        "defaults": {
            "genre": pareja["genres__name"] if pareja else "",
            "city": pareja["city"] if pareja else "",
            "artwork": None,
            "auction": str(subastas[0].id) if subastas else None,
        },
        "genres": list(MusicGenre.objects.order_by("name").values_list("name", flat=True)),
        "cities": sorted({c.strip() for c in ciudades if c.strip()}),
        "auctions": [{"id": str(s.id), "title": s.artwork.title} for s in subastas],
        "artworks": [
            {"id": str(o.id), "title": o.title, "price": format_price(o.price)} for o in obras_disponibles()[:50]
        ],
    }


def validar(*, artwork, auction) -> dict:
    """Los errores de la obra y la subasta elegidas, por campo; las que ya no sirven no se guardan en la sesión."""
    errores = {}
    if auction is not None and not subastas_activas().filter(pk=auction.pk).exists():
        errores["auction"] = SUBASTA_NO_ACTIVA
    if artwork is not None and not obras_disponibles().filter(pk=artwork.pk).exists():
        errores["artwork"] = OBRA_NO_DISPONIBLE
    return errores


def avisos(session) -> list[str]:
    """Lo que la consola avisa de una sesión: su subasta u obra dejó de servir, o la T6 no tiene subasta."""
    tareas = {t.task for t in session.tasks.all()}
    lista = []
    if "T6" in tareas:
        if session.auction is None:
            lista.append(SIN_SUBASTA)
        elif not subastas_activas().filter(pk=session.auction_id).exists():
            lista.append(SUBASTA_VENCIDA.format(session.auction.artwork.title))
    if "T5" in tareas and session.artwork is not None and not obras_disponibles().filter(pk=session.artwork_id).exists():
        lista.append(OBRA_VENDIDA.format(session.artwork.title))
    return lista


def _dato(etiqueta: str, valor: str) -> dict:
    return {"label": etiqueta, "value": valor}


def _enlace(etiqueta: str, nombre: str) -> dict:
    return {"label": etiqueta, "url": _material(nombre)}


def para_tarea(session, tarea: str) -> dict | None:
    """«Datos para esta tarea»: pares etiqueta y valor, notas, el recuadro del pago de prueba y enlaces al material de
    ejemplo. `None` si la tarea no necesita datos (T1 y T2)."""
    from apps.pilot.models import PilotSession

    en_app = session.client == PilotSession.Client.APP
    datos = {"items": [], "notes": [], "payment": None, "links": []}
    if tarea == "T3":
        datos["notes"].append("Usa una foto de tu galería." if en_app else "Usa una imagen de tu computador.")
        datos["links"] = [
            _enlace(f"Imagen de ejemplo {n}", nombre) for n, nombre in enumerate(IMAGENES, start=1)
        ]
    elif tarea == "T4":
        if session.genre:
            datos["items"].append(_dato("Género", session.genre))
        if session.city:
            datos["items"].append(_dato("Ciudad", session.city))
    elif tarea == "T5":
        if session.artwork is not None:
            datos["items"].append(_dato("Obra sugerida", session.artwork.title))
        datos["payment"] = {
            "title": TITULO_PAGO,
            "items": [_dato(e, v) for e, v in PAGO_DE_PRUEBA],
            "notes": [ANTES_DE_PAGAR, OTROS_DATOS],
        }
        datos["notes"].append(TRAS_PAGAR)
    elif tarea == "T6":
        if session.auction is not None:
            datos["items"].append(_dato("Subasta", session.auction.artwork.title))
        datos["notes"].append(PUJA)
    elif tarea == "T7":
        datos["notes"].append(
            "Usa el afiche que está en la galería de tu celular."
            if en_app
            else "Usa el afiche que te dieron en el computador."
        )
        datos["links"] = [_enlace("Descargar un afiche de ejemplo", AFICHE)]
    else:
        return None
    return datos
