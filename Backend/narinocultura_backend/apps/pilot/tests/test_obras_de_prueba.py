"""Obras de prueba del piloto (V-0036): el pago de prueba de Wompi nunca vende una obra real ni deja datos falsos.

- Solo se compran (y sus subastas solo se pujan) dentro de una sesión activa del piloto, y en ella solo se compran esas.
- No salen en el catálogo, las recomendaciones, el asistente ni los avisos a seguidores; sus vistas no cuentan.
- Su venta no crea una liquidación ni avisa al artista, y no cuenta en las cifras del panel ni en las ventas.
- Las marca y desmarca el administrador."""

from datetime import timedelta
from decimal import Decimal

from django.core.cache import cache
from django.test import override_settings
from django.utils import timezone
from rest_framework.test import APITestCase

from apps.artworks.models import Artwork
from apps.auctions.models import Auction, Bid
from apps.marketplace.models import Order, OrderItem
from apps.notifications.models import Notification
from apps.payments.models import Payout, Transaction
from apps.pilot.models import PilotSession
from services import pilot_purchase
from services.ai_service import _platform_context
from services.auction_service import AuctionService
from services.notification_service import NotificationService
from services.pilot_guide_service import PilotGuide
from services.recommendations import recommend_artworks
from tests.envios import con_entrega, entrega, envios
from tests.factories import AdminUserFactory, ArtistProfileFactory, ArtworkFactory, UserFactory
from tests.wompi import signed_wompi_event

CARRITO = "/api/v1/marketplace/cart/items/"
CHECKOUT = "/api/v1/marketplace/checkout/"
PAGAR = "/api/v1/payments/initiate/"
WEBHOOK = "/api/v1/payments/wompi-webhook/"
OBRAS = "/api/v1/artworks/"


def participante(**campos):
    """Una cuenta enlazada a una sesión activa del piloto."""
    user = UserFactory()
    session = PilotGuide.create(profile="Comprador", client="Web", created_by=None)
    session.participant = user
    session.save(update_fields=["participant"])
    PilotSession.objects.filter(pk=session.pk).update(**campos)
    return user


def subasta(obra):
    obra.status = Artwork.Status.EN_SUBASTA
    obra.save(update_fields=["status"])
    ahora = timezone.now()
    return Auction.objects.create(
        artwork=obra,
        seller=obra.artist.user,
        base_price="100000.00",
        current_price="100000.00",
        starts_at=ahora - timedelta(hours=1),
        ends_at=ahora + timedelta(hours=24),
    )


class SesionActivaTests(APITestCase):
    def test_solo_cuenta_la_sesion_que_no_ha_terminado_ni_vencido(self):
        self.assertFalse(pilot_purchase.en_sesion_activa(UserFactory()))
        self.assertTrue(pilot_purchase.en_sesion_activa(participante()))
        self.assertFalse(pilot_purchase.en_sesion_activa(participante(finished_at=timezone.now())))
        self.assertFalse(pilot_purchase.en_sesion_activa(participante(created_at=timezone.now() - timedelta(hours=13))))

    def test_sin_sesion_iniciada_no_hay_piloto(self):
        from django.contrib.auth.models import AnonymousUser

        self.assertFalse(pilot_purchase.en_sesion_activa(AnonymousUser()))


