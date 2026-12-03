"""
Contacto público de quien organiza un evento (#512).

- El gestor cultural publica el contacto y los enlaces de su cuenta solo si encendió «Mostrar mi contacto y mis
  enlaces en público» (`show_public_contact`, apagado por defecto: Ley 1581 de 2012).
- El artista usa los de su perfil artístico (público) y, si es músico, los de su perfil musical (activo): ya se ven
  en esas páginas. Lo que su perfil no tenga lo completa la cuenta, también solo con el interruptor encendido.
- El comprador y el administrador no se publican nunca.
"""
from apps.users.models import User

ACCOUNT_LINKS = ("website_url", "instagram_url", "facebook_url", "tiktok_url", "youtube_url")
PUBLIC_FIELDS = (*ACCOUNT_LINKS, "phone")
PUBLISHING_ROLES = (User.Role.GESTOR_CULTURAL, User.Role.ARTISTA)
# Lo que la agenda pública muestra del organizador: si cambia, se invalida (MeAPIView)
ORGANIZER_FIELDS = frozenset({"first_name", "last_name", *PUBLIC_FIELDS, "show_public_contact"})


def _related(user: User, name: str):
    try:
        return getattr(user, name)
    except AttributeError:  # el OneToOne inverso lanza RelatedObjectDoesNotExist (subclase de AttributeError)
        return None


def public_contact(user: User) -> dict | None:
    """Enlaces y teléfono que se pueden mostrar del organizador; None si no hay nada que publicar."""
    if user.role not in PUBLISHING_ROLES:
        return None
    contact = {field: "" for field in PUBLIC_FIELDS}
    if user.show_public_contact:
        contact.update({field: getattr(user, field) for field in PUBLIC_FIELDS})
    musician = _related(user, "musician_profile")
    if user.role == User.Role.ARTISTA and musician is not None and musician.is_active:
        _prefer(contact, website_url=musician.website_url, youtube_url=musician.youtube_url, phone=musician.phone)
    artist = _related(user, "artistprofile")
    if user.role == User.Role.ARTISTA and artist is not None and artist.is_public:
        _prefer(
            contact,
            website_url=artist.website_url,
            instagram_url=artist.instagram_url,
            facebook_url=artist.facebook_url,
            tiktok_url=artist.tiktok_url,
            phone=artist.contact_phone,
        )
    return contact if any(contact.values()) else None


def _prefer(contact: dict, **profile_values) -> None:
    """Lo que el perfil tiene manda sobre la cuenta (no se duplica)."""
    for field, value in profile_values.items():
        if value:
            contact[field] = value
