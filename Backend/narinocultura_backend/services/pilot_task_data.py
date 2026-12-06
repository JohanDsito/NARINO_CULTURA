"""Datos para cada tarea del piloto (V-0036): lo que el participante necesita para hacerla sin que nadie se lo dicte.

La instrucción sigue nombrando solo el objetivo, como manda el método de usabilidad; debajo, la franja muestra estos
datos mientras la tarea está en curso. Se configuran en la consola al crear la sesión. Los valores por defecto salen de
lo que hay en la plataforma, para que la búsqueda de la T4 encuentre a alguien y la subasta de la T6 esté activa. La
obra de la T5 y la subasta de la T6 son de prueba del piloto (`Artwork.is_pilot_test`): el pago de prueba de Wompi no
vende una obra real.

Los textos dependen del cliente (`App Android` o `Web`): en el celular la foto está en la galería y en la web, en el
computador. El back los arma para que la web y la app muestren lo mismo."""

from __future__ import annotations

from datetime import timedelta

from django.conf import settings
from django.db import transaction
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
# La obra de prueba solo se puede recoger en persona, en un punto de prueba (V-0037, I): no se pide una dirección real
ENTREGA_DE_PRUEBA = "Recoger en persona (es de prueba: no se entrega nada)"
PUJA = "Puja más que la oferta actual."

SUBASTA_NO_ACTIVA = "Esa subasta ya no está activa: elige otra."
SUBASTA_NO_DE_PRUEBA = "Esa subasta no es de una obra de prueba del piloto: elige una de la lista."
OBRA_NO_DE_PRUEBA = "Esa obra no es de prueba del piloto o está en subasta: elige una de la lista."
OBRA_REQUERIDA = "Elige la obra de prueba que va a comprar. Si no hay ninguna, márcala en «Obras» del panel."
OBRA_CON_PAGO = "Esa obra tiene un pago en curso: espera unos minutos o elige otra."
SIN_OBRA = "La T5 no tiene obra de prueba: crea otra sesión con una."
OBRA_NO_A_LA_VENTA = "La obra «{}» ya no está a la venta: al crear otra sesión con ella vuelve a estarlo."
SIN_SUBASTA = (
    "No hay ninguna subasta de prueba activa: la T6 no se podrá hacer. Crea una con una obra de prueba antes de la "
    "sesión."
)
SIN_OBRA_PARA_SUBASTA = (
    "No hay ninguna obra de prueba libre para la subasta: marca otra obra como de prueba en «Obras» del panel. La que "
    "elegiste para la T5 no sirve, porque esa se compra."
)
# Dura toda la semana del piloto: una subasta de prueba que vence a mitad de las sesiones deja sin T6 a las siguientes
DIAS_SUBASTA_DE_PRUEBA = 7
SUBASTA_VENCIDA = "La subasta «{}» ya no sirve para el piloto: crea otra sesión con una subasta de prueba activa."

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


def subastas_de_prueba():
    """Las subastas activas de obras de prueba del piloto: en una real, la puja del participante sería de verdad."""
    return subastas_activas().filter(artwork__is_pilot_test=True)


def obras_de_prueba():
    """Las obras de prueba del piloto que se pueden comprar: las vendidas o reservadas vuelven a la venta al crear la
    sesión; las que están en subasta no."""
    from apps.artworks.models import Artwork

    return Artwork.objects.filter(is_pilot_test=True).exclude(status=Artwork.Status.EN_SUBASTA).order_by("title")


def obras_para_subasta(excepto=None):
    """Las obras de prueba que pueden ir a una subasta de prueba: a la venta y sin subasta (cada obra tiene una sola).
    `excepto` es la obra elegida para la T5, que se compra en la misma sesión."""
    from apps.artworks.models import Artwork

    obras = obras_de_prueba().filter(status=Artwork.Status.DISPONIBLE, auction__isnull=True)
    return obras.exclude(id=excepto) if excepto else obras


@transaction.atomic
def crear_subasta_de_prueba(excepto=None):
    """Abre una subasta de prueba para la T6 con la primera obra de prueba libre, para que la consola siempre tenga
    una que elegir. Se abre ya activa, sin pasar por la aprobación ni avisar al artista: la obra es de prueba y sus
    pujas solo se aceptan dentro de una sesión del piloto. Devuelve `None` si no hay ninguna obra libre."""
    from apps.artworks.models import Artwork
    from apps.auctions.models import Auction

    # `of=self`: en PostgreSQL, FOR UPDATE no puede bloquear el lado opcional del LEFT JOIN de `auction__isnull`
    obra = obras_para_subasta(excepto).select_related("artist__user").select_for_update(of=("self",)).first()
    if obra is None:
        return None
    ahora = timezone.now()
    subasta = Auction.objects.create(
        artwork=obra,
        seller=obra.artist.user,
        base_price=obra.price,
        current_price=obra.price,
        starts_at=ahora,
        ends_at=ahora + timedelta(days=DIAS_SUBASTA_DE_PRUEBA),
        status=Auction.Status.ACTIVA,
    )
    obra.status = Artwork.Status.EN_SUBASTA
    obra.save(update_fields=["status", "updated_at"])
    return subasta


