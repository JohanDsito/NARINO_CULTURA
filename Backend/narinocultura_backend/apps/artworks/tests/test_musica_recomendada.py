"""V-0033 (#526): «Música recomendada para ti», el campo `music` de las recomendaciones (RF31)."""
from datetime import timedelta

from django.db import connection
from django.test.utils import CaptureQueriesContext
from django.utils import timezone
from rest_framework.test import APITestCase

from apps.musicians.models import MusicalWork, MusicianFollower, MusicianProfile
from services.recommendations import MUSIC_LIMIT
from tests.factories import MusicalWorkFactory, MusicGenreFactory, MusicianProfileFactory, UserFactory

URL = "/api/v1/artworks/recommendations/"


def viejo(tema, **extra):
    MusicalWork.objects.filter(pk=tema.pk).update(created_at=timezone.now() - timedelta(days=30), **extra)
    return tema


class SinSesionTests(APITestCase):
    def test_lo_nuevo_y_despues_lo_de_los_musicos_mas_seguidos_solo_de_perfiles_activos(self):
        famoso = MusicianProfileFactory(artistic_name="Los Andinos")
        MusicianProfile.objects.filter(pk=famoso.pk).update(followers_count=50)
        del_famoso = viejo(MusicalWorkFactory(musician=famoso))
        de_otro = viejo(MusicalWorkFactory())
        nuevo = MusicalWorkFactory()
        MusicalWorkFactory(musician=MusicianProfileFactory(is_active=False))

        musica = self.client.get(URL).data["music"]
        self.assertEqual(
            [(m["id"], m["recommendation_reason"]) for m in musica],
            [(str(nuevo.id), "NEW"), (str(del_famoso.id), "MOST_FOLLOWED"), (str(de_otro.id), "MOST_FOLLOWED")],
        )
        tarjeta = musica[1]
        self.assertEqual(tarjeta["musician"]["slug"], famoso.slug)
        self.assertEqual(tarjeta["musician"]["artistic_name"], "Los Andinos")
        self.assertEqual((tarjeta["musician"]["followers_count"], tarjeta["musician"]["is_following"]), (50, False))
        self.assertEqual(tarjeta["youtube_url"], "https://youtube.com/watch?v=test")

    def test_los_generos_consultados_van_primero(self):
        salsa = MusicGenreFactory(name="Salsa")
        salsero = MusicianProfileFactory()
        salsero.genres.add(salsa)
        tema = viejo(MusicalWorkFactory(musician=salsero))
        MusicalWorkFactory()
        musica = self.client.get(URL, {"genres": f"{salsa.id}"}).data["music"]
        self.assertEqual((musica[0]["id"], musica[0]["recommendation_reason"]), (str(tema.id), "GENRE"))
        self.assertEqual(musica[0]["musician"]["genres"], ["Salsa"])

    def test_como_mucho_ocho_sin_repetir(self):
        for _ in range(MUSIC_LIMIT + 3):
            MusicalWorkFactory()
        ids = [m["id"] for m in self.client.get(URL).data["music"]]
        self.assertEqual(len(ids), MUSIC_LIMIT)
        self.assertEqual(len(set(ids)), MUSIC_LIMIT)


class ConSesionTests(APITestCase):
    def setUp(self):
        self.yo = UserFactory()
        self.client.force_authenticate(self.yo)

    def test_primero_los_que_sigue_despues_sus_generos_y_nunca_la_propia(self):
        rock = MusicGenreFactory(name="Rock")
        seguido = MusicianProfileFactory()
        seguido.genres.add(rock)
        MusicianFollower.objects.create(user=self.yo, musician=seguido)
        del_seguido = viejo(MusicalWorkFactory(musician=seguido))
        afin = MusicianProfileFactory()
        afin.genres.add(rock)
        del_genero = viejo(MusicalWorkFactory(musician=afin), views_count=3)
        nuevo = MusicalWorkFactory()
        MusicalWorkFactory(musician=MusicianProfileFactory(user=self.yo))

        musica = self.client.get(URL).data["music"]
        self.assertEqual(
            [(m["id"], m["recommendation_reason"]) for m in musica],
            [(str(del_seguido.id), "FOLLOWED_MUSICIAN"), (str(del_genero.id), "GENRE"), (str(nuevo.id), "NEW")],
        )
        self.assertEqual([m["musician"]["is_following"] for m in musica], [True, False, False])

    def test_un_genero_consultado_que_tambien_es_de_quien_sigue_cuenta_una_vez(self):
        rock = MusicGenreFactory()
        seguido = MusicianProfileFactory()
        seguido.genres.add(rock)
        MusicianFollower.objects.create(user=self.yo, musician=seguido)
        afin = MusicianProfileFactory()
        afin.genres.add(rock)
        tema = viejo(MusicalWorkFactory(musician=afin))
        musica = self.client.get(URL, {"genres": f"{rock.id}"}).data["music"]
        self.assertEqual([(m["id"], m["recommendation_reason"]) for m in musica], [(str(tema.id), "GENRE")])

    def test_las_consultas_no_crecen_con_la_cantidad_de_temas(self):
        def consultas():
            with CaptureQueriesContext(connection) as c:
                self.client.get(URL)
            return len(c)

        # Cada regla que trae algo hace su propia consulta (como mucho 4); lo que no debe crecer es lo de cada tema
        musico = MusicianProfileFactory()
        musico.genres.add(MusicGenreFactory())
        MusicianFollower.objects.create(user=self.yo, musician=musico)
        MusicalWorkFactory(musician=musico)
        MusicalWorkFactory()
        pocas = consultas()
        for _ in range(5):
            otro = MusicianProfileFactory()
            otro.genres.add(MusicGenreFactory())
            MusicalWorkFactory(musician=otro)
        self.assertEqual(consultas(), pocas)
