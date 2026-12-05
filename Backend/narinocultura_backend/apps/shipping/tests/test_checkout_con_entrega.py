"""V-0037 (RF45): la cotización del carrito por artista, el checkout con la entrega (copia inmutable y total con el
envío), la entrega de una subasta ganada antes de pagarla y el envío que nace al pagarse."""
from datetime import timedelta
from decimal import Decimal
from unittest.mock import patch

from django.test import override_settings
from django.utils import timezone
from rest_framework.test import APITestCase

from apps.artworks.models import Artwork
from apps.auctions.models import Auction
from apps.marketplace.models import CartItem, Order, OrderItem
from apps.notifications.models import NotificationLog
from apps.payments.models import Payout, Transaction
from apps.shipping.models import Claim, Shipment
from apps.users.models import User
from services import pilot_purchase
from services.auction_service import AuctionService
from services.marketplace_service import MarketplaceService
from services.pendientes_de_la_cuenta import pendientes
from services.pilot_guide_service import PilotGuide
from services.pilot_service import PilotService
from tests.envios import CALI, IPIALES, PASTO, direccion, entrega, envios
from tests.factories import ArtistProfileFactory, ArtworkFactory, UserFactory
from tests.wompi import signed_wompi_event

COTIZAR = "/api/v1/marketplace/quote/"
CHECKOUT = "/api/v1/marketplace/checkout/"
PAGAR = "/api/v1/payments/initiate/"
WEBHOOK = "/api/v1/payments/wompi-webhook/"


class CarritoConEntregaBase(APITestCase):
    def setUp(self):
        self.buyer = UserFactory()
        self.ana = ArtistProfileFactory(artistic_name="Ana Pérez")
        self.luis = ArtistProfileFactory(artistic_name="Luis Botina")
        self.cuadro = ArtworkFactory(artist=self.ana, title="Volcán Galeras", price=Decimal("100000.00"),
                                     status=Artwork.Status.DISPONIBLE)
        self.vasija = ArtworkFactory(artist=self.luis, title="Vasija", price=Decimal("80000.00"),
                                     status=Artwork.Status.DISPONIBLE)
        cart = MarketplaceService.get_or_create_cart(user=self.buyer)
        CartItem.objects.create(cart=cart, artwork=self.cuadro)
        CartItem.objects.create(cart=cart, artwork=self.vasija)
        self.client.force_authenticate(self.buyer)

    def _grupo(self, data, perfil):
        return next(g for g in data["groups"] if g["artist_id"] == str(perfil.id))

    def _opcion(self, grupo, method):
        return next(o for o in grupo["options"] if o["method"] == method)


