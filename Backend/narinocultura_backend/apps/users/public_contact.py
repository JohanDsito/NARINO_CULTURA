"""
Contacto público de una persona: el teléfono y los enlaces de su cuenta (#512, V-0035).

- Viven solo en la cuenta. El perfil artístico y el musical ya no los repiten; lo que tenían pasó a la cuenta en
  `users.0009_contacto_en_la_cuenta`.
- Se publican solo si la persona encendió «Mostrar mi contacto y mis enlaces en público» (`show_public_contact`,
  apagado por defecto: Ley 1581 de 2012).
- Aplica igual en el perfil de artista, en el de músico y en el organizador de un evento.
- Solo publican el artista y el gestor cultural. El comprador y el administrador nunca, ni guardan enlaces (#518).
- No se publica ningún correo (V-0035, decisión de Valery).
"""
from apps.users.models import User

ACCOUNT_LINKS = User.ACCOUNT_LINKS
PUBLIC_FIELDS = (*ACCOUNT_LINKS, "phone")
# Lo que los perfiles y la agenda pública muestran de la persona: si cambia, se invalida (MeAPIView)
ORGANIZER_FIELDS = frozenset({"first_name", "last_name", *PUBLIC_FIELDS, "show_public_contact"})


def public_contact(user: User) -> dict | None:
    """El teléfono y los enlaces que la persona autorizó publicar; None si no autorizó o no hay nada."""
    if not (user.publishes_contact and user.show_public_contact):
        return None
    contact = {field: getattr(user, field) for field in PUBLIC_FIELDS}
    return contact if any(contact.values()) else None
