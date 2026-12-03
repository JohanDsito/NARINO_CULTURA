"""V-0035: el teléfono y los enlaces viven en la cuenta, y se publican solo con «Mostrar mi contacto y mis enlaces en
público».

- Pasa a la cuenta lo que estaba en el perfil artístico y en el musical: el teléfono y los enlaces (web, Instagram,
  Facebook, TikTok y YouTube). Manda lo que ya tenía la cuenta. Si estaba vacía, se toma el perfil artístico y luego
  el musical.
- Los usuarios de Instagram y TikTok del músico (`@usuario`) se convierten en la URL de su perfil.
- Cuando hay valores distintos, la salida de la migración lo deja escrito: el usuario y el campo, sin el dato
  personal. Lo descartado sigue en la columna anterior del perfil, que no se borra en esta versión.
- El interruptor no se toca. Quien lo encendió ya autorizó publicar con él; quien nunca lo hizo queda apagado.
- A quien tenía teléfono, enlaces o correo de contacto visibles en su perfil público le llega un aviso en la bandeja,
  porque desde ahora no se ven hasta que encienda el interruptor.
"""

import re

from django.db import migrations

QUE_PUBLICAN = ("GESTOR_CULTURAL", "ARTISTA")
ENLACES = ("website_url", "instagram_url", "facebook_url", "tiktok_url", "youtube_url")
USUARIO_INSTAGRAM = re.compile(r"[A-Za-z0-9._]{1,30}")
USUARIO_TIKTOK = re.compile(r"[A-Za-z0-9._]{1,24}")

AVISO_TITULO = "Tu contacto en tu perfil público"
AVISO = (
    "Ahora tú decides si tu teléfono y tus enlaces se ven en tu perfil público: actívalo en Editar perfil."
)
AVISO_CORREO = (
    "Ya no se muestra tu correo de contacto en tu perfil público. Ahora tú decides si tu teléfono y tus enlaces se "
    "ven: actívalo en Editar perfil."
)


def _url_de_usuario(valor, patron, base):
    """`@usuario` o `usuario` → la URL de su perfil; una URL se deja igual; lo demás no se puede convertir."""
    valor = (valor or "").strip()
    if valor.startswith(("http://", "https://")):
        return valor
    usuario = valor.lstrip("@")
    return f"{base}{usuario}" if patron.fullmatch(usuario) else ""


def _de(perfil, campo):
    return (getattr(perfil, campo) or "") if perfil is not None else ""


def _candidatos(artista, musico):
    """Por campo, los valores de los perfiles en orden: primero el artístico, luego el musical."""
    instagram = _url_de_usuario(_de(musico, "instagram_handle"), USUARIO_INSTAGRAM, "https://www.instagram.com/")
    tiktok = _url_de_usuario(_de(musico, "tiktok_handle"), USUARIO_TIKTOK, "https://www.tiktok.com/@")
    return {
        "phone": [("perfil artístico", _de(artista, "contact_phone")), ("perfil musical", _de(musico, "phone"))],
        "website_url": [("perfil artístico", _de(artista, "website_url")), ("perfil musical", _de(musico, "website_url"))],
        "instagram_url": [("perfil artístico", _de(artista, "instagram_url")), ("perfil musical", instagram)],
        "facebook_url": [("perfil artístico", _de(artista, "facebook_url"))],
        "tiktok_url": [("perfil artístico", _de(artista, "tiktok_url")), ("perfil musical", tiktok)],
        "youtube_url": [("perfil musical", _de(musico, "youtube_url"))],
    }


def _publicaba(artista, musico):
    """(teléfono o enlaces visibles, correo visible) en el perfil público, antes de esta versión."""
    datos, correo = False, False
    if artista is not None and artista.is_public:
        datos = any(getattr(artista, campo) for campo in ("contact_phone", "website_url", "instagram_url",
                                                            "facebook_url", "tiktok_url"))
        correo = bool(artista.contact_email)
    if musico is not None and musico.is_active:
        datos = datos or any(getattr(musico, campo) for campo in ("phone", "website_url", "youtube_url",
                                                                   "instagram_handle", "tiktok_handle"))
        correo = correo or bool(musico.contact_email or musico.booking_email)
    return datos, correo


def pasar_a_la_cuenta(apps, schema_editor):
    User = apps.get_model("users", "User")
    ArtistProfile = apps.get_model("artists", "ArtistProfile")
    MusicianProfile = apps.get_model("musicians", "MusicianProfile")
    Notification = apps.get_model("notifications", "Notification")

    artistas = {p.user_id: p for p in ArtistProfile.objects.all()}
    musicos = {p.user_id: p for p in MusicianProfile.objects.all()}
    for user in User.objects.filter(pk__in={*artistas, *musicos}).order_by("pk"):
        artista, musico = artistas.get(user.pk), musicos.get(user.pk)
        cambios = []
        for campo, candidatos in _candidatos(artista, musico).items():
            valores = [(origen, valor.strip()) for origen, valor in candidatos if valor.strip()]
            if not valores:
                continue
            if campo != "phone" and user.role not in QUE_PUBLICAN:
                # #518: quien no publica no guarda enlaces. El dato sigue en la columna del perfil
                print(f"V-0035 contacto: usuario {user.pk}: {campo} no se pasa a la cuenta (su rol no publica)")
                continue
            actual = (getattr(user, campo) or "").strip()
            if not actual:
                actual = valores[0][1]
                setattr(user, campo, actual)
                cambios.append(campo)
            for origen, valor in valores:
                if valor != actual:
                    print(f"V-0035 contacto: usuario {user.pk}: {campo} distinto en el {origen}; "
                          "queda el de la cuenta y el otro sigue en la columna anterior")
        if cambios:
            user.save(update_fields=cambios)

        datos, correo = _publicaba(artista, musico)
        if correo or (datos and not user.show_public_contact):
            Notification.objects.create(
                recipient=user,
                notification_type="CONTACTO_PUBLICO",
                title=AVISO_TITULO,
                body=AVISO_CORREO if correo else AVISO,
                data={"url": "/profile"},
            )


class Migration(migrations.Migration):
    dependencies = [
        ("users", "0008_sin_enlaces_para_roles_que_no_publican"),
        ("artists", "0007_datos_de_pago"),
        ("musicians", "0004_seguir_a_la_misma_persona"),
        ("notifications", "0005_dispositivos_push"),
    ]

    operations = [
        # Sin reversa: lo pasado a la cuenta se queda; los perfiles conservan sus columnas en esta versión
        migrations.RunPython(pasar_a_la_cuenta, migrations.RunPython.noop),
    ]
