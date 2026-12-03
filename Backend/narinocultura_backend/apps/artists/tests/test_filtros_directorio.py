"""V-0034: filtros de los directorios de artistas y músicos, y sus opciones."""
from django.db import connection
from django.test.utils import CaptureQueriesContext
from rest_framework.test import APITestCase

from apps.artists.models import ArtistService
from tests.factories import ArtistProfileFactory, MusicianProfileFactory

ARTISTAS = "/api/v1/artists/"
MUSICOS = "/api/v1/musicians/"


def slugs(respuesta):
    datos = respuesta.data
    return [p["slug"] for p in (datos["results"] if isinstance(datos, dict) else datos)]


class FiltrosDeArtistasTests(APITestCase):
    def setUp(self):
        self.ana = ArtistProfileFactory(artistic_name="Ana", discipline="Pintura", city="Pasto", is_endorsed=True)
        self.beto = ArtistProfileFactory(artistic_name="Beto", discipline="Cerámica", city="Ipiales")
        self.cata = ArtistProfileFactory(artistic_name="Cata", discipline="pintura", city="pasto")
        for nombre in ("Murales", "Retratos"):
            ArtistService.objects.create(artist=self.ana, name=nombre)
        ArtistService.objects.create(artist=self.beto, name="murales")
        ArtistProfileFactory(discipline="Pintura", city="Pasto", is_public=False)  # oculto: nunca sale

    def test_cada_filtro_sin_distinguir_mayusculas(self):
        self.assertEqual(sorted(slugs(self.client.get(ARTISTAS, {"discipline": "PINTURA"}))),
                         sorted([self.ana.slug, self.cata.slug]))
        self.assertEqual(sorted(slugs(self.client.get(ARTISTAS, {"city": "Pasto"}))), sorted([self.ana.slug, self.cata.slug]))
        # Un artista con dos oficios sale una vez
        self.assertEqual(sorted(slugs(self.client.get(ARTISTAS, {"service": "Murales"}))), sorted([self.ana.slug, self.beto.slug]))
        self.assertEqual(slugs(self.client.get(ARTISTAS, {"endorsed": "true"})), [self.ana.slug])
        self.assertEqual(sorted(slugs(self.client.get(ARTISTAS, {"endorsed": "false"}))), sorted([self.beto.slug, self.cata.slug]))

    def test_se_combinan_entre_si_con_la_busqueda_y_el_orden(self):
        r = self.client.get(ARTISTAS, {"discipline": "pintura", "city": "pasto", "ordering": "-artistic_name"})
        self.assertEqual(slugs(r), [self.cata.slug, self.ana.slug])
        self.assertEqual(slugs(self.client.get(ARTISTAS, {"discipline": "pintura", "search": "Ana"})), [self.ana.slug])
        self.assertEqual(slugs(self.client.get(ARTISTAS, {"service": "retratos", "endorsed": "false"})), [])

    def test_un_valor_que_no_existe_da_vacio_y_uno_mal_formado_un_400_con_su_campo(self):
        self.assertEqual(slugs(self.client.get(ARTISTAS, {"discipline": "Danza"})), [])
        self.assertEqual(slugs(self.client.get(ARTISTAS, {"service": "No existe"})), [])
        r = self.client.get(ARTISTAS, {"endorsed": "quizas"})
        self.assertEqual(r.status_code, 400)
        self.assertIn("endorsed", r.data)

    def test_las_consultas_no_crecen_con_los_resultados(self):
        def consultas():
            with CaptureQueriesContext(connection) as c:
                self.client.get(ARTISTAS, {"discipline": "pintura", "service": "murales"})
            return len(c)

        pocas = consultas()
        for i in range(5):
            perfil = ArtistProfileFactory(discipline="Pintura")
            ArtistService.objects.create(artist=perfil, name="Murales")
            ArtistService.objects.create(artist=perfil, name=f"Otro {i}")
        self.assertEqual(consultas(), pocas)

    def test_opciones_sin_repetir_ni_vacias_y_solo_de_perfiles_publicos(self):
        ArtistProfileFactory(discipline="", city="  ")
        oculto = ArtistProfileFactory(discipline="Danza", city="Tumaco", is_public=False)
        ArtistService.objects.create(artist=oculto, name="Secreto")
        r = self.client.get(f"{ARTISTAS}filter-options/")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.data["disciplines"], ["Cerámica", "Pintura"])
        self.assertEqual(r.data["cities"], ["Ipiales", "Pasto"])
        self.assertEqual(r.data["services"], ["Murales", "Retratos"])


class FiltrosDeMusicosTests(APITestCase):
    def test_la_ciudad_y_la_region_sin_distinguir_mayusculas_y_los_demas_como_antes(self):
        andinos = MusicianProfileFactory(city="Pasto", region="Andina", aggregation_type="BANDA", is_verified=True)
        sola = MusicianProfileFactory(city="Tumaco", region="Pacifico", aggregation_type="SOLISTA")
        self.assertEqual(slugs(self.client.get(MUSICOS, {"city": "pasto"})), [andinos.slug])
        # Sin tilde: SQLite (la base de las pruebas) no compara mayúsculas de letras con tilde; PostgreSQL sí
        self.assertEqual(slugs(self.client.get(MUSICOS, {"region": "PACIFICO"})), [sola.slug])
        self.assertEqual(slugs(self.client.get(MUSICOS, {"aggregation_type": "SOLISTA"})), [sola.slug])
        self.assertEqual(slugs(self.client.get(MUSICOS, {"is_verified": "true"})), [andinos.slug])

    def test_opciones_las_ciudades_de_los_musicos_activos(self):
        MusicianProfileFactory(city="Pasto")
        MusicianProfileFactory(city="pasto ")
        MusicianProfileFactory(city="Ipiales")
        MusicianProfileFactory(city="")
        MusicianProfileFactory(city="Tumaco", is_active=False)
        r = self.client.get(f"{MUSICOS}filter-options/")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.data, {"cities": ["Ipiales", "Pasto"]})


class ValoresUnicosTests(APITestCase):
    def test_queda_la_variante_con_mayuscula_sin_importar_el_orden(self):
        from utils.opciones_filtro import valores_unicos

        self.assertEqual(valores_unicos(["pintura", "Pintura", " cerámica ", None, ""]), ["cerámica", "Pintura"])
        self.assertEqual(valores_unicos(["Pintura", "pintura"]), ["Pintura"])
