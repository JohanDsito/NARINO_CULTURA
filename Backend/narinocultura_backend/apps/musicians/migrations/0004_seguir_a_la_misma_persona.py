"""V-0032: quien sigue el perfil de artista o el de músico de una persona queda siguiendo los dos.

Desde este cambio, seguir uno sigue al otro (services/follow_service.py). Aquí se completan los que estaban a medias, y
los contadores de esos perfiles quedan con el número real de seguidores.
"""

from django.db import migrations


def completar(apps, schema_editor):
    ArtistProfile = apps.get_model("artists", "ArtistProfile")
    Follow = apps.get_model("artists", "Follow")
    MusicianProfile = apps.get_model("musicians", "MusicianProfile")
    MusicianFollower = apps.get_model("musicians", "MusicianFollower")

    for musico in MusicianProfile.objects.filter(is_active=True):
        artista = ArtistProfile.objects.filter(user_id=musico.user_id, is_public=True).first()
        if artista is None:
            continue
        del_artista = set(Follow.objects.filter(artist=artista).values_list("follower_id", flat=True))
        del_musico = set(MusicianFollower.objects.filter(musician=musico).values_list("user_id", flat=True))
        todos = (del_artista | del_musico) - {musico.user_id}
        Follow.objects.bulk_create(
            [Follow(follower_id=u, artist=artista) for u in todos - del_artista], ignore_conflicts=True
        )
        MusicianFollower.objects.bulk_create(
            [MusicianFollower(user_id=u, musician=musico) for u in todos - del_musico], ignore_conflicts=True
        )
        ArtistProfile.objects.filter(pk=artista.pk).update(
            followers_count=Follow.objects.filter(artist=artista).count()
        )
        MusicianProfile.objects.filter(pk=musico.pk).update(
            followers_count=MusicianFollower.objects.filter(musician=musico).count()
        )


class Migration(migrations.Migration):
    dependencies = [
        ("musicians", "0003_rutas_de_archivo_unicas"),
        ("artists", "0007_datos_de_pago"),
    ]

    operations = [
        # Sin reversa: no se sabe cuáles de los seguimientos estaban antes
        migrations.RunPython(completar, migrations.RunPython.noop),
    ]
