"""Datos para cada tarea (V-0036): la franja trae lo que antes dictaba el observador, y la consola los configura al crear
la sesión, con valores por defecto que sí sirven."""

import uuid
from datetime import timedelta

from django.test import override_settings
from django.utils import timezone
from rest_framework.test import APITestCase

from apps.auctions.models import Auction
from apps.pilot.models import PilotSession
from services import pilot_task_data
from services.pilot_guide_service import TAREAS, PilotGuide
from tests.factories import (
    AdminUserFactory,
    ArtworkFactory,
    MusicGenreFactory,
    MusicianProfileFactory,
    UserFactory,
)

SESIONES = "/api/v1/admin/pilot/sessions/"
OPCIONES = "/api/v1/admin/pilot/options/"
WEB = "https://narinocultura.uk"


def subasta(titulo, *, horas=24, estado=Auction.Status.ACTIVA):
    obra = ArtworkFactory(title=titulo, status="EN_SUBASTA")
    ahora = timezone.now()
    return Auction.objects.create(
        artwork=obra,
        seller=obra.artist.user,
        base_price="100000.00",
        current_price="100000.00",
        starts_at=ahora - timedelta(hours=1),
        ends_at=ahora + timedelta(hours=horas),
        status=estado,
    )


def musico(genero, ciudad, *, activo=True):
    perfil = MusicianProfileFactory(city=ciudad, is_active=activo)
    perfil.genres.add(genero)
    return perfil


class OpcionesTests(APITestCase):
    def setUp(self):
        self.client.force_authenticate(AdminUserFactory())

    def test_solo_la_administracion_ve_las_opciones(self):
        self.client.force_authenticate(UserFactory())
        self.assertEqual(self.client.get(OPCIONES).status_code, 403)

    def test_sin_datos_no_hay_valores_por_defecto(self):
        r = self.client.get(OPCIONES)
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.data["defaults"], {"genre": "", "city": "", "artwork": None, "auction": None})
        self.assertEqual((r.data["auctions"], r.data["artworks"], r.data["cities"]), ([], [], []))

    def test_el_genero_y_la_ciudad_por_defecto_son_los_que_mas_musicos_activos_tienen(self):
        salsa = MusicGenreFactory(name="Salsa", slug="salsa")
        rock = MusicGenreFactory(name="Rock", slug="rock")
        musico(salsa, "Pasto")
        musico(salsa, "Pasto")
        musico(rock, "Ipiales")
        # Los inactivos no cuentan: con ellos ganaría el rock en Ipiales
        for _ in range(3):
            musico(rock, "Ipiales", activo=False)
        r = self.client.get(OPCIONES)
        self.assertEqual((r.data["defaults"]["genre"], r.data["defaults"]["city"]), ("Salsa", "Pasto"))
        self.assertEqual(r.data["genres"], ["Rock", "Salsa"])
        self.assertEqual(r.data["cities"], ["Ipiales", "Pasto"])

    def test_solo_ofrece_subastas_activas_y_por_defecto_la_que_dura_mas(self):
        corta = subasta("Corta", horas=2)
        larga = subasta("Larga", horas=48)
        subasta("Pendiente", estado=Auction.Status.PENDIENTE)
        subasta("Vencida", horas=-1)
        r = self.client.get(OPCIONES)
        self.assertEqual(r.data["auctions"], [{"id": str(larga.id), "title": "Larga"}, {"id": str(corta.id), "title": "Corta"}])
        self.assertEqual(r.data["defaults"]["auction"], str(larga.id))

    def test_solo_ofrece_obras_disponibles_con_su_precio(self):
        obra = ArtworkFactory(title="Cuy de barro", price="410000.00")
        ArtworkFactory(title="Vendida", status="VENDIDA")
        r = self.client.get(OPCIONES)
        self.assertEqual(r.data["artworks"], [{"id": str(obra.id), "title": "Cuy de barro", "price": "$410.000"}])
        # La obra sugerida es opcional: por defecto, ninguna
        self.assertIsNone(r.data["defaults"]["artwork"])