class CotizacionTests(CarritoConEntregaBase):
    def test_agrupa_por_artista_y_explica_por_que_no_hay_una_opcion(self):
        envios(self.ana, rate_national=None, pickup=False)
        r = self.client.post(COTIZAR, {}, format="json")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.data["items_total"], "180000.00")
        self.assertIsNone(r.data["total"])
        self.assertIsNone(r.data["shipping_total"])
        ana = self._grupo(r.data, self.ana)
        self.assertEqual(ana["artist_name"], "Ana Pérez")
        self.assertEqual(ana["items"], [{"artwork_id": str(self.cuadro.id), "title": "Volcán Galeras", "price": "100000.00"}])
        self.assertEqual(ana["dispatch_days"], 5)
        self.assertEqual(self._opcion(ana, "ENVIO")["reason"], "Elige una dirección para calcular el envío.")
        self.assertEqual(self._opcion(ana, "RECOGER")["reason"], "Este artista no ofrece recoger en persona.")
        luis = self._grupo(r.data, self.luis)
        self.assertIsNone(luis["dispatch_days"])
        for opcion in luis["options"]:
            self.assertFalse(opcion["available"])
            self.assertEqual(opcion["reason"], "Este artista aún no configura sus envíos.")

    def test_la_tarifa_sale_de_la_zona_de_la_direccion(self):
        envios(self.ana)
        envios(self.luis, origin_municipality=IPIALES, rate_department=None, ships=True)
        casos = [
            (PASTO, "LOCAL", "8000.00", "Este artista no envía al resto de Nariño."),
            (IPIALES, "DEPARTAMENTO", "15000.00", None),
            (CALI, "NACIONAL", "25000.00", None),
        ]
        for municipio, zona, costo, motivo_luis in casos:
            with self.subTest(municipio=municipio):
                d = direccion(self.buyer, municipality=municipio)
                r = self.client.post(COTIZAR, {"address_id": str(d.id)}, format="json")
                envio = self._opcion(self._grupo(r.data, self.ana), "ENVIO")
                self.assertEqual((envio["available"], envio["zone"], envio["cost"]), (True, zona, costo))
                luis = self._opcion(self._grupo(r.data, self.luis), "ENVIO")
                if motivo_luis:
                    self.assertEqual(luis["reason"], motivo_luis)
        # Ipiales es el municipio de Luis: «no envía a Ipiales» si su tarifa local está vacía
        envios(self.luis, origin_municipality=IPIALES, rate_local=None)
        d = direccion(self.buyer, municipality=IPIALES)
        r = self.client.post(COTIZAR, {"address_id": str(d.id)}, format="json")
        self.assertEqual(self._opcion(self._grupo(r.data, self.luis), "ENVIO")["reason"], "Este artista no envía a Ipiales.")
        envios(self.luis, rate_national=None)
        d = direccion(self.buyer, municipality=CALI)
        r = self.client.post(COTIZAR, {"address_id": str(d.id)}, format="json")
        self.assertEqual(
            self._opcion(self._grupo(r.data, self.luis), "ENVIO")["reason"], "Este artista no envía al resto de Colombia."
        )
        envios(self.luis, ships=False)
        r = self.client.post(COTIZAR, {"address_id": str(d.id)}, format="json")
        self.assertEqual(
            self._opcion(self._grupo(r.data, self.luis), "ENVIO")["reason"], "Este artista no envía por transportadora."
        )

    def test_con_la_entrega_elegida_da_el_envio_y_el_total(self):
        envios(self.ana)
        envios(self.luis)
        d = direccion(self.buyer, municipality=IPIALES)
        body = {
            "address_id": str(d.id),
            "deliveries": [
                {"artist_id": str(self.ana.id), "method": "ENVIO"},
                {"artist_id": str(self.luis.id), "method": "RECOGER"},
            ],
        }
        r = self.client.post(COTIZAR, body, format="json")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.data["shipping_total"], "15000.00")
        self.assertEqual(r.data["total"], "195000.00")
        self.assertEqual(self._grupo(r.data, self.ana)["selected"], "ENVIO")
        self.assertEqual(self._grupo(r.data, self.luis)["shipping_cost"], "0.00")

    def test_rechaza_una_entrega_que_falta_o_no_esta_disponible(self):
        envios(self.ana)
        envios(self.luis, pickup=False)
        r = self.client.post(COTIZAR, {"deliveries": [{"artist_id": str(self.ana.id), "method": "RECOGER"}]}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["detail"], "Elige cómo recibir las obras de Luis Botina.")
        r = self.client.post(COTIZAR, entrega([self.ana, self.luis]), format="json")
        self.assertEqual(r.data["detail"], "Luis Botina: Este artista no ofrece recoger en persona.")
        r = self.client.post(
            COTIZAR,
            {"deliveries": [{"artist_id": str(self.ana.id), "method": "ENVIO"}, {"artist_id": str(self.ana.id), "method": "RECOGER"}]},
            format="json",
        )
        self.assertEqual(r.data["deliveries"], ["Elige una sola forma de entrega por artista."])

    def test_no_usa_la_direccion_ajena_ni_cotiza_un_carrito_vacio(self):
        ajena = direccion(UserFactory())
        r = self.client.post(COTIZAR, {"address_id": str(ajena.id)}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["detail"], "La dirección no existe.")
        CartItem.objects.all().delete()
        r = self.client.post(COTIZAR, {}, format="json")
        self.assertEqual(r.data["detail"], "El carrito está vacío.")

    def test_cotiza_sin_una_consulta_por_obra(self):
        envios(self.ana)
        envios(self.luis)
        for _ in range(4):
            CartItem.objects.create(cart=self.buyer.cart, artwork=ArtworkFactory(artist=self.ana, status=Artwork.Status.DISPONIBLE))
        # El carrito y sus obras con artista, cuenta y «Envíos» en una sola consulta
        with self.assertNumQueries(2):
            MarketplaceService.quote(user=self.buyer)


