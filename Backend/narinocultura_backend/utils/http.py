import ipaddress

from rest_framework.throttling import BaseThrottle


def _ip_valida(valor: str) -> str:
    try:
        return str(ipaddress.ip_address((valor or "").strip()))
    except ValueError:
        return ""


def client_ip(request) -> str:
    """IP del cliente, con la misma regla que los límites de peticiones de DRF (NUM_PROXIES en producción): detrás del
    proxy de Railway cuenta la IP que agregó el proxy, no lo que el cliente ponga al inicio de X-Forwarded-For. Solo
    devuelve una IP válida; si la cabecera trae otra cosa, usa REMOTE_ADDR, y si tampoco es válida, una cadena vacía."""
    return _ip_valida(BaseThrottle().get_ident(request)) or _ip_valida(request.META.get("REMOTE_ADDR", ""))
