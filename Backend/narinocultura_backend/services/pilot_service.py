"""Evidencia de la prueba piloto (objetivo específico 4, Apéndice C).

Para la cuenta de un participante, revisa en la base de datos si se cumplió el criterio de éxito de cada tarea T1 a T7
(Tabla 38) y a qué hora. La consola de monitoreo del observador lo muestra junto a su cronómetro, así el resultado no
depende solo de lo que se alcanzó a ver.

Solo cuenta lo que pasó desde `since` (el inicio de la sesión), para no confundir la sesión con actividad anterior de
la misma cuenta. La búsqueda de músicos de la T4 no deja registro en la base: la confirma el observador."""
from __future__ import annotations

from django.contrib.auth import get_user_model

from utils.money import format_price

TAREAS = ("T1", "T2", "T3", "T4", "T5", "T6", "T7", "T8", "T9")
# Las redes de la cuenta que cuentan para la T8 (#515)
REDES = ("website_url", "instagram_url", "facebook_url", "tiktok_url", "youtube_url")


def _iso(moment):
    return moment.isoformat() if moment else None


def _tarea(ok: bool, at=None, detail: str = "") -> dict:
    return {"ok": bool(ok), "at": _iso(at), "detail": detail}


def _desde(queryset, since, campo="created_at"):
    return queryset.filter(**{f"{campo}__gte": since}) if since else queryset


