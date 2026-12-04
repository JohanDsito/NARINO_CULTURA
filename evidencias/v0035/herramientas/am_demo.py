# V-0035, B2: un artista con perfil musical (AM) de demostración, solo en la base local de la auditoría
from apps.artists.models import ArtistProfile
from apps.musicians.models import MusicianProfile
from apps.users.models import User

u, creado = User.objects.get_or_create(email="musico@demo.test", defaults={"role": "ARTISTA", "first_name": "Mara", "last_name": "Andina", "is_verified": True})
if creado:
    u.set_password("Demo1234!")
    u.save()
ArtistProfile.objects.get_or_create(user=u, defaults={"slug": "mara-andina", "artistic_name": "Mara Andina",
                                                      "discipline": "Música", "city": "Pasto", "is_public": True})
MusicianProfile.objects.get_or_create(user=u, defaults={"slug": "mara-andina-m", "artistic_name": "Mara Andina",
                                                        "city": "Pasto", "aggregation_type": "SOLISTA", "is_active": True,
                                                        "spotify_url": "https://open.spotify.com/artist/demo"})
print("AM listo")