def opciones() -> dict:
    """Lo que la consola ofrece al crear la sesión, con sus valores por defecto.

    El género y la ciudad por defecto son la pareja con más músicos activos; la obra, la primera de prueba, y la
    subasta, la de prueba activa que dura más."""
    from apps.musicians.models import MusicGenre, MusicianProfile

    parejas = (
        MusicianProfile.objects.filter(is_active=True, genres__isnull=False)
        .values("genres__name", "city")
        .annotate(n=Count("id"))
        .order_by("-n", "genres__name", "city")
    )
    pareja = parejas.first()
    subastas = list(subastas_de_prueba()[:20])
    obras = list(obras_de_prueba()[:50])
    ciudades = MusicianProfile.objects.filter(is_active=True).values_list("city", flat=True)
    return {
        "defaults": {
            "genre": pareja["genres__name"] if pareja else "",
            "city": pareja["city"] if pareja else "",
            "artwork": str(obras[0].id) if obras else None,
            "auction": str(subastas[0].id) if subastas else None,
        },
        "genres": list(MusicGenre.objects.order_by("name").values_list("name", flat=True)),
        "cities": sorted({c.strip() for c in ciudades if c.strip()}),
        "auctions": [{"id": str(s.id), "title": s.artwork.title} for s in subastas],
        "artworks": [{"id": str(o.id), "title": o.title, "price": format_price(o.price)} for o in obras],
    }


def validar(*, artwork, auction, compra: bool) -> dict:
    """Los errores de la obra y la subasta elegidas, por campo. Quien compra (T5) tiene que llevar una obra de prueba."""
    errores = {}
    if auction is not None:
        if not subastas_activas().filter(pk=auction.pk).exists():
            errores["auction"] = SUBASTA_NO_ACTIVA
        elif not auction.artwork.is_pilot_test:
            errores["auction"] = SUBASTA_NO_DE_PRUEBA
    if artwork is not None and not obras_de_prueba().filter(pk=artwork.pk).exists():
        errores["artwork"] = OBRA_NO_DE_PRUEBA
    elif artwork is None and compra:
        errores["artwork"] = OBRA_REQUERIDA
    return errores


def poner_a_la_venta(artwork) -> None:
    """La obra de prueba vuelve a estar a la venta para la sesión nueva: si la compró o la dejó reservada otro
    participante, se cancelan sus órdenes por pagar. Lanza `ValueError` si alguna ya tiene un pago en curso."""
    from apps.artworks.models import Artwork
    from services.marketplace_service import MarketplaceService
    from utils.exceptions import PaymentInProgressError

    obra = Artwork.objects.select_for_update().get(pk=artwork.pk)
    if obra.status == Artwork.Status.DISPONIBLE:
        return
    try:
        MarketplaceService.cancel_pending_orders_for_artwork(obra)
    except PaymentInProgressError as exc:
        raise ValueError(OBRA_CON_PAGO) from exc
    obra.status = Artwork.Status.DISPONIBLE
    obra.save(update_fields=["status", "updated_at"])


def avisos(session) -> list[str]:
    """Lo que la consola avisa de una sesión: su subasta u obra dejó de servir, o le falta alguna."""
    from apps.artworks.models import Artwork

    tareas = {t.task: t for t in session.tasks.all()}
    lista = []
    t5 = tareas.get("T5")
    if t5 is not None:
        if session.artwork is None:
            lista.append(SIN_OBRA)
        elif t5.finished_at is None and t5.gave_up_at is None and (
            session.artwork.status != Artwork.Status.DISPONIBLE or not session.artwork.is_pilot_test
        ):
            lista.append(OBRA_NO_A_LA_VENTA.format(session.artwork.title))
    if "T6" in tareas:
        if session.auction is None:
            lista.append(SIN_SUBASTA)
        elif not subastas_de_prueba().filter(pk=session.auction_id).exists():
            lista.append(SUBASTA_VENCIDA.format(session.auction.artwork.title))
    return lista


def _dato(etiqueta: str, valor: str) -> dict:
    return {"label": etiqueta, "value": valor}


def _enlace(etiqueta: str, nombre: str) -> dict:
    return {"label": etiqueta, "url": _material(nombre)}


def para_tarea(session, tarea: str) -> dict | None:
    """«Datos para esta tarea»: pares etiqueta y valor, notas, el recuadro del pago de prueba, enlaces al material de
    ejemplo y `page`, una pantalla de la plataforma (la obra de la T5) con la misma ruta en la web y en la app. `None`
    si la tarea no necesita datos (T1 y T2)."""
    from apps.pilot.models import PilotSession

    en_app = session.client == PilotSession.Client.APP
    datos = {"items": [], "notes": [], "payment": None, "links": [], "page": None}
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
            datos["items"].append(_dato("Obra", session.artwork.title))
            datos["items"].append(_dato("Entrega", ENTREGA_DE_PRUEBA))
            datos["page"] = {"label": "Ver la obra", "path": f"/artworks/{session.artwork_id}"}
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