class CrearConDatosTests(APITestCase):
    def setUp(self):
        self.client.force_authenticate(AdminUserFactory())
        self.salsa = MusicGenreFactory(name="Salsa", slug="salsa")
        musico(self.salsa, "Pasto")
        self.activa = subasta("Ruana de lana")

    def crear(self, **datos):
        return self.client.post(SESIONES, {"profile": "Más de uno", **datos}, format="json")

    def test_sin_datos_toma_los_valores_por_defecto(self):
        r = self.crear()
        self.assertEqual(r.status_code, 201, r.data)
        self.assertEqual(
            (r.data["genre"], r.data["city"], r.data["auction"], r.data["artwork"], r.data["warnings"]),
            ("Salsa", "Pasto", str(self.activa.id), None, []),
        )

    def test_guarda_lo_que_elige_el_observador(self):
        obra = ArtworkFactory(title="Cuy de barro")
        r = self.crear(genre="  Cumbia ", city="Túquerres", artwork=str(obra.id), auction="")
        self.assertEqual(r.status_code, 201, r.data)
        session = PilotSession.objects.get(code=r.data["code"])
        self.assertEqual((session.genre, session.city, session.artwork, session.auction), ("Cumbia", "Túquerres", obra, None))
        # Sin subasta, la consola avisa que la T6 no se podrá hacer
        self.assertEqual(r.data["warnings"], [pilot_task_data.SIN_SUBASTA])

    def test_textos_de_mas_de_100_caracteres_no(self):
        r = self.crear(genre="x" * 101, city="y" * 101)
        self.assertEqual(r.status_code, 400)
        self.assertEqual(
            (str(r.data["genre"]), str(r.data["city"])),
            ("Escribe máximo 100 caracteres.", "Escribe máximo 100 caracteres."),
        )
        self.assertFalse(PilotSession.objects.exists())

    def test_avisa_si_la_subasta_ya_no_esta_activa(self):
        cerrada = subasta("Cerrada", estado=Auction.Status.CERRADA)
        for valor in (str(cerrada.id), str(uuid.uuid4()), "no-es-un-id"):
            with self.subTest(valor=valor):
                r = self.crear(auction=valor)
                self.assertEqual(r.status_code, 400)
                self.assertEqual(str(r.data["auction"]), "Esa subasta ya no está activa: elige otra.")
        self.assertFalse(PilotSession.objects.exists())

    def test_avisa_si_la_obra_ya_no_esta_disponible(self):
        vendida = ArtworkFactory(status="VENDIDA")
        for valor in (str(vendida.id), str(uuid.uuid4())):
            with self.subTest(valor=valor):
                r = self.crear(artwork=valor)
                self.assertEqual(r.status_code, 400)
                self.assertEqual(str(r.data["artwork"]), "Esa obra ya no está disponible: elige otra.")

    def test_los_errores_de_todos_los_campos_salen_juntos(self):
        r = self.crear(profile="Otro", artwork=str(uuid.uuid4()), auction=str(uuid.uuid4()))
        self.assertEqual(r.status_code, 400)
        self.assertEqual(set(r.data), {"profile", "artwork", "auction"})

    def test_la_consola_avisa_cuando_la_subasta_o_la_obra_dejan_de_servir(self):
        obra = ArtworkFactory(title="Cuy de barro")
        r = self.crear(artwork=str(obra.id))
        Auction.objects.filter(pk=self.activa.pk).update(status=Auction.Status.CERRADA)
        obra.status = "VENDIDA"
        obra.save(update_fields=["status"])
        sesion = self.client.get(SESIONES).data[0]
        self.assertEqual(sesion["code"], r.data["code"])
        self.assertEqual(
            sesion["warnings"],
            [
                "La subasta «Ruana de lana» ya no está activa: crea otra sesión con una subasta activa.",
                "La obra sugerida «Cuy de barro» ya no está disponible: el participante elegirá otra.",
            ],
        )

    def test_sin_t5_ni_t6_no_hay_avisos_de_obra_ni_de_subasta(self):
        r = self.crear(profile="Creador", auction="")
        self.assertEqual(r.data["warnings"], [])
        # El gestor guarda la subasta por defecto aunque no tenga la T6: no la ve, y no hay nada que avisar
        r = self.crear(profile="Gestor")
        self.assertEqual(r.data["warnings"], [])


