"""Datos para cada tarea (V-0036): la franja trae lo que antes dictaba el observador, y la consola los configura al crear
la sesión, con valores por defecto que sí sirven. La obra de la T5 y la subasta de la T6 son de prueba del piloto."""

import uuid
from datetime import timedelta

from django.test import override_settings
from django.utils import timezone
from rest_framework.test import APITestCase

from apps.artworks.models import Artwork
from apps.auctions.models import Auction
from apps.marketplace.models import Order, OrderItem
from apps.payments.models import Transaction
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


def obra_de_prueba(titulo="Cuy de barro", **campos):
    return ArtworkFactory(title=titulo, is_pilot_test=True, **campos)


def subasta(titulo, *, horas=24, estado=Auction.Status.ACTIVA, de_prueba=True):
    obra = ArtworkFactory(title=titulo, status="EN_SUBASTA", is_pilot_test=de_prueba)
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


def reservada(obra, *, pago_en_curso=False):
    """La obra queda reservada en la orden por pagar de otro participante; con el pago ya iniciado en Wompi."""
    orden = Order.objects.create(buyer=UserFactory(), total_amount=obra.price, is_pilot_test=True)
    OrderItem.objects.create(order=orden, artwork=obra, price=obra.price)
    obra.status = Artwork.Status.INACTIVA
    obra.save(update_fields=["status"])
    if pago_en_curso:
        Transaction.objects.create(order=orden, amount=obra.price, currency="COP", status=Transaction.Status.PENDIENTE)
    return orden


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

    def test_solo_ofrece_subastas_de_prueba_activas_y_por_defecto_la_que_dura_mas(self):
        corta = subasta("Corta", horas=2)
        larga = subasta("Larga", horas=48)
        subasta("Real", de_prueba=False)
        subasta("Pendiente", estado=Auction.Status.PENDIENTE)
        subasta("Vencida", horas=-1)
        r = self.client.get(OPCIONES)
        self.assertEqual(r.data["auctions"], [{"id": str(larga.id), "title": "Larga"}, {"id": str(corta.id), "title": "Corta"}])
        self.assertEqual(r.data["defaults"]["auction"], str(larga.id))

    def test_solo_ofrece_obras_de_prueba_aunque_esten_vendidas_y_por_defecto_la_primera(self):
        vendida = obra_de_prueba("Alcancía", price="410000.00", status="VENDIDA")
        cuy = obra_de_prueba("Cuy de barro", price="90000.00")
        ArtworkFactory(title="Obra real")
        subasta("En subasta")
        r = self.client.get(OPCIONES)
        self.assertEqual(
            r.data["artworks"],
            [
                {"id": str(vendida.id), "title": "Alcancía", "price": "$410.000"},
                {"id": str(cuy.id), "title": "Cuy de barro", "price": "$90.000"},
            ],
        )
        self.assertEqual(r.data["defaults"]["artwork"], str(vendida.id))


SUBASTA_DE_PRUEBA = "/api/v1/admin/pilot/test-auction/"