class CompraTests(APITestCase):
    def setUp(self):
        self.prueba = ArtworkFactory(title="Cuy de barro", is_pilot_test=True)
        self.real = ArtworkFactory(title="Volcán Galeras")
        envios(self.prueba.artist)
        envios(self.real.artist)

    def pagar_compra(self, obra):
        return self.client.post(
            CHECKOUT, {"order_type": "COMPRA_DIRECTA", **entrega([obra.artist], total=obra.price)}, format="json"
        )

    def agregar(self, user, obra):
        self.client.force_authenticate(user)
        return self.client.post(CARRITO, {"artwork_id": str(obra.id)}, format="json")

    def test_en_el_piloto_solo_se_compra_la_obra_de_prueba(self):
        user = participante()
        r = self.agregar(user, self.real)
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["detail"], "En la prueba piloto, compra la obra de los datos de la tarea.")
        self.assertEqual(self.agregar(user, self.prueba).status_code, 201)
        r = self.pagar_compra(self.prueba)
        self.assertEqual(r.status_code, 201, r.data)
        self.assertTrue(Order.objects.get(buyer=user).is_pilot_test)

    def test_fuera_del_piloto_la_obra_de_prueba_no_se_compra(self):
        r = self.agregar(UserFactory(), self.prueba)
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["detail"], "Esta obra es de prueba del piloto: solo se compra dentro de una sesión del piloto.")

    def test_una_compra_real_queda_como_real(self):
        user = UserFactory()
        self.assertEqual(self.agregar(user, self.real).status_code, 201)
        self.assertEqual(self.pagar_compra(self.real).status_code, 201)
        self.assertFalse(Order.objects.get(buyer=user).is_pilot_test)

    def test_el_carrito_con_una_obra_real_no_se_paga_si_despues_entra_al_piloto(self):
        # La obra quedó en el carrito antes de enlazar la cuenta a la sesión
        user = UserFactory()
        self.assertEqual(self.agregar(user, self.real).status_code, 201)
        session = PilotGuide.create(profile="Comprador", client="Web", created_by=None)
        session.participant = user
        session.save(update_fields=["participant"])
        r = self.client.post(CHECKOUT, {"order_type": "COMPRA_DIRECTA"}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["detail"], "En la prueba piloto, compra la obra de los datos de la tarea.")

    def test_al_pagar_tambien_se_revisa(self):
        # Una orden real creada antes de entrar al piloto no se paga desde él
        user = UserFactory()
        orden = Order.objects.create(buyer=user, total_amount=self.real.price)
        OrderItem.objects.create(order=orden, artwork=self.real, price=self.real.price)
        con_entrega(orden)
        session = PilotGuide.create(profile="Comprador", client="Web", created_by=None)
        session.participant = user
        session.save(update_fields=["participant"])
        self.client.force_authenticate(user)
        r = self.client.post(PAGAR, {"order_id": str(orden.id)}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["detail"], "En la prueba piloto, compra la obra de los datos de la tarea.")
        # Un renglón sin obra (se borró) no cuenta
        OrderItem.objects.filter(order=orden).update(artwork=None)
        self.assertEqual(self.client.post(PAGAR, {"order_id": str(orden.id)}, format="json").status_code, 201)


class PujaTests(APITestCase):
    def setUp(self):
        self.de_prueba = subasta(ArtworkFactory(title="Ruana de lana", is_pilot_test=True))
        self.real = subasta(ArtworkFactory(title="Volcán Galeras"))

    def pujar(self, user, auction):
        self.client.force_authenticate(user)
        return self.client.post(f"/api/v1/auctions/{auction.id}/bid/", {"amount": "150000"}, format="json")

    def test_en_el_piloto_solo_se_puja_en_la_subasta_de_prueba(self):
        user = participante()
        r = self.pujar(user, self.real)
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["detail"], "En la prueba piloto, puja en la subasta de los datos de la tarea.")
        self.assertEqual(self.pujar(user, self.de_prueba).status_code, 201)

    def test_fuera_del_piloto_no_se_puja_en_la_subasta_de_prueba(self):
        r = self.pujar(UserFactory(), self.de_prueba)
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["detail"], "Esta subasta es de prueba del piloto: solo se puja dentro de una sesión del piloto.")
        self.assertEqual(self.pujar(UserFactory(), self.real).status_code, 201)

    def test_la_orden_del_ganador_de_una_subasta_de_prueba_queda_de_prueba(self):
        orden = AuctionService._create_order(self.de_prueba, buyer_id=UserFactory().id, amount=Decimal("150000"))
        self.assertTrue(orden.is_pilot_test)
        self.assertFalse(AuctionService._create_order(self.real, buyer_id=UserFactory().id, amount=Decimal("1")).is_pilot_test)


