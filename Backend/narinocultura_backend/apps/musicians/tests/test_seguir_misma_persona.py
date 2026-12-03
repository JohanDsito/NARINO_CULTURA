"""V-0032: el perfil de artista y el de músico de una persona se siguen juntos, desde cualquiera de los dos."""
import importlib

from django.apps import apps as django_apps
from rest_framework.test import APITestCase

from apps.artists.models import ArtistProfile, Follow
from apps.musicians.models import MusicianFollower, MusicianProfile
from tests.factories import ArtistProfileFactory, MusicianProfileFactory, UserFactory


class SeguirALaMismaPersonaTests(APITestCase):
    def setUp(self):
        self.artista = ArtistProfileFactory()
        self.musico = MusicianProfileFactory(user=self.artista.user)
        self.fan = UserFactory()
        self.client.force_authenticate(user=self.fan)

    def sigue(self):
        return (
            Follow.objects.filter(follower=self.fan, artist=self.artista).exists(),
            MusicianFollower.objects.filter(user=self.fan, musician=self.musico).exists(),
        )

    def contadores(self):
        return (
            ArtistProfile.objects.get(pk=self.artista.pk).followers_count,
            MusicianProfile.objects.get(pk=self.musico.pk).followers_count,
        )

    def test_seguir_al_musico_sigue_tambien_al_artista_y_dejarlo_deja_los_dos(self):
        r = self.client.post(f"/api/v1/musicians/{self.musico.slug}/follow/")
        self.assertEqual((r.status_code, r.data["following"]), (201, True))
        self.assertEqual(self.sigue(), (True, True))
        self.assertEqual(self.contadores(), (1, 1))
        self.assertEqual(
            [p["slug"] for p in self.client.get("/api/v1/artists/following/").data], [self.artista.slug]
        )

        r = self.client.post(f"/api/v1/musicians/{self.musico.slug}/follow/")
        self.assertEqual((r.status_code, r.data["following"]), (200, False))
        self.assertEqual(self.sigue(), (False, False))
        self.assertEqual(self.contadores(), (0, 0))

    def test_seguir_al_artista_sigue_tambien_al_musico(self):
        r = self.client.post(f"/api/v1/artists/{self.artista.slug}/follow/")
        self.assertEqual((r.status_code, r.data["following"]), (201, True))
        self.assertEqual(self.sigue(), (True, True))
        self.assertTrue(self.client.get(f"/api/v1/musicians/{self.musico.slug}/").data["is_following"])
        r = self.client.post(f"/api/v1/artists/{self.artista.slug}/follow/")
        self.assertEqual((r.status_code, r.data["following"]), (200, False))
        self.assertEqual(self.sigue(), (False, False))

    def test_si_ya_seguia_uno_solo_el_boton_del_otro_lleva_los_dos_al_mismo_estado(self):
        # Seguimientos de antes de este cambio: seguía al artista, no al músico
        Follow.objects.create(follower=self.fan, artist=self.artista)
        ArtistProfile.objects.filter(pk=self.artista.pk).update(followers_count=1)
        self.client.post(f"/api/v1/musicians/{self.musico.slug}/follow/")
        self.assertEqual(self.sigue(), (True, True))
        self.assertEqual(self.contadores(), (1, 1))  # el del artista no sube dos veces

    def test_un_perfil_oculto_o_inactivo_no_se_toca(self):
        ArtistProfile.objects.filter(pk=self.artista.pk).update(is_public=False)
        self.client.post(f"/api/v1/musicians/{self.musico.slug}/follow/")
        self.assertEqual(self.sigue(), (False, True))

        ArtistProfile.objects.filter(pk=self.artista.pk).update(is_public=True)
        MusicianProfile.objects.filter(pk=self.musico.pk).update(is_active=False)
        self.client.post(f"/api/v1/artists/{self.artista.slug}/follow/")
        self.assertEqual(self.sigue(), (True, True))  # el músico inactivo conserva lo que tenía

    def test_quien_solo_es_artista_o_solo_musico_se_sigue_como_antes(self):
        solo_artista = ArtistProfileFactory()
        solo_musico = MusicianProfileFactory()
        self.assertEqual(self.client.post(f"/api/v1/artists/{solo_artista.slug}/follow/").status_code, 201)
        self.assertEqual(self.client.post(f"/api/v1/musicians/{solo_musico.slug}/follow/").status_code, 201)
        self.assertEqual(MusicianFollower.objects.filter(user=self.fan).count(), 1)
        self.assertEqual(Follow.objects.filter(follower=self.fan).count(), 1)

    def test_la_migracion_completa_los_que_estaban_a_medias(self):
        migracion = importlib.import_module("apps.musicians.migrations.0004_seguir_a_la_misma_persona")
        solo_artista, solo_musico, ambos = UserFactory(), UserFactory(), UserFactory()
        Follow.objects.create(follower=solo_artista, artist=self.artista)
        MusicianFollower.objects.create(user=solo_musico, musician=self.musico)
        Follow.objects.create(follower=ambos, artist=self.artista)
        MusicianFollower.objects.create(user=ambos, musician=self.musico)
        # Contadores desincronizados: la migración los deja con el número real
        ArtistProfile.objects.filter(pk=self.artista.pk).update(followers_count=9)
        otro_musico = MusicianProfileFactory()  # sin perfil de artista: no se toca
        MusicianFollower.objects.create(user=solo_artista, musician=otro_musico)

        migracion.completar(django_apps, None)

        seguidores_artista = set(Follow.objects.filter(artist=self.artista).values_list("follower_id", flat=True))
        seguidores_musico = set(MusicianFollower.objects.filter(musician=self.musico).values_list("user_id", flat=True))
        self.assertEqual(seguidores_artista, {solo_artista.pk, solo_musico.pk, ambos.pk})
        self.assertEqual(seguidores_musico, seguidores_artista)
        self.assertEqual(self.contadores(), (3, 3))
        self.assertFalse(Follow.objects.filter(follower=solo_artista).exclude(artist=self.artista).exists())