class SubastaDePruebaTests(APITestCase):
    """La consola abre una subasta de prueba para la T6 (5-dic: en producción no había ninguna y no se podía elegir)."""

    def setUp(self):
        self.client.force_authenticate(AdminUserFactory())

    def test_solo_la_administracion_la_crea(self):
        obra_de_prueba()
        self.client.force_authenticate(UserFactory())
        self.assertEqual(self.client.post(SUBASTA_DE_PRUEBA, {}, format="json").status_code, 403)
        self.assertFalse(Auction.objects.exists())

    def test_abre_una_subasta_activa_con_una_obra_de_prueba_libre_y_la_ofrece_en_la_consola(self):
        obra = obra_de_prueba("Cuy de barro", price="90000.00")
        r = self.client.post(SUBASTA_DE_PRUEBA, {}, format="json")
        self.assertEqual(r.status_code, 201)
        subasta_nueva = Auction.objects.get(id=r.data["id"])
        self.assertEqual(r.data["title"], "Cuy de barro")
        self.assertEqual(subasta_nueva.status, Auction.Status.ACTIVA)
        self.assertEqual((subasta_nueva.artwork, subasta_nueva.seller), (obra, obra.artist.user))
        self.assertEqual((str(subasta_nueva.base_price), str(subasta_nueva.current_price)), ("90000.00", "90000.00"))
        dias = (subasta_nueva.ends_at - subasta_nueva.starts_at).days
        self.assertEqual(dias, pilot_task_data.DIAS_SUBASTA_DE_PRUEBA)
        obra.refresh_from_db()
        self.assertEqual(obra.status, Artwork.Status.EN_SUBASTA)
        opciones = self.client.get(OPCIONES).data
        self.assertEqual(opciones["auctions"], [{"id": r.data["id"], "title": "Cuy de barro"}])
        self.assertEqual(opciones["defaults"]["auction"], r.data["id"])

    def test_no_usa_la_obra_de_la_t5_ni_obras_reales_vendidas_o_con_subasta(self):
        t5 = obra_de_prueba("Alcancía")
        ArtworkFactory(title="Obra real")
        obra_de_prueba("Vendida", status="VENDIDA")
        subasta("Ya en subasta")
        cerrada = subasta("Cerrada", estado=Auction.Status.CERRADA)
        cerrada.artwork.status = Artwork.Status.DISPONIBLE
        cerrada.artwork.save(update_fields=["status"])
        libre = obra_de_prueba("Máscara")
        r = self.client.post(SUBASTA_DE_PRUEBA, {"except_artwork": str(t5.id)}, format="json")
        self.assertEqual(r.status_code, 201)
        self.assertEqual(Auction.objects.get(id=r.data["id"]).artwork, libre)

    def test_sin_obras_libres_explica_que_hacer(self):
        t5 = obra_de_prueba("Alcancía")
        r = self.client.post(SUBASTA_DE_PRUEBA, {"except_artwork": str(t5.id)}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["detail"], pilot_task_data.SIN_OBRA_PARA_SUBASTA)
        self.assertFalse(Auction.objects.exists())

    def test_una_obra_que_no_es_un_id_valido_se_rechaza(self):
        obra_de_prueba()
        r = self.client.post(SUBASTA_DE_PRUEBA, {"except_artwork": "no-es-un-id"}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertIn("except_artwork", r.data)
        self.assertFalse(Auction.objects.exists())


class CrearConDatosTests(APITestCase):
    def setUp(self):
        self.client.force_authenticate(AdminUserFactory())
        self.salsa = MusicGenreFactory(name="Salsa", slug="salsa")
        musico(self.salsa, "Pasto")
        self.obra = obra_de_prueba()
        self.activa = subasta("Ruana de lana")

    def crear(self, **datos):
        return self.client.post(SESIONES, {"profile": "Más de uno", **datos}, format="json")

    def test_sin_datos_toma_los_valores_por_defecto(self):
        r = self.crear()
        self.assertEqual(r.status_code, 201, r.data)
        self.assertEqual(
            (r.data["genre"], r.data["city"], r.data["artwork"], r.data["auction"], r.data["warnings"]),
            ("Salsa", "Pasto", str(self.obra.id), str(self.activa.id), []),
        )

    def test_guarda_lo_que_elige_el_observador(self):
        otra = obra_de_prueba("Ánfora")
        r = self.crear(genre="  Cumbia ", city="Túquerres", artwork=str(otra.id), auction="")
        self.assertEqual(r.status_code, 201, r.data)
        session = PilotSession.objects.get(code=r.data["code"])
        self.assertEqual((session.genre, session.city, session.artwork, session.auction), ("Cumbia", "Túquerres", otra, None))
        # Sin subasta, la consola avisa que la T6 no se podrá hacer
        self.assertEqual(r.data["warnings"], [pilot_task_data.SIN_SUBASTA])

    def test_quien_no_compra_no_lleva_obra_ni_subasta(self):
        r = self.crear(profile="Creador", artwork=str(uuid.uuid4()), auction=str(uuid.uuid4()))
        self.assertEqual(r.status_code, 201, r.data)
        self.assertEqual((r.data["artwork"], r.data["auction"], r.data["warnings"]), (None, None, []))

    def test_quien_compra_tiene_que_llevar_una_obra_de_prueba(self):
        for valor in ("", None):
            with self.subTest(valor=valor):
                r = self.crear(artwork=valor)
                self.assertEqual(r.status_code, 400)
                self.assertEqual(
                    str(r.data["artwork"]),
                    "Elige la obra de prueba que va a comprar. Si no hay ninguna, márcala en «Obras» del panel.",
                )
        self.assertFalse(PilotSession.objects.exists())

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

    def test_una_subasta_real_no_sirve_para_el_piloto(self):
        real = subasta("Real", de_prueba=False)
        r = self.crear(auction=str(real.id))
        self.assertEqual(r.status_code, 400)
        self.assertEqual(str(r.data["auction"]), "Esa subasta no es de una obra de prueba del piloto: elige una de la lista.")

    def test_una_obra_real_o_en_subasta_no_sirve_para_el_piloto(self):
        for valor in (str(ArtworkFactory().id), str(self.activa.artwork_id), str(uuid.uuid4())):
            with self.subTest(valor=valor):
                r = self.crear(artwork=valor)
                self.assertEqual(r.status_code, 400)
                self.assertEqual(
                    str(r.data["artwork"]), "Esa obra no es de prueba del piloto o está en subasta: elige una de la lista."
                )

    def test_los_errores_de_todos_los_campos_salen_juntos(self):
        r = self.client.post(
            SESIONES,
            {"profile": "Comprador", "client": "Otro", "artwork": str(uuid.uuid4()), "auction": str(uuid.uuid4())},
            format="json",
        )
        self.assertEqual(r.status_code, 400)
        self.assertEqual(set(r.data), {"client", "artwork", "auction"})

    def test_la_obra_vendida_en_otra_sesion_vuelve_a_estar_a_la_venta(self):
        self.obra.status = Artwork.Status.VENDIDA
        self.obra.save(update_fields=["status"])
        self.assertEqual(self.crear().status_code, 201)
        self.obra.refresh_from_db()
        self.assertEqual(self.obra.status, Artwork.Status.DISPONIBLE)

    def test_la_obra_reservada_por_otro_participante_se_libera_y_su_orden_se_cancela(self):
        orden = reservada(self.obra)
        self.assertEqual(self.crear().status_code, 201)
        self.obra.refresh_from_db()
        orden.refresh_from_db()
        self.assertEqual((self.obra.status, orden.status), (Artwork.Status.DISPONIBLE, Order.Status.CANCELADO))

    def test_con_un_pago_en_curso_no_se_libera_y_no_se_crea_la_sesion(self):
        orden = reservada(self.obra, pago_en_curso=True)
        r = self.crear()
        self.assertEqual(r.status_code, 400)
        self.assertEqual(str(r.data["artwork"]), "Esa obra tiene un pago en curso: espera unos minutos o elige otra.")
        orden.refresh_from_db()
        self.obra.refresh_from_db()
        self.assertEqual((self.obra.status, orden.status), (Artwork.Status.INACTIVA, Order.Status.PENDIENTE))
        self.assertFalse(PilotSession.objects.exists())

    def test_la_consola_avisa_cuando_la_subasta_o_la_obra_dejan_de_servir(self):
        r = self.crear()
        Auction.objects.filter(pk=self.activa.pk).update(status=Auction.Status.CERRADA)
        Artwork.objects.filter(pk=self.obra.pk).update(status=Artwork.Status.VENDIDA)
        sesion = self.client.get(SESIONES).data[0]
        self.assertEqual(sesion["code"], r.data["code"])
        self.assertEqual(
            sesion["warnings"],
            [
                "La obra «Cuy de barro» ya no está a la venta: al crear otra sesión con ella vuelve a estarlo.",
                "La subasta «Ruana de lana» ya no sirve para el piloto: crea otra sesión con una subasta de prueba activa.",
            ],
        )
        # Una obra que deja de ser de prueba también se avisa
        Artwork.objects.filter(pk=self.obra.pk).update(status=Artwork.Status.DISPONIBLE, is_pilot_test=False)
        self.assertIn("La obra «Cuy de barro» ya no está a la venta", self.client.get(SESIONES).data[0]["warnings"][0])

    def test_la_obra_vendida_no_se_avisa_si_la_t5_ya_termino(self):
        r = self.crear()
        Artwork.objects.filter(pk=self.obra.pk).update(status=Artwork.Status.VENDIDA)
        session = PilotSession.objects.get(code=r.data["code"])
        session.tasks.filter(task="T5").update(started_at=timezone.now(), finished_at=timezone.now())
        self.assertEqual(self.client.get(SESIONES).data[0]["warnings"], [])
        session.tasks.filter(task="T5").update(finished_at=None, gave_up_at=timezone.now())
        self.assertEqual(self.client.get(SESIONES).data[0]["warnings"], [])

    def test_una_sesion_de_comprador_sin_obra_se_avisa(self):
        # Las sesiones anteriores a V-0036 no tienen obra
        session = PilotGuide.create(profile="Comprador", client="Web", created_by=None, auction=self.activa)
        self.assertEqual(PilotGuide.state(session, admin=True)["warnings"], [pilot_task_data.SIN_OBRA])


@override_settings(FRONTEND_URL=f"{WEB}/")
class DatosEnLaFranjaTests(APITestCase):
    def setUp(self):
        self.obra = obra_de_prueba()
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
                "page": None,
            },
        )
        self.assertEqual(datos["T7"]["notes"], ["Usa el afiche que está en la galería de tu celular."])
        self.assertEqual(
            datos["T7"]["links"],
            [{"label": "Descargar un afiche de ejemplo", "url": f"{WEB}/material-piloto/afiche-ejemplo.png"}],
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
                "page": None,
            },
        )
        # Una sesión sin género ni ciudad no muestra pares vacíos
        self.assertEqual(self.datos()["T4"]["items"], [])

    def test_t5_trae_la_obra_con_su_enlace_el_pago_de_prueba_y_que_pasa_al_volver(self):
        datos = self.datos(artwork=self.obra)["T5"]
        self.assertEqual(
            datos["items"],
            [
                {"label": "Obra", "value": "Cuy de barro"},
                {"label": "Entrega", "value": "Recoger en persona (es de prueba: no se entrega nada)"},
            ],
        )
        self.assertEqual(datos["page"], {"label": "Ver la obra", "path": f"/artworks/{self.obra.id}"})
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
        # Una sesión sin obra (anterior a V-0036) no muestra la obra ni su enlace
        sin_obra = self.datos()["T5"]
        self.assertEqual((sin_obra["items"], sin_obra["page"]), ([], None))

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

    def test_la_t5_mide_el_carrito_y_el_pago_de_la_obra_de_los_datos(self):
        t5 = next(t for t in TAREAS if t.id == "T5")
        self.assertEqual(
            t5.instruccion, "Compre la obra de los datos de abajo: agréguela al carrito y pague con la tarjeta de prueba."
        )
