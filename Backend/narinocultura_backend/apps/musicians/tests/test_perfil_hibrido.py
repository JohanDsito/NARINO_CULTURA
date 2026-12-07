"""7-dic: el perfil de artista y el de músico de una persona se enlazan entre sí, para que cada perfil público muestre
también las obras del otro (las de arte y las musicales)."""
from rest_framework.test import APITestCase

from apps.artists.models import ArtistProfile
from apps.artists.serializers import ArtistProfileSerializer
from apps.musicians.models import MusicianProfile
from apps.musicians.serializers import MusicianProfileSerializer
from tests.factories import ArtistProfileFactory, MusicianProfileFactory


class PerfilDeArtistaConSuPerfilDeMusicoTests(APITestCase):
    def test_el_detalle_del_artista_trae_el_slug_de_su_perfil_de_musico_activo(self):
        artista = ArtistProfileFactory()
        musico = MusicianProfileFactory(user=artista.user)
        r = self.client.get(f"/api/v1/artists/{artista.slug}/")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.data["musician_slug"], musico.slug)

    def test_sin_perfil_de_musico_o_con_uno_inactivo_viene_vacio(self):
        solo_artista = ArtistProfileFactory()
        con_inactivo = ArtistProfileFactory()
        MusicianProfileFactory(user=con_inactivo.user, is_active=False)
        self.assertEqual(self.client.get(f"/api/v1/artists/{solo_artista.slug}/").data["musician_slug"], "")
        self.assertEqual(self.client.get(f"/api/v1/artists/{con_inactivo.slug}/").data["musician_slug"], "")

    def test_el_directorio_lo_trae_en_cada_artista(self):
        artista = ArtistProfileFactory()
        musico = MusicianProfileFactory(user=artista.user)
        otro = ArtistProfileFactory()
        datos = {p["slug"]: p["musician_slug"] for p in self.client.get("/api/v1/artists/").data["results"]}
        self.assertEqual(datos[artista.slug], musico.slug)
        self.assertEqual(datos[otro.slug], "")

    def test_sin_la_anotacion_de_la_vista_lo_busca_el_serializador(self):
        artista = ArtistProfileFactory()
        self.assertEqual(ArtistProfileSerializer(artista).data["musician_slug"], "")
        musico = MusicianProfileFactory(user=artista.user)
        artista = ArtistProfile.objects.get(pk=artista.pk)
        self.assertEqual(ArtistProfileSerializer(artista).data["musician_slug"], musico.slug)


class PerfilDeMusicoConSuPerfilDeArtistaTests(APITestCase):
    def test_el_detalle_del_musico_trae_su_perfil_de_artista_publico(self):
        artista = ArtistProfileFactory()
        musico = MusicianProfileFactory(user=artista.user)
        r = self.client.get(f"/api/v1/musicians/{musico.slug}/")
        self.assertEqual(r.status_code, 200)
        self.assertEqual((r.data["artist_profile_id"], r.data["artist_profile_slug"]), (str(artista.id), artista.slug))

    def test_sin_perfil_de_artista_o_con_uno_oculto_vienen_nulos(self):
        solo_musico = MusicianProfileFactory()
        oculto = ArtistProfileFactory(is_public=False)
        con_oculto = MusicianProfileFactory(user=oculto.user)
        for musico in (solo_musico, con_oculto):
            r = self.client.get(f"/api/v1/musicians/{musico.slug}/")
            self.assertEqual((r.data["artist_profile_id"], r.data["artist_profile_slug"]), (None, None))

    def test_busca_el_perfil_de_artista_una_sola_vez_por_musico(self):
        artista = ArtistProfileFactory()
        musico = MusicianProfile.objects.get(pk=MusicianProfileFactory(user=artista.user).pk)
        serializador = MusicianProfileSerializer(musico)
        with self.assertNumQueries(1):
            serializador.get_artist_profile_id(musico)
            serializador.get_artist_profile_slug(musico)
