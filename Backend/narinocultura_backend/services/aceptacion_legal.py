"""La aceptación de los Términos y condiciones y de la Política de privacidad (V-0037, parte G).

La cuenta guarda la versión de cada uno que aceptó y cuándo. Son dos aceptaciones aparte: la autorización de datos de
la Ley 1581 tiene que ser expresa. Si una de las dos no es la vigente, la cuenta puede navegar, pero no comprar, pujar,
publicar una obra, abrir una subasta ni dar un paso del envío: la API responde 400 con `code: legal_pending` y los
clientes llevan a la pantalla «Actualizamos los términos y la política»."""
from __future__ import annotations

from django.conf import settings
from django.utils import timezone
from rest_framework import status
from rest_framework.exceptions import APIException

# Lo leen las apps anteriores a G, que no conocen el código y muestran el texto tal cual: tiene que decir qué hacer. La
# web y la app nuevas no lo muestran: abren su pantalla para aceptar.
POR_ACEPTAR = (
    "Actualizamos los Términos y condiciones y la Política de privacidad. Acéptalos para continuar: si no ves cómo, "
    "entra en la web o actualiza la app."
)


class AceptacionPendiente(APIException):
    status_code = status.HTTP_400_BAD_REQUEST
    default_code = "legal_pending"

    def __init__(self):
        super().__init__({"detail": POR_ACEPTAR, "code": self.default_code})


def pendiente(user) -> bool:
    """`True` si la cuenta no tiene aceptadas las versiones vigentes de los dos documentos."""
    return (
        user.privacy_policy_version != settings.PRIVACY_POLICY_VERSION
        or user.terms_version != settings.TERMS_VERSION
    )


def exigir(user) -> None:
    """Lanza AceptacionPendiente (400) si la cuenta debe aceptar las versiones vigentes antes de seguir."""
    if pendiente(user):
        raise AceptacionPendiente()


def campos(*, privacidad: bool, terminos: bool) -> dict:
    """Los campos de la cuenta que registran lo aceptado: la versión vigente y la fecha."""
    ahora = timezone.now()
    valores = {}
    if privacidad:
        valores |= {"privacy_policy_version": settings.PRIVACY_POLICY_VERSION, "privacy_accepted_at": ahora}
    if terminos:
        valores |= {"terms_version": settings.TERMS_VERSION, "terms_accepted_at": ahora}
    return valores


def aceptar(user, *, privacidad: bool = True, terminos: bool = True) -> None:
    """Guarda en la cuenta la versión vigente y la fecha de lo que se aceptó (por defecto, los dos)."""
    valores = campos(privacidad=privacidad, terminos=terminos)
    for campo, valor in valores.items():
        setattr(user, campo, valor)
    user.save(update_fields=list(valores))