class CheckoutConEntregaTests(CarritoConEntregaBase):
    def setUp(self):
        super().setUp()
        envios(self.ana)
        envios(self.luis)
        self.casa = direccion(self.buyer, municipality=CALI)

    def _body(self, total):
        return {
            "address_id": str(self.casa.id),
            "deliveries": [
                {"artist_id": str(self.ana.id), "method": "ENVIO"},
                {"artist_id": str(self.luis.id), "method": "RECOGER"},
            ],
            "expected_total": total,
        }

    def test_la_orden_cobra_el_envio_y_guarda_una_copia_de_la_entrega(self):
        r = self.client.post(CHECKOUT, self._body("205000.00"), format="json")
        self.assertEqual(r.status_code, 201, r.data)
        self.assertEqual(r.data["total_amount"], "205000.00")
        order = Order.objects.get(id=r.data["order_id"])
        envio = order.shipments.get(seller=self.ana.user)
        self.assertEqual(
            (envio.method, envio.zone, envio.cost, envio.artist_name, envio.dispatch_days),
            ("ENVIO", "NACIONAL", Decimal("25000.00"), "Ana Pérez", 5),
        )
        self.assertEqual(
            (envio.recipient_name, envio.recipient_phone, envio.municipality, envio.municipality_name,
             envio.department_name, envio.address_line, envio.neighborhood, envio.instructions),
            ("Carmen Rosero", "300 123 4567", CALI, "Santiago de Cali", "Valle del Cauca", "Carrera 27 # 14-50", "Las Cuadras",
             "Timbre del segundo piso"),
        )
        recoger = order.shipments.get(seller=self.luis.user)
        self.assertEqual((recoger.method, recoger.zone, recoger.cost), ("RECOGER", "", Decimal("0.00")))
        self.assertEqual(recoger.pickup_address, "Taller de la calle 18 # 25-40, Pasto")
        self.assertEqual(recoger.pickup_schedule, "Lunes a viernes, de 9 a. m. a 5 p. m.")
        self.assertEqual(recoger.address_line, "")
        self.assertEqual(recoger.status, Shipment.Status.POR_DESPACHAR)
        self.assertIsNone(recoger.dispatch_due_date)
        self.assertIn("Ana Pérez", str(envio))
        # La copia no cambia si la persona edita su libreta o el artista sus tarifas
        self.casa.address_line = "Otra dirección"
        self.casa.save()
        envios(self.ana, rate_national=Decimal("99000.00"))
        envio.refresh_from_db()
        self.assertEqual((envio.address_line, envio.cost), ("Carrera 27 # 14-50", Decimal("25000.00")))

    def test_si_el_total_cambio_responde_409_con_el_nuevo_y_no_reserva_nada(self):
        r = self.client.post(CHECKOUT, self._body("180000.00"), format="json")
        self.assertEqual(r.status_code, 409)
        self.assertEqual(r.data["total"], "205000.00")
        self.assertEqual(r.data["detail"], "El total cambió desde que lo revisaste. Revisa el resumen antes de pagar.")
        self.assertFalse(Order.objects.exists())
        self.assertEqual(CartItem.objects.count(), 2)
        self.cuadro.refresh_from_db()
        self.assertEqual(self.cuadro.status, Artwork.Status.DISPONIBLE)

    def test_un_cliente_viejo_sin_la_entrega_recibe_un_mensaje_claro(self):
        r = self.client.post(CHECKOUT, {"order_type": "COMPRA_DIRECTA"}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["detail"], "Elige cómo recibir tus obras antes de pagar. Si usas la app, actualízala.")
        self.assertFalse(Order.objects.exists())

    def test_el_envio_sin_direccion_no_se_puede_elegir(self):
        body = self._body("205000.00")
        del body["address_id"]
        r = self.client.post(CHECKOUT, body, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["detail"], "Ana Pérez: Elige una dirección para calcular el envío.")

    def test_el_comprador_ve_sus_envios_y_el_artista_solo_el_suyo_sin_el_codigo(self):
        order = Order.objects.get(id=self.client.post(CHECKOUT, self._body("205000.00"), format="json").data["order_id"])
        Shipment.objects.filter(order=order).update(pickup_code="ABC234")
        r = self.client.get(f"/api/v1/marketplace/orders/{order.id}/")
        envios_orden = {e["artist_name"]: e for e in r.data["shipments"]}
        self.assertEqual(envios_orden["Luis Botina"]["pickup_code"], "ABC234")
        self.assertEqual(envios_orden["Ana Pérez"]["method_display"], "Envío por transportadora")
        self.assertEqual(envios_orden["Ana Pérez"]["status_display"], "Por despachar")
        # El punto de entrega del artista (a veces su casa) no se ve sin pagar
        self.assertIsNone(envios_orden["Luis Botina"]["pickup_address"])
        self.assertIsNone(envios_orden["Luis Botina"]["pickup_schedule"])
        Order.objects.filter(id=order.id).update(status=Order.Status.PAGADO)
        r = self.client.get("/api/v1/marketplace/orders/")
        recoger = next(e for e in r.data["results"][0]["shipments"] if e["artist_name"] == "Luis Botina")
        self.assertEqual(recoger["pickup_address"], "Taller de la calle 18 # 25-40, Pasto")
        self.assertEqual(recoger["pickup_schedule"], "Lunes a viernes, de 9 a. m. a 5 p. m.")
        self.client.force_authenticate(self.luis.user)
        venta = self.client.get("/api/v1/marketplace/sales/").data["results"][0]
        self.assertEqual(venta["shipment"]["artist_name"], "Luis Botina")
        self.assertNotIn("pickup_code", venta["shipment"])
        self.assertEqual(venta["shipment"]["pickup_address"], "Taller de la calle 18 # 25-40, Pasto")

    def test_una_venta_de_antes_de_la_entrega_no_trae_envio(self):
        order = Order.objects.create(buyer=self.buyer, total_amount=Decimal("80000.00"), status=Order.Status.PAGADO)
        OrderItem.objects.create(order=order, artwork=self.vasija, price=Decimal("80000.00"))
        self.client.force_authenticate(self.luis.user)
        venta = self.client.get("/api/v1/marketplace/sales/").data["results"][0]
        self.assertIsNone(venta["shipment"])