@override_settings(FRONTEND_URL=f"{WEB}/")
class DatosEnLaFranjaTests(APITestCase):
    def setUp(self):
        self.obra = ArtworkFactory(title="Cuy de barro")
        self.subasta = subasta("Ruana de lana")

    def datos(self, *, client=PilotSession.Client.APP, **campos):
        session = PilotGuide.create(profile="Más de uno", client=client, created_by=None, **campos)
        estado = self.client.get(f"/api/v1/pilot/{session.join_code}/").data
        return {t["id"]: t["data"] for t in estado["tasks"]}

    def test_t1_y_t2_no_necesitan_datos(self):
        datos = self.datos()
        self.assertEqual((datos["T1"], datos["T2"]), (None, None))

    def test_t3_y_t7_en_la_app_usan_la_galeria_y_traen_material_de_ejemplo(self):
        datos = self.datos()
        self.assertEqual(
            datos["T3"],
            {
                "items": [],
                "notes": ["Usa una foto de tu galería."],
                "payment": None,
                "links": [
                    {"label": "Imagen de ejemplo 1", "url": f"{WEB}/material-piloto/obra-ejemplo-1.jpg"},
                    {"label": "Imagen de ejemplo 2", "url": f"{WEB}/material-piloto/obra-ejemplo-2.jpg"},
                ],
            },
        )
        self.assertEqual(datos["T7"]["notes"], ["Usa el afiche que está en la galería de tu celular."])
        self.assertEqual(
            datos["T7"]["links"], [{"label": "Descargar un afiche de ejemplo", "url": f"{WEB}/material-piloto/afiche-ejemplo.png"}]
        )

    def test_t3_y_t7_en_la_web_usan_el_computador(self):
        datos = self.datos(client=PilotSession.Client.WEB)
        self.assertEqual(datos["T3"]["notes"], ["Usa una imagen de tu computador."])
        self.assertEqual(datos["T7"]["notes"], ["Usa el afiche que te dieron en el computador."])

    def test_t4_trae_el_genero_y_la_ciudad_de_la_sesion(self):
        datos = self.datos(genre="Salsa", city="Pasto")
        self.assertEqual(
            datos["T4"],
            {
                "items": [{"label": "Género", "value": "Salsa"}, {"label": "Ciudad", "value": "Pasto"}],
                "notes": [],
                "payment": None,
                "links": [],
            },
        )
        # Una sesión sin género ni ciudad no muestra pares vacíos
        self.assertEqual(self.datos()["T4"]["items"], [])

    def test_t5_trae_el_pago_de_prueba_de_wompi_y_que_pasa_al_volver(self):
        datos = self.datos(artwork=self.obra)["T5"]
        self.assertEqual(datos["items"], [{"label": "Obra sugerida", "value": "Cuy de barro"}])
        self.assertEqual(
            datos["payment"],
            {
                "title": "Pago de prueba: no se cobra dinero real",
                "items": [
                    {"label": "Número de tarjeta", "value": "4242 4242 4242 4242"},
                    {"label": "Vencimiento", "value": "Cualquier fecha futura, por ejemplo 12/30"},
                    {"label": "CVC", "value": "Cualquiera de 3 dígitos, por ejemplo 123"},
                    {"label": "Nombre del titular", "value": "Cualquiera, por ejemplo el tuyo"},
                ],
                "notes": [
                    "Wompi se abre en otra página, donde no ves estos datos. La tarjeta es 4242 cuatro veces; la fecha y "
                    "el CVC, los que quieras.",
                    "Si el pago te pide otros datos (documento, correo o teléfono), escribe los tuyos o datos de ejemplo: "
                    "es un pago de prueba y no se cobra.",
                ],
            },
        )
        self.assertEqual(
            datos["notes"],
            ["Al pagar, Wompi te devuelve a la plataforma. Espera unos segundos hasta que diga «¡Pago confirmado!»."],
        )
        # Sin obra sugerida, el participante elige la que quiera
        self.assertEqual(self.datos()["T5"]["items"], [])

    def test_t6_trae_la_subasta_y_como_pujar(self):
        datos = self.datos(auction=self.subasta)["T6"]
        self.assertEqual(datos["items"], [{"label": "Subasta", "value": "Ruana de lana"}])
        self.assertEqual(datos["notes"], ["Puja más que la oferta actual."])
        self.assertEqual(self.datos()["T6"]["items"], [])


class InstruccionesTests(APITestCase):
    def test_ninguna_instruccion_depende_de_lo_que_diga_el_observador(self):
        for tarea in TAREAS:
            with self.subTest(tarea=tarea.id):
                self.assertNotIn("que le indiquen", tarea.instruccion)
                self.assertNotIn("que le entregaron", tarea.instruccion)
