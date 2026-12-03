"""#518: el comprador y el administrador no publican enlaces, así que no los guardan. Se borran los que ya tenían."""

from django.db import migrations

ENLACES = ("website_url", "instagram_url", "facebook_url", "tiktok_url", "youtube_url")
QUE_PUBLICAN = ("GESTOR_CULTURAL", "ARTISTA")


def borrar_enlaces(apps, schema_editor):
    User = apps.get_model("users", "User")
    User.objects.exclude(role__in=QUE_PUBLICAN).update(**dict.fromkeys(ENLACES, ""), show_public_contact=False)


class Migration(migrations.Migration):
    dependencies = [
        ("users", "0007_bloqueo_de_pujas_por_subastas_sin_pagar"),
    ]

    operations = [
        # Sin reversa: lo borrado no se recupera, y volver atrás no necesita esos datos
        migrations.RunPython(borrar_enlaces, migrations.RunPython.noop),
    ]