@override_settings(WOMPI_INTEGRITY_KEY="integridad", WOMPI_PUBLIC_KEY="publica", WOMPI_EVENTS_SECRET="eventos")
class PagoConEntregaTests(CarritoConEntregaBase):
    def setUp(self):
        super().setUp()
        envios(self.ana)
        envios(self.luis)
        self.casa = direccion(self.buyer, municipality=PASTO)

    def test_al_pagarse_corre_el_plazo_de_despacho_y_nace_el_codigo_para_recoger(self):
        body = {
            "address_id": str(self.casa.id),
            "deliveries": [
                {"artist_id": str(self.ana.id), "method": "ENVIO"},
                {"artist_id": str(self.luis.id), "method": "RECOGER"},
            ],
            "expected_total": "188000.00",
        }
        order_id = self.client.post(CHECKOUT, body, format="json").data["order_id"]
        r = self.client.post(PAGAR, {"order_id": order_id}, format="json")
        self.assertEqual(r.data["amount_in_cents"], 18800000)
        evento = signed_wompi_event(
            {"id": "wompi-1", "status": "APPROVED", "reference": order_id, "amount_in_cents": 18800000,
             "currency": "COP", "payment_method_type": "CARD"},
            secret="eventos",
        )
        with patch("services.shipping_service.timezone.localdate", return_value=timezone.datetime(2026, 12, 4).date()):
            self.assertEqual(self.client.post(WEBHOOK, evento, format="json").status_code, 200)
        order = Order.objects.get(id=order_id)
        self.assertEqual(order.status, Order.Status.PAGADO)
        envio = order.shipments.get(seller=self.ana.user)
        # Viernes 4-dic + 5 hábiles (7, 9, 10, 11 y 14), sin el festivo del martes 8: el lunes 14
        self.assertEqual(envio.dispatch_due_date, timezone.datetime(2026, 12, 14).date())
        self.assertEqual(envio.pickup_code, "")
        recoger = order.shipments.get(seller=self.luis.user)
        self.assertRegex(recoger.pickup_code, r"^[A-HJKMNP-Z2-9]{6}$")

    def test_reabrir_el_pago_solo_reutiliza_el_intento_del_mismo_total(self):
        order = Order.objects.create(buyer=self.buyer, total_amount=Decimal("100000.00"))
        OrderItem.objects.create(order=order, artwork=self.cuadro, price=Decimal("100000.00"))
        Shipment.objects.create(order=order, seller=self.ana.user, method="RECOGER")
        viejo = Transaction.objects.create(order=order, amount=Decimal("90000.00"), status=Transaction.Status.PENDIENTE)
        self.client.post(PAGAR, {"order_id": str(order.id)}, format="json")
        nuevo = Transaction.objects.exclude(id=viejo.id).get(order=order)
        self.assertEqual(nuevo.amount, Decimal("100000.00"))
        self.client.post(PAGAR, {"order_id": str(order.id)}, format="json")
        self.assertEqual(Transaction.objects.filter(order=order).count(), 2)