@override_settings(PLATFORM_COMMISSION_PERCENT="10")
class VentaDePruebaTests(APITestCase):
    def setUp(self):
        self.artista = ArtistProfileFactory(artistic_name="Equipo del piloto")
        self.obra = ArtworkFactory(artist=self.artista, title="Cuy de barro", price=Decimal("90000.00"), is_pilot_test=True)

    def pagar(self, orden):
        tx = {
            "id": f"wompi-{orden.id}",
            "status": "APPROVED",
            "reference": str(orden.id),
            "amount_in_cents": int(orden.total_amount * 100),
            "currency": "COP",
            "payment_method_type": "CARD",
        }
        self.assertEqual(self.client.post(WEBHOOK, signed_wompi_event(tx), format="json").status_code, 200)

    def orden(self, obra, *, de_prueba):
        precio = Decimal(str(obra.price))
        orden = Order.objects.create(buyer=UserFactory(), total_amount=precio, is_pilot_test=de_prueba)
        OrderItem.objects.create(order=orden, artwork=obra, price=precio)
        Transaction.objects.create(order=orden, amount=precio, currency="COP", status=Transaction.Status.PENDIENTE)
        return orden

    def test_no_crea_liquidacion_ni_avisa_al_artista_pero_la_orden_queda_pagada(self):
        orden = self.orden(self.obra, de_prueba=True)
        self.pagar(orden)
        orden.refresh_from_db()
        self.obra.refresh_from_db()
        self.assertEqual((orden.status, self.obra.status), (Order.Status.PAGADO, Artwork.Status.VENDIDA))
        self.assertFalse(Payout.objects.exists())
        self.assertFalse(Notification.objects.filter(recipient=self.artista.user, notification_type="ARTWORK_SOLD").exists())

    def test_una_venta_real_si_crea_la_liquidacion(self):
        real = ArtworkFactory(artist=self.artista, price=Decimal("100000.00"))
        self.pagar(self.orden(real, de_prueba=False))
        self.assertEqual(Payout.objects.get().net_amount, Decimal("90000.00"))

    def test_no_cuenta_en_las_ventas_del_artista(self):
        real = ArtworkFactory(artist=self.artista, title="Volcán Galeras")
        self.pagar(self.orden(self.obra, de_prueba=True))
        self.pagar(self.orden(real, de_prueba=False))
        self.client.force_authenticate(self.artista.user)
        ventas = self.client.get("/api/v1/marketplace/sales/").data
        filas = ventas["results"] if isinstance(ventas, dict) else ventas
        self.assertEqual(len(filas), 1)

    def test_no_cuenta_en_las_cifras_del_panel(self):
        ArtworkFactory(title="Real")
        Artwork.objects.create(artist=self.artista, title="Pendiente de prueba", price=1, is_pilot_test=True)
        self.pagar(self.orden(self.obra, de_prueba=True))
        self.client.force_authenticate(AdminUserFactory())
        cifras = self.client.get("/api/v1/admin/metrics/").data
        self.assertEqual(
            (cifras["total_artworks"], cifras["artworks_pending"], cifras["orders_total"], cifras["total_transactions"]),
            (1, 0, 0, 0),
        )
        self.assertEqual(cifras["revenue_last_30_days"], "0")


class FueraDeLaVitrinaTests(APITestCase):
    def setUp(self):
        cache.clear()
        self.artista = ArtistProfileFactory(slug="equipo-piloto")
        self.prueba = ArtworkFactory(artist=self.artista, title="Cuy de barro", is_pilot_test=True)
        self.real = ArtworkFactory(artist=self.artista, title="Volcán Galeras")

    def titulos(self, url, user=None):
        self.client.force_authenticate(user)
        datos = self.client.get(url).data
        return {o["title"] for o in (datos["results"] if isinstance(datos, dict) else datos)}

    def test_no_sale_en_el_catalogo_ni_en_el_perfil_publico_del_artista(self):
        self.assertEqual(self.titulos(OBRAS), {"Volcán Galeras"})
        self.assertEqual(self.titulos(OBRAS, UserFactory()), {"Volcán Galeras"})
        self.assertEqual(self.titulos(f"{OBRAS}?artist=equipo-piloto"), {"Volcán Galeras"})
        # El artista del equipo sí la ve en las suyas, y el administrador en «Obras» del panel
        self.assertEqual(self.titulos(f"{OBRAS}?artist=equipo-piloto", self.artista.user), {"Volcán Galeras", "Cuy de barro"})
        self.assertEqual(self.titulos(OBRAS, AdminUserFactory()), {"Volcán Galeras", "Cuy de barro"})
        self.client.force_authenticate(None)
        perfil = self.client.get(f"/api/v1/artists/{self.artista.slug}/").data
        self.assertEqual(perfil["artworks_count"], 1)

    def test_se_abre_con_el_enlace_dice_que_es_de_prueba_y_sus_vistas_no_cuentan(self):
        self.client.force_authenticate(None)
        datos = self.client.get(f"{OBRAS}{self.prueba.id}/").data
        self.assertTrue(datos["is_pilot_test"])
        self.assertEqual(datos["views_count"], 0)
        self.prueba.refresh_from_db()
        self.assertEqual(self.prueba.views_count, 0)
        self.assertFalse(self.client.get(f"{OBRAS}{self.real.id}/").data["is_pilot_test"])
        self.real.refresh_from_db()
        self.assertEqual(self.real.views_count, 1)

    def test_no_sale_en_las_recomendaciones_ni_en_el_asistente(self):
        self.assertEqual({r.item.title for r in recommend_artworks(UserFactory())}, {"Volcán Galeras"})
        contexto = _platform_context()
        self.assertIn("Volcán Galeras", contexto)
        self.assertNotIn("Cuy de barro", contexto)

    def test_fuera_del_piloto_no_sale_en_favoritos(self):
        from apps.marketplace.models import Favorite

        def favoritos(user):
            self.client.force_authenticate(user)
            return {f["title"] for f in self.client.get("/api/v1/marketplace/favorites/").data}

        # La guardó antes de que la marcaran, o desde el enlace
        quien = UserFactory()
        en_el_piloto = participante()
        for user in (quien, en_el_piloto):
            Favorite.objects.create(user=user, artwork=self.prueba)
            Favorite.objects.create(user=user, artwork=self.real)
        self.assertEqual(favoritos(quien), {"Volcán Galeras"})
        # Quien está en una sesión del piloto sí la ve: es la obra de su tarea
        self.assertEqual(favoritos(en_el_piloto), {"Volcán Galeras", "Cuy de barro"})

    def test_no_se_avisa_a_los_seguidores(self):
        from apps.artists.models import Follow

        Follow.objects.create(follower=UserFactory(), artist=self.artista)
        for obra in (self.prueba, self.real):
            NotificationService.send("ARTWORK_APPROVED", {"artwork_id": str(obra.id), "artwork_title": obra.title})
        avisos = Notification.objects.filter(notification_type="ARTWORK_APPROVED")
        self.assertEqual([a.body for a in avisos], ["«Volcán Galeras» ya está disponible en el catálogo."])


