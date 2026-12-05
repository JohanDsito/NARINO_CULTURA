"""Notificaciones push al celular con Firebase Cloud Messaging (API HTTP v1).

La llave es la cuenta de servicio del proyecto de Firebase, en la variable de entorno ``FIREBASE_CREDENTIALS_JSON``
(el contenido del .json). Sin ella el push queda apagado: los avisos siguen llegando a la bandeja y por correo."""

from __future__ import annotations

import json
import logging
from functools import lru_cache
from uuid import UUID

from django.conf import settings

logger = logging.getLogger("services.push")

FCM_SCOPE = "https://www.googleapis.com/auth/firebase.messaging"
# Canal de Android con que la app muestra los avisos (se crea en la app con este mismo id)
ANDROID_CHANNEL = "avisos"


@lru_cache(maxsize=1)
def _session():
    """La sesión autorizada con la cuenta de servicio y el id del proyecto, o ``None`` si no hay llave válida."""
    raw = (settings.FIREBASE_CREDENTIALS_JSON or "").strip()
    if not raw:
        return None
    from google.auth.transport.requests import AuthorizedSession
    from google.oauth2 import service_account

    try:
        info = json.loads(raw)
        project_id = info["project_id"]
        credentials = service_account.Credentials.from_service_account_info(info, scopes=[FCM_SCOPE])
    except (ValueError, KeyError, TypeError) as exc:
        # No se registra el contenido: es una llave privada
        logger.error(
            "FIREBASE_CREDENTIALS_JSON no es una cuenta de servicio válida (%s): push apagado", type(exc).__name__
        )
        return None
    return AuthorizedSession(credentials), project_id


def _como_texto(valor) -> str:
    """Un valor de `data` como texto para FCM. Un UUID va tal cual; lo demás, en JSON. Lo que JSON no conoce
    (Decimal, fechas) va como texto en vez de hacer fallar el envío de todo el aviso."""
    if isinstance(valor, str):
        return valor
    if isinstance(valor, UUID):
        return str(valor)
    return json.dumps(valor, default=str)


class PushService:
    @staticmethod
    def enabled() -> bool:
        return _session() is not None

    @staticmethod
    def send_to_user(user_id, title: str, body: str, data: dict) -> int:
        """Envía el aviso a cada celular de la persona. Devuelve a cuántos llegó; borra los que ya no existen."""
        from apps.notifications.models import PushDevice

        sesion = _session()
        if sesion is None:
            return 0
        session, project_id = sesion
        url = f"https://fcm.googleapis.com/v1/projects/{project_id}/messages:send"
        # FCM solo acepta textos en `data`: lo que no es texto va en JSON (no con el repr de Python)
        datos = {str(k): _como_texto(v) for k, v in data.items() if v is not None}
        enviados = 0
        for device in PushDevice.objects.filter(user_id=user_id):
            mensaje = {
                "message": {
                    "fid": device.fid,
                    "notification": {"title": title, "body": body},
                    "data": datos,
                    "android": {"priority": "high", "notification": {"channel_id": ANDROID_CHANNEL}},
                }
            }
            try:
                response = session.post(url, json=mensaje, timeout=10)
            except Exception:
                logger.exception("FCM no respondió al enviar a un celular de %s", user_id)
                continue
            if response.status_code == 200:
                enviados += 1
                continue
            if PushService._registro_invalido(response):
                device.delete()
            else:
                logger.error("FCM rechazó el envío (%s): %s", response.status_code, response.text[:300])
        return enviados

    @staticmethod
    def _registro_invalido(response) -> bool:
        """El celular ya no existe para FCM (app desinstalada o registro vencido o mal formado). Un mensaje mal armado
        también da INVALID_ARGUMENT, pero sin nombrar el registro: ese no borra el celular."""
        try:
            error = response.json().get("error", {})
        except ValueError:
            return False
        codigos = {error.get("status")} | {d.get("errorCode") for d in error.get("details", [])}
        if codigos & {"UNREGISTERED", "NOT_FOUND"}:
            return True
        mensaje = (error.get("message") or "").lower()
        return "INVALID_ARGUMENT" in codigos and any(p in mensaje for p in ("registration", "installation", "fid"))