@override_settings(WOMPI_INTEGRITY_KEY="integridad", WOMPI_PUBLIC_KEY="publica", WOMPI_EVENTS_SECRET="eventos",
                   PILOT_PICKUP_POINT="Punto de prueba del piloto")
class ObrasDePruebaDelPilotoTests(CarritoConEntregaBase):
    """V-0037 (I): la obra de prueba de la T5 se recoge en el punto de prueba, aunque el artista no tenga «Envíos»."""

    def setUp(self):
        super().setUp()
        Artwork.objects.filter(pk=self.cuadro.pk).update(is_pilot_test=True)

    def test_solo_se_recoge_gratis_en_el_punto_de_prueba(self):
        r = self.client.post(COTIZAR, {}, format="json")
        ana = self._grupo(r.data, self.ana)
        self.assertEqual((ana["dispatch_days"], ana["pilot_test"]), (1, True))
        self.assertEqual(
            self._opcion(ana, "ENVIO"),
            {"method": "ENVIO", "available": False, "cost": None, "zone": "",
             "reason": "Las obras de prueba del piloto se recogen en persona."},
        )
        self.assertEqual(
            self._opcion(ana, "RECOGER"),
            {"method": "RECOGER", "available": True, "cost": "0.00", "zone": "", "reason": ""},
        )
        # Lo que no es de prueba sigue sus reglas
        luis = self._grupo(r.data, self.luis)
        self.assertFalse(luis["pilot_test"])
        self.assertEqual(self._opcion(luis, "RECOGER")["reason"], "Este artista aún no configura sus envíos.")

    def test_en_el_piloto_no_se_mezcla_con_una_obra_real(self):
        sesion = PilotGuide.create(profile="Comprador", client="Web", created_by=None)
        sesion.participant = self.buyer
        sesion.save(update_fields=["participant"])
        envios(self.luis)
        body = {"deliveries": [{"artist_id": str(self.ana.id), "method": "RECOGER"},
                               {"artist_id": str(self.luis.id), "method": "RECOGER"}],
                "expected_total": "180000.00"}
        r = self.client.post(CHECKOUT, body, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["detail"], pilot_purchase.EN_EL_PILOTO)
        self.assertFalse(Order.objects.exists())

    def test_si_el_artista_tambien_vende_una_obra_real_en_el_carrito_siguen_sus_envios(self):
        otra = ArtworkFactory(artist=self.ana, price=Decimal("50000.00"), status=Artwork.Status.DISPONIBLE)
        CartItem.objects.create(cart=MarketplaceService.get_or_create_cart(user=self.buyer), artwork=otra)
        envios(self.ana, pickup=False)
        ana = self._grupo(self.client.post(COTIZAR, {}, format="json").data, self.ana)
        self.assertEqual((ana["dispatch_days"], ana["pilot_test"]), (5, False))
        self.assertEqual(self._opcion(ana, "RECOGER")["reason"], "Este artista no ofrece recoger en persona.")

    def _comprar_y_pagar(self):
        """La compra de la T5, sin dirección, pagada con el webhook de Wompi."""
        CartItem.objects.filter(artwork=self.vasija).delete()
        envios(self.ana, pickup=False)
        sesion = PilotGuide.create(profile="Comprador", client="Web", created_by=None)
        sesion.participant = self.buyer
        sesion.save(update_fields=["participant"])
        body = {"deliveries": [{"artist_id": str(self.ana.id), "method": "RECOGER"}], "expected_total": "100000.00"}
        r = self.client.post(CHECKOUT, body, format="json")
        self.assertEqual(r.status_code, 201, r.data)
        order = Order.objects.get(id=r.data["order_id"])
        self.assertTrue(order.is_pilot_test)
        envio = order.shipments.get()
        self.assertEqual(
            (envio.method, envio.cost, envio.dispatch_days, envio.pickup_address, envio.pickup_schedule, envio.address_line),
            ("RECOGER", Decimal("0.00"), 1, "Punto de prueba del piloto", "", ""),
        )
        self.client.post(PAGAR, {"order_id": str(order.id)}, format="json")
        evento = signed_wompi_event(
            {"id": "wompi-piloto", "status": "APPROVED", "reference": str(order.id), "amount_in_cents": 10000000,
             "currency": "COP", "payment_method_type": "CARD"},
            secret="eventos",
        )
        self.assertEqual(self.client.post(WEBHOOK, evento, format="json").status_code, 200)
        order.refresh_from_db()
        return order

    def test_la_compra_de_prueba_no_pide_direccion_y_al_pagarse_cuenta_para_la_t5(self):
        order = self._comprar_y_pagar()
        self.assertEqual(order.status, Order.Status.PAGADO)
        self.assertRegex(order.shipments.get().pickup_code, r"^[A-HJKMNP-Z2-9]{6}$")
        # Nada real: ni liquidación (no sale en «Pagos a artistas») ni aviso de venta al artista
        self.assertFalse(Payout.objects.filter(order=order).exists())
        self.assertFalse(NotificationLog.objects.filter(notification_type="ARTWORK_SOLD").exists())
        t5 = PilotService.evidence_for(email=self.buyer.email, since=order.created_at - timedelta(minutes=1))["tasks"]["T5"]
        self.assertTrue(t5["ok"], t5)

    def test_la_compra_de_prueba_dice_que_es_de_prueba_y_no_tiene_reclamos(self):
        order = self._comprar_y_pagar()
        envio = order.shipments.get()
        r = self.client.get(f"/api/v1/marketplace/orders/{order.id}/")
        self.assertTrue(r.data["is_pilot_test"])
        self.assertEqual(r.data["shipments"][0]["claim_reasons"], [])
        r = self.client.post(f"/api/v1/shipping/shipments/{envio.id}/claim/", {"reason": "CANCELAR"}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["detail"], "Las compras de prueba del piloto no tienen reclamos.")
        self.assertFalse(Claim.objects.exists())
        self.assertEqual(Shipment.objects.get(id=envio.id).status, Shipment.Status.POR_DESPACHAR)
        # A la artista no le sale en «Mis ventas» ni, por eso, en «Pedidos por entregar»
        self.client.force_authenticate(self.ana.user)
        self.assertEqual(self.client.get("/api/v1/marketplace/sales/").data["results"], [])

    def test_la_compra_de_prueba_no_frena_eliminar_la_cuenta(self):
        # El envío de prueba queda «Por despachar» para siempre: no cuenta como pendiente (Ley 1581, Términos §3)
        order = self._comprar_y_pagar()
        artista = self.ana.user
        self.assertEqual((pendientes(self.buyer), pendientes(artista)), ([], []))
        r = self.client.delete("/api/v1/auth/delete-account/", {"password": "Test1234!"}, format="json")
        self.assertEqual(r.status_code, 204, r.data)
        self.client.force_authenticate(artista)
        r = self.client.delete("/api/v1/auth/delete-account/", {"password": "Test1234!"}, format="json")
        self.assertEqual(r.status_code, 204, r.data)
        self.assertFalse(User.objects.filter(id__in=[self.buyer.id, artista.id]).exists())
        self.assertTrue(Order.objects.filter(id=order.id).exists())