class MarcarObraDePruebaTests(APITestCase):
    def setUp(self):
        self.obra = ArtworkFactory(title="Cuy de barro")
        self.url = f"/api/v1/admin/artworks/{self.obra.id}/pilot-test/"
        self.client.force_authenticate(AdminUserFactory())

    def test_solo_el_administrador_la_marca(self):
        self.client.force_authenticate(UserFactory())
        self.assertEqual(self.client.patch(self.url, {"is_pilot_test": True}, format="json").status_code, 403)

    def test_marca_y_desmarca(self):
        r = self.client.patch(self.url, {"is_pilot_test": True}, format="json")
        self.assertEqual(r.data, {"id": str(self.obra.id), "is_pilot_test": True})
        self.obra.refresh_from_db()
        self.assertTrue(self.obra.is_pilot_test)
        self.assertFalse(self.client.patch(self.url, {"is_pilot_test": False}, format="json").data["is_pilot_test"])

    def test_pide_un_si_o_un_no(self):
        r = self.client.patch(self.url, {"is_pilot_test": "sí"}, format="json")
        self.assertEqual((r.status_code, r.data), (400, {"is_pilot_test": "Indica si es una obra de prueba del piloto."}))

    def test_una_obra_que_no_existe(self):
        r = self.client.patch(f"/api/v1/admin/artworks/{Order().id}/pilot-test/", {"is_pilot_test": True}, format="json")
        self.assertEqual(r.status_code, 404)

    def test_no_cambia_si_una_orden_por_pagar_la_reserva(self):
        orden = Order.objects.create(buyer=UserFactory(), total_amount=self.obra.price)
        OrderItem.objects.create(order=orden, artwork=self.obra, price=self.obra.price)
        r = self.client.patch(self.url, {"is_pilot_test": True}, format="json")
        self.assertEqual(r.status_code, 409)
        self.assertEqual(r.data["detail"], "La obra está reservada en una orden por pagar: espera a que se pague o venza.")

    def test_no_cambia_si_su_subasta_activa_ya_tiene_pujas(self):
        auction = subasta(self.obra)
        # Sin pujas se puede marcar: así se prepara la subasta de la T6
        self.assertEqual(self.client.patch(self.url, {"is_pilot_test": True}, format="json").status_code, 200)
        Bid.objects.create(auction=auction, bidder=UserFactory(), amount=Decimal("150000"))
        r = self.client.patch(self.url, {"is_pilot_test": False}, format="json")
        self.assertEqual(r.status_code, 409)
        self.assertEqual(r.data["detail"], "La obra está en una subasta activa con pujas: no se puede cambiar.")