class PilotService:
    @staticmethod
    def evidence_for(*, email: str, since=None) -> dict:
        """Criterio de éxito de cada tarea para la cuenta con ese correo. Si la cuenta no existe, `found` es False."""
        user = get_user_model().objects.filter(email__iexact=email.strip()).first()
        if user is None:
            return {"found": False, "tasks": {t: _tarea(False, detail="No hay una cuenta con ese correo.") for t in TAREAS}}
        return {
            "found": True,
            "tasks": {
                "T1": PilotService._t1(user),
                "T2": PilotService._t2(user, since),
                "T3": PilotService._t3(user, since),
                "T4": PilotService._t4(user, since),
                "T5": PilotService._t5(user, since),
                "T6": PilotService._t6(user, since),
                "T7": PilotService._t7(user, since),
                "T8": PilotService._t8(user, since),
                "T9": PilotService._t9(user, since),
            },
        }

    @staticmethod
    def task_evidence(task: str, user, since=None) -> dict:
        """El criterio de una sola tarea (T1 a T9), como en `evidence_for`. Lo usa la prueba guiada al comprobar la
        tarea en curso."""
        if task == "T1":
            return PilotService._t1(user)
        return getattr(PilotService, f"_{task.lower()}")(user, since)

    @staticmethod
    def _t1(user):
        """Cuenta verificada y sesión iniciada."""
        from apps.users.models import EmailVerification

        verificacion = EmailVerification.objects.filter(user=user, used=True).order_by("-updated_at").first()
        verificada_at = verificacion.updated_at if verificacion else None
        if not user.is_verified:
            return _tarea(False, detail="La cuenta todavía no está verificada.")
        if user.last_login is None:
            return _tarea(False, verificada_at, "Verificada, pero todavía no inicia sesión.")
        return _tarea(True, user.last_login, "Cuenta verificada y sesión iniciada.")

    @staticmethod
    def _t2(user, since):
        """El perfil artístico se guardó con nombre artístico y algo de quién es (descripción o disciplina)."""
        from apps.artists.models import ArtistProfile

        perfil = _desde(ArtistProfile.objects.filter(user=user), since, "updated_at").first()
        if perfil is None:
            return _tarea(False, detail="No hay perfil artístico guardado en la sesión.")
        completo = bool(perfil.artistic_name.strip()) and bool(perfil.bio.strip() or perfil.discipline.strip())
        if not completo:
            return _tarea(False, perfil.updated_at, "El perfil existe, pero falta la descripción o la disciplina.")
        return _tarea(True, perfil.updated_at, f"Perfil «{perfil.artistic_name}» guardado.")

    @staticmethod
    def _t3(user, since):
        """Una obra con imagen enviada a moderación; aparte, si usó la mejora con IA."""
        from apps.artworks.models import Artwork

        obra = _desde(Artwork.objects.filter(artist__user=user), since).order_by("-created_at").first()
        if obra is None:
            return _tarea(False, detail="No publicó ninguna obra en la sesión.")
        con_imagen = bool(obra.main_image) or obra.images.exists()
        ia = "usó la mejora con IA" if obra.ai_description.strip() else "sin la mejora con IA"
        if not con_imagen:
            return _tarea(False, obra.created_at, f"«{obra.title}» se publicó sin imagen; {ia}.")
        return _tarea(True, obra.created_at, f"«{obra.title}» enviada a moderación ({obra.get_status_display()}); {ia}.")

    @staticmethod
    def _t4(user, since):
        """Sigue a un artista. La búsqueda de músicos no queda guardada: la confirma el observador."""
        from apps.artists.models import Follow

        seguimiento = _desde(Follow.objects.filter(follower=user), since).select_related("artist").order_by(
            "-created_at"
        ).first()
        if seguimiento is None:
            return _tarea(False, detail="No siguió a ningún artista en la sesión. La búsqueda la confirma el observador.")
        return _tarea(
            True,
            seguimiento.created_at,
            f"Sigue a «{seguimiento.artist.artistic_name}». La búsqueda de músicos la confirma el observador.",
        )

    @staticmethod
    def _t5(user, since):
        """La orden queda pagada (pago de prueba)."""
        from apps.marketplace.models import Order
        from apps.payments.models import Transaction

        orden = _desde(Order.objects.filter(buyer=user), since).order_by("-created_at").first()
        if orden is None:
            return _tarea(False, detail="No creó ninguna orden en la sesión.")
        referencia = str(orden.id)[:8].upper()
        if orden.status != Order.Status.PAGADO:
            return _tarea(False, orden.created_at, f"Orden {referencia} creada, en estado {orden.get_status_display()}.")
        pago = orden.transactions.filter(status=Transaction.Status.APROBADO).order_by("-updated_at").first()
        medio = f" con {pago.payment_method}" if pago and pago.payment_method else ""
        return _tarea(True, pago.updated_at if pago else orden.updated_at, f"Orden {referencia} pagada{medio}.")

    @staticmethod
    def _t6(user, since):
        """La puja queda como la oferta más alta."""
        from apps.auctions.models import Bid

        puja = _desde(Bid.objects.filter(bidder=user), since).select_related("auction").order_by("-created_at").first()
        if puja is None:
            return _tarea(False, detail="No pujó en la sesión.")
        if puja.auction.highest_bidder_id != user.id:
            return _tarea(False, puja.created_at, f"Pujó {format_price(puja.amount)}, pero ya no es la oferta más alta.")
        return _tarea(True, puja.created_at, f"Su puja de {format_price(puja.amount)} es la oferta más alta.")

    @staticmethod
    def _t7(user, since):
        """Un evento con su afiche enviado a revisión."""
        from apps.events.models import Event

        evento = _desde(Event.objects.filter(organizer=user), since).order_by("-created_at").first()
        if evento is None:
            return _tarea(False, detail="No creó ningún evento en la sesión.")
        con_afiche = bool(evento.flyer) or bool(evento.image_url)
        estado = "publicado" if evento.is_published else "enviado a revisión"
        if not con_afiche:
            return _tarea(False, evento.created_at, f"«{evento.title}» {estado}, sin afiche.")
        return _tarea(True, evento.created_at, f"«{evento.title}» {estado}, con su afiche.")

    @staticmethod
    def _t8(user, since):
        """Al menos una red o la página web en la cuenta, publicadas, y guardadas desde el inicio de la tarea."""
        redes = [campo for campo in REDES if getattr(user, campo)]
        if not redes:
            return _tarea(False, detail="La cuenta no tiene redes ni página web.")
        if since and user.updated_at < since:
            return _tarea(False, detail="La cuenta no cambió desde el inicio de la tarea.")
        if not user.show_public_contact:
            return _tarea(False, user.updated_at, f"Agregó {len(redes)} enlace(s), pero no los dejó visibles.")
        return _tarea(True, user.updated_at, f"{len(redes)} enlace(s) visibles para el público.")

    @staticmethod
    def _t9(user, since):
        """Datos de pago del perfil de artista, creados o actualizados desde el inicio de la tarea."""
        from apps.artists.models import PayoutAccount

        cuenta = _desde(PayoutAccount.objects.filter(artist__user=user), since, "updated_at").first()
        if cuenta is None:
            return _tarea(False, detail="No registró datos de pago en la sesión.")
        return _tarea(True, cuenta.updated_at, f"Datos de pago guardados ({cuenta.get_method_display()}).")