class EntregaDeSubastaTests(APITestCase):
    def setUp(self):
        self.ana = ArtistProfileFactory(artistic_name="Ana Pérez")
        envios(self.ana)
        self.winner = UserFactory()
        self.casa = direccion(self.winner, municipality=IPIALES)
        ahora = timezone.now()
        obra = ArtworkFactory(artist=self.ana, status=Artwork.Status.EN_SUBASTA)
        self.auction = Auction.objects.create(
            artwork=obra, seller=self.ana.user, base_price=Decimal("100000.00"), current_price=Decimal("100000.00"),
            starts_at=ahora - timedelta(hours=1), ends_at=ahora + timedelta(hours=1), status=Auction.Status.ACTIVA,
        )
        AuctionService.place_bid(auction=self.auction, bidder=self.winner, amount=Decimal("150000.00"))
        AuctionService.close_auction(auction=self.auction, actor=self.ana.user)
        self.order = Order.objects.get(order_type=Order.Type.SUBASTA)
        self.url = f"/api/v1/marketplace/orders/{self.order.id}/"
        self.client.force_authenticate(self.winner)

    def _entrega(self, method="ENVIO", total="165000.00"):
        return self.client.put(f"{self.url}delivery/", entrega([self.ana], method, self.casa, total), format="json")

    def test_cotiza_la_puja_ganadora_mas_el_envio(self):
        r = self.client.post(f"{self.url}quote/", {"address_id": str(self.casa.id)}, format="json")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.data["items_total"], "150000.00")
        envio = next(o for o in r.data["groups"][0]["options"] if o["method"] == "ENVIO")
        self.assertEqual((envio["zone"], envio["cost"]), ("DEPARTAMENTO", "15000.00"))

    def test_elegir_la_entrega_suma_el_envio_y_se_puede_cambiar_antes_de_pagar(self):
        r = self._entrega()
        self.assertEqual(r.status_code, 200, r.data)
        self.assertEqual(r.data["total_amount"], "165000.00")
        self.assertEqual(r.data["shipments"][0]["municipality_name"], "Ipiales")
        r = self._entrega("RECOGER", "150000.00")
        self.assertEqual(r.data["total_amount"], "150000.00")
        self.assertEqual(Shipment.objects.get(order=self.order).method, "RECOGER")

    def test_si_el_total_cambio_responde_409(self):
        r = self._entrega(total="150000.00")
        self.assertEqual(r.status_code, 409)
        self.assertEqual(r.data["total"], "165000.00")
        self.assertFalse(Shipment.objects.exists())

    def test_recien_abierto_el_pago_la_entrega_no_cambia_por_un_rato(self):
        # La ventana de Wompi abierta cobraría el total anterior (V-0037)
        self._entrega()
        self.assertEqual(self.client.post(PAGAR, {"order_id": str(self.order.id)}, format="json").status_code, 201)
        r = self._entrega("RECOGER", "150000.00")
        self.assertEqual(r.status_code, 409)
        self.assertEqual(
            r.data["detail"],
            "Abriste el pago de esta orden hace poco. Para que no se cobre el total anterior, puedes cambiar la entrega "
            "30 minutos después de abrirlo, o terminar el pago con la entrega que elegiste.",
        )
        # Pasado el rato se cambia; reabrir el pago vuelve a fijarla
        Transaction.objects.filter(order=self.order).update(updated_at=timezone.now() - timedelta(minutes=31))
        self.assertEqual(self._entrega("RECOGER", "150000.00").status_code, 200)
        self.client.post(PAGAR, {"order_id": str(self.order.id)}, format="json")
        Transaction.objects.filter(order=self.order).update(updated_at=timezone.now() - timedelta(minutes=31))
        self.client.post(PAGAR, {"order_id": str(self.order.id)}, format="json")
        self.assertEqual(self._entrega().status_code, 409)

    def test_con_un_pago_en_curso_no_se_cambia(self):
        self._entrega()
        Transaction.objects.create(order=self.order, amount=Decimal("165000.00"), wompi_transaction_id="wompi-9",
                                   status=Transaction.Status.PENDIENTE)
        r = self._entrega("RECOGER", "150000.00")
        self.assertEqual(r.status_code, 409)
        self.assertEqual(
            r.data["detail"],
            "Ya iniciaste el pago de esta orden: espera a que Wompi lo confirme o lo rechace para cambiar la entrega.",
        )
        self.order.refresh_from_db()
        self.assertEqual(self.order.total_amount, Decimal("165000.00"))

    def test_solo_la_orden_propia_de_subasta_por_pagar_y_en_plazo(self):
        r = self.client.post(f"{self.url}quote/", {}, format="json")
        self.assertEqual(r.status_code, 200)
        self.client.force_authenticate(UserFactory())
        self.assertEqual(self._entrega().status_code, 404)
        self.assertEqual(self.client.post(f"{self.url}quote/", {}, format="json").status_code, 404)
        self.client.force_authenticate(self.winner)
        Order.objects.filter(id=self.order.id).update(payment_due_at=timezone.now() - timedelta(minutes=1))
        r = self._entrega()
        self.assertEqual((r.status_code, r.data["detail"]), (400, "El plazo para pagar esta orden venció."))
        Order.objects.filter(id=self.order.id).update(status=Order.Status.CANCELADO)
        self.assertEqual(self._entrega().data["detail"], "La orden no está en estado PENDIENTE.")
        Order.objects.filter(id=self.order.id).update(order_type=Order.Type.COMPRA_DIRECTA)
        Shipment.objects.create(order=self.order, seller=self.ana.user, method="RECOGER")
        self.assertEqual(self._entrega().data["detail"], "La entrega de una compra se elige en el carrito.")
        r = self.client.post(f"{self.url}quote/", {}, format="json")
        self.assertEqual((r.status_code, r.data["detail"]), (400, "La entrega de una compra se elige en el carrito."))


@override_settings(WOMPI_INTEGRITY_KEY="integridad", WOMPI_PUBLIC_KEY="publica")
class CompraDeAntesDeLaEntregaTests(APITestCase):
    """Una compra directa hecha con la 1.14.x y por pagar al desplegar nació sin entrega: se elige en su orden."""

    def test_elige_la_entrega_en_la_orden_y_ya_se_puede_pagar(self):
        ana = ArtistProfileFactory(artistic_name="Ana Pérez")
        envios(ana)
        buyer = UserFactory()
        casa = direccion(buyer, municipality=IPIALES)
        obra = ArtworkFactory(artist=ana, price=Decimal("100000.00"), status=Artwork.Status.INACTIVA)
        order = Order.objects.create(buyer=buyer, total_amount=Decimal("100000.00"),
                                     payment_due_at=timezone.now() + timedelta(hours=1))
        OrderItem.objects.create(order=order, artwork=obra, seller=ana.user, price=Decimal("100000.00"))
        self.client.force_authenticate(buyer)
        url = f"/api/v1/marketplace/orders/{order.id}/"
        r = self.client.post(PAGAR, {"order_id": str(order.id)}, format="json")
        self.assertEqual(r.data["detail"], "Elige cómo recibir tu obra antes de pagar.")
        r = self.client.post(f"{url}quote/", {"address_id": str(casa.id)}, format="json")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.data["items_total"], "100000.00")
        r = self.client.put(f"{url}delivery/", entrega([ana], "ENVIO", casa, "115000.00"), format="json")
        self.assertEqual(r.status_code, 200, r.data)
        self.assertEqual(r.data["total_amount"], "115000.00")
        r = self.client.post(PAGAR, {"order_id": str(order.id)}, format="json")
        self.assertEqual((r.status_code, r.data["amount_in_cents"]), (201, 11500000))


class EnvioDeOrdenCerradaTests(APITestCase):
    def test_si_la_orden_se_cancela_o_reembolsa_sus_envios_sin_entregar_se_cancelan(self):
        ana, luis = ArtistProfileFactory(), ArtistProfileFactory()
        order = Order.objects.create(buyer=UserFactory(), total_amount=Decimal("100000.00"),
                                     payment_due_at=timezone.now() - timedelta(minutes=1))
        OrderItem.objects.create(order=order, artwork=ArtworkFactory(artist=ana, status=Artwork.Status.INACTIVA),
                                 price=Decimal("100000.00"))
        envio = Shipment.objects.create(order=order, seller=ana.user, method="RECOGER")
        self.assertEqual(MarketplaceService.expire_unpaid_direct_orders(), 1)
        envio.refresh_from_db()
        self.assertEqual(envio.status, Shipment.Status.CANCELADO)
        # Reembolsada: lo entregado se queda entregado
        pagada = Order.objects.create(buyer=UserFactory(), total_amount=Decimal("1.00"), status=Order.Status.PAGADO)
        entregado = Shipment.objects.create(order=pagada, seller=ana.user, method="RECOGER",
                                            status=Shipment.Status.ENTREGADO)
        pendiente = Shipment.objects.create(order=pagada, seller=luis.user, method="RECOGER")
        pagada.status = Order.Status.REEMBOLSADO
        pagada.save(update_fields=["status", "updated_at"])
        entregado.refresh_from_db()
        pendiente.refresh_from_db()
        self.assertEqual((entregado.status, pendiente.status), (Shipment.Status.ENTREGADO, Shipment.Status.CANCELADO))
