"""#508 (V-0027): pago de la subasta. Recordatorios, oferta al segundo postor y bloqueo de pujas por no pagar."""
import uuid
from datetime import timedelta
from decimal import Decimal
from unittest.mock import patch

from django.test import override_settings
from django.utils import timezone
from rest_framework.test import APITestCase

from apps.artworks.models import Artwork
from apps.auctions.models import Auction, Bid
from apps.auctions.tasks import expire_unpaid_auction_orders, send_auction_payment_reminders
from apps.marketplace.models import Order, OrderItem
from apps.notifications.models import Notification, NotificationLog
from apps.payments.models import Transaction
from services.auction_service import BIDS_BLOCKED_MESSAGE, AuctionService
from services.notification_emails import auction_not_paid_text, build_notification_email
from services.notification_inbox import build_inbox_items
from tests.factories import AdminUserFactory, ArtistProfileFactory, ArtistUserFactory, ArtworkFactory, UserFactory
from tests.wompi import signed_wompi_event

WEBHOOK = "/api/v1/payments/wompi-webhook/"
REGLA = "Si ganas, tienes 48 horas para pagar. Si no pagas dos subastas ganadas, se bloquean tus pujas."


@override_settings(AUCTION_PAYMENT_HOURS=48)
class PagoDeSubastaBase(APITestCase):
    def setUp(self):
        self.seller = ArtistUserFactory(first_name="Ana")
        self.profile = ArtistProfileFactory(user=self.seller)
        self.winner = UserFactory(first_name="Gabriel")
        self.second = UserFactory(first_name="Sofía")
        self.third = UserFactory()
        self.artwork = ArtworkFactory(artist=self.profile, status=Artwork.Status.EN_SUBASTA, title="Volcán Galeras")
        now = timezone.now()
        self.auction = Auction.objects.create(
            artwork=self.artwork,
            seller=self.seller,
            base_price=Decimal("100000.00"),
            current_price=Decimal("100000.00"),
            starts_at=now - timedelta(hours=1),
            ends_at=now + timedelta(hours=1),
            status=Auction.Status.ACTIVA,
        )

    def _pujar(self, bidder, amount):
        return AuctionService.place_bid(auction=self.auction, bidder=bidder, amount=Decimal(amount))

    def _cerrar(self):
        AuctionService.close_auction(auction=self.auction, actor=self.seller)
        self.auction.refresh_from_db()
        return self.auction.payment_order

    def _ganar_con_segundo(self):
        self._pujar(self.third, "120000")
        self._pujar(self.second, "150000")
        self._pujar(self.second, "160000")
        self._pujar(self.winner, "200000")
        return self._cerrar()

    def _vencer(self, order):
        Order.objects.filter(id=order.id).update(payment_due_at=timezone.now() - timedelta(minutes=1))
        return AuctionService.expire_unpaid_orders()

    def _logs(self, tipo):
        return list(NotificationLog.objects.filter(notification_type=tipo).order_by("created_at"))

    def _webhook(self, order, status="APPROVED"):
        tx = {
            "id": f"wompi-{order.id}",
            "status": status,
            "reference": str(order.id),
            "amount_in_cents": int(order.total_amount * 100),
            "currency": "COP",
            "payment_method_type": "CARD",
        }
        self.assertEqual(self.client.post(WEBHOOK, signed_wompi_event(tx), format="json").status_code, 200)


class RecordatoriosTests(PagoDeSubastaBase):
    def _orden(self, horas, **campos):
        order = self._ganar_con_segundo() if not hasattr(self, "_order") else self._order
        self._order = order
        Order.objects.filter(id=order.id).update(payment_due_at=timezone.now() + timedelta(hours=horas), **campos)
        order.refresh_from_db()
        return order

    def test_a_24_horas_se_recuerda_una_sola_vez(self):
        order = self._orden(20)
        self.assertEqual(AuctionService.send_payment_reminders(), 1)
        self.assertEqual(AuctionService.send_payment_reminders(), 0)
        order.refresh_from_db()
        self.assertIsNotNone(order.reminder_24h_sent_at)
        self.assertIsNone(order.reminder_2h_sent_at)
        (log,) = self._logs("AUCTION_PAYMENT_REMINDER")
        self.assertEqual(log.payload["hours_left"], 24)
        self.assertEqual(log.user, self.winner)
        aviso = Notification.objects.get(notification_type="AUCTION_PAYMENT_REMINDER")
        self.assertEqual(aviso.recipient, self.winner)
        self.assertEqual(aviso.title, "Recuerda pagar tu subasta")
        self.assertTrue(aviso.body.startswith("Te quedan 24 horas para pagar «Volcán Galeras» ($200.000)."))
        self.assertEqual(aviso.data, {"order_id": str(order.id), "url": "/orders"})
        correo = build_notification_email(log)
        self.assertEqual(correo.to, self.winner.email)
        self.assertEqual(correo.subject, "Te quedan 24 horas para pagar tu subasta")
        self.assertEqual(correo.context["name"], "Gabriel")
        self.assertEqual(correo.context["details"][0], ("Valor de la orden", "$200.000"))

    def test_a_2_horas_llega_el_segundo_y_despues_nada_mas(self):
        order = self._orden(20)
        AuctionService.send_payment_reminders()
        self._orden(1)
        self.assertEqual(AuctionService.send_payment_reminders(), 1)
        self.assertEqual(AuctionService.send_payment_reminders(), 0)
        order.refresh_from_db()
        self.assertIsNotNone(order.reminder_2h_sent_at)
        self.assertEqual([log.payload["hours_left"] for log in self._logs("AUCTION_PAYMENT_REMINDER")], [24, 2])

    def test_si_ya_faltan_menos_de_2_horas_solo_va_el_de_2_y_el_de_24_se_da_por_enviado(self):
        order = self._orden(1)
        self.assertEqual(AuctionService.send_payment_reminders(), 1)
        order.refresh_from_db()
        self.assertIsNotNone(order.reminder_24h_sent_at)
        self.assertEqual([log.payload["hours_left"] for log in self._logs("AUCTION_PAYMENT_REMINDER")], [2])

    def test_lejos_del_plazo_vencida_pagada_o_cancelada_no_se_recuerda(self):
        self._orden(30)
        self.assertEqual(AuctionService.send_payment_reminders(), 0)
        self._orden(-1)
        self.assertEqual(AuctionService.send_payment_reminders(), 0)
        for estado in (Order.Status.PAGADO, Order.Status.CANCELADO):
            self._orden(1, status=estado)
            self.assertEqual(AuctionService.send_payment_reminders(), 0)
        Order.objects.create(
            buyer=self.third, total_amount=Decimal("1000"), order_type=Order.Type.COMPRA_DIRECTA,
            payment_due_at=timezone.now() + timedelta(hours=1),
        )
        self.assertEqual(AuctionService.send_payment_reminders(), 0)
        self.assertFalse(self._logs("AUCTION_PAYMENT_REMINDER"))

    def test_si_el_webhook_la_paga_entre_la_consulta_y_el_bloqueo_no_se_recuerda(self):
        order = self._orden(20)
        original_lock = Order.objects.select_for_update

        def pagar_y_bloquear(*args, **kwargs):
            Order.objects.filter(id=order.id).update(status=Order.Status.PAGADO)
            return original_lock(*args, **kwargs)

        with patch.object(Order.objects, "select_for_update", side_effect=pagar_y_bloquear):
            self.assertEqual(AuctionService.send_payment_reminders(), 0)
        self.assertFalse(self._logs("AUCTION_PAYMENT_REMINDER"))

    def test_la_tarea_registra_solo_si_envio_algo(self):
        with self.assertNoLogs("apps.auctions", level="INFO"):
            send_auction_payment_reminders()
        self._orden(20)
        with self.assertLogs("apps.auctions", level="INFO") as registro:
            send_auction_payment_reminders()
        self.assertIn("Sent 1 auction payment reminder(s)", registro.output[0])

    def test_la_tarea_corre_cada_15_minutos(self):
        from django.conf import settings

        tarea = settings.CELERY_BEAT_SCHEDULE["send-auction-payment-reminders"]
        self.assertEqual(tarea["task"], "apps.auctions.tasks.send_auction_payment_reminders")
        self.assertEqual(tarea["schedule"], 900.0)


class SegundoPostorTests(PagoDeSubastaBase):
    def test_si_el_ganador_no_paga_se_ofrece_al_segundo_por_su_puja_mas_alta(self):
        order = self._ganar_con_segundo()
        self.assertEqual(self._vencer(order), 1)
        self.auction.refresh_from_db()
        self.artwork.refresh_from_db()
        offer = self.auction.second_offer_order
        self.assertEqual(self.auction.second_offer_to, self.second)
        self.assertEqual(self.auction.second_offer_status, Auction.SecondOfferStatus.OFRECIDA)
        self.assertEqual(offer.buyer, self.second)
        self.assertEqual(offer.total_amount, Decimal("160000.00"))
        self.assertEqual(offer.order_type, Order.Type.SUBASTA)
        self.assertGreater(offer.payment_due_at, timezone.now() + timedelta(hours=47))
        self.assertEqual([i.artwork_id for i in offer.items.all()], [self.artwork.id])
        self.assertEqual(self.artwork.status, Artwork.Status.INACTIVA)
        # La subasta conserva a su ganador para el historial
        self.assertEqual(self.auction.winner, self.winner)

        (oferta,) = self._logs("AUCTION_SECOND_OFFER")
        self.assertEqual(oferta.user, self.second)
        aviso = Notification.objects.get(notification_type="AUCTION_SECOND_OFFER")
        self.assertEqual(aviso.recipient, self.second)
        self.assertEqual(aviso.title, "Te ofrecemos una obra")
        self.assertEqual(
            aviso.body,
            "Te ofrecemos la obra «Volcán Galeras» por tu puja de $160.000. Tienes 48 horas para pagar. "
            "Si no te interesa, puedes rechazarla.",
        )
        correo = build_notification_email(oferta)
        self.assertEqual(correo.to, self.second.email)
        self.assertEqual(correo.subject, "Te ofrecemos una obra — Volcán Galeras")
        self.assertEqual(correo.context["amount"], "$160.000")
        self.assertEqual(correo.context["hours"], 48)

        (artista,) = self._logs("AUCTION_NOT_PAID")
        self.assertEqual(artista.payload["by"], "GANADOR")
        self.assertEqual(artista.payload["outcome"], "SEGUNDO_POSTOR")
        aviso = Notification.objects.get(notification_type="AUCTION_NOT_PAID")
        self.assertEqual(aviso.recipient, self.seller)
        self.assertEqual(aviso.title, "Tu subasta no se pagó")
        self.assertEqual(aviso.body, "Quien ganó «Volcán Galeras» no pagó a tiempo. Se la ofrecimos al segundo mejor postor.")
        correo = build_notification_email(artista)
        self.assertEqual(correo.to, self.seller.email)
        self.assertEqual(correo.subject, "Tu subasta no se pagó — Volcán Galeras")
        self.assertEqual(correo.context["name"], "Ana")
        self.assertEqual(correo.context["text"], aviso.body)

    def test_si_el_segundo_paga_es_una_venta_de_subasta(self):
        self._vencer(self._ganar_con_segundo())
        self.auction.refresh_from_db()
        offer = self.auction.second_offer_order
        self._webhook(offer)
        offer.refresh_from_db()
        self.auction.refresh_from_db()
        self.artwork.refresh_from_db()
        self.assertEqual(offer.status, Order.Status.PAGADO)
        self.assertEqual(self.artwork.status, Artwork.Status.VENDIDA)
        self.assertEqual(self.auction.second_offer_status, Auction.SecondOfferStatus.PAGADA)
        self.assertTrue(offer.payouts.filter(artist=self.seller).exists())
        self.assertFalse(self._logs("AUCTION_NOT_PAID")[1:])

    def test_no_me_interesa_cancela_su_orden_y_la_obra_vuelve_al_catalogo(self):
        self._vencer(self._ganar_con_segundo())
        self.auction.refresh_from_db()
        offer = self.auction.second_offer_order
        self.client.force_authenticate(self.second)
        r = self.client.post(f"/api/v1/marketplace/orders/{offer.id}/decline-offer/")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.data["status"], "CANCELADO")
        self.assertTrue(r.data["is_second_offer"])
        self.auction.refresh_from_db()
        self.artwork.refresh_from_db()
        self.assertEqual(self.auction.second_offer_status, Auction.SecondOfferStatus.RECHAZADA)
        self.assertEqual(self.artwork.status, Artwork.Status.DISPONIBLE)
        self.second.refresh_from_db()
        self.assertEqual(self.second.unpaid_auction_wins, 0)
        artista = self._logs("AUCTION_NOT_PAID")[-1]
        self.assertEqual(artista.payload["by"], "SEGUNDO_POSTOR")
        self.assertEqual(
            Notification.objects.filter(notification_type="AUCTION_NOT_PAID").latest("created_at").body,
            "El segundo mejor postor no quiso «Volcán Galeras». La obra volvió al catálogo.",
        )
        # Solo se ofrece una vez: ni el tercero recibe la obra, ni se puede rechazar dos veces
        self.assertEqual(len(self._logs("AUCTION_SECOND_OFFER")), 1)
        r = self.client.post(f"/api/v1/marketplace/orders/{offer.id}/decline-offer/")
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["detail"], "Esta oferta ya no está vigente.")

    def test_si_el_segundo_no_paga_vuelve_al_catalogo_sin_incumplimiento(self):
        self._vencer(self._ganar_con_segundo())
        self.auction.refresh_from_db()
        offer = self.auction.second_offer_order
        self.assertEqual(self._vencer(offer), 1)
        offer.refresh_from_db()
        self.auction.refresh_from_db()
        self.artwork.refresh_from_db()
        self.second.refresh_from_db()
        self.assertEqual(offer.status, Order.Status.CANCELADO)
        self.assertEqual(self.auction.second_offer_status, Auction.SecondOfferStatus.VENCIDA)
        self.assertEqual(self.artwork.status, Artwork.Status.DISPONIBLE)
        self.assertEqual(self.second.unpaid_auction_wins, 0)
        self.assertEqual(len(self._logs("AUCTION_SECOND_OFFER")), 1)
        self.assertEqual(
            Notification.objects.filter(notification_type="AUCTION_NOT_PAID").latest("created_at").body,
            "El segundo mejor postor no pagó «Volcán Galeras» a tiempo. La obra volvió al catálogo.",
        )
        # El segundo postor no recibe el aviso de plazo vencido del ganador
        self.assertEqual([log.user for log in self._logs("AUCTION_PAYMENT_EXPIRED")], [self.winner])

    def test_si_wompi_rechaza_el_pago_del_segundo_la_oferta_termina(self):
        self._vencer(self._ganar_con_segundo())
        self.auction.refresh_from_db()
        offer = self.auction.second_offer_order
        self._webhook(offer, status="DECLINED")
        self.auction.refresh_from_db()
        self.artwork.refresh_from_db()
        self.assertEqual(self.auction.second_offer_status, Auction.SecondOfferStatus.VENCIDA)
        self.assertEqual(self.artwork.status, Artwork.Status.DISPONIBLE)
        self.assertEqual(self._logs("AUCTION_NOT_PAID")[-1].payload["by"], "SEGUNDO_POSTOR")

    def test_sin_segundo_postor_la_obra_vuelve_al_catalogo_y_se_avisa_al_artista(self):
        self._pujar(self.winner, "200000")
        self._vencer(self._cerrar())
        self.auction.refresh_from_db()
        self.artwork.refresh_from_db()
        self.assertIsNone(self.auction.second_offer_order)
        self.assertEqual(self.auction.second_offer_status, "")
        self.assertEqual(self.artwork.status, Artwork.Status.DISPONIBLE)
        self.assertEqual(
            Notification.objects.get(notification_type="AUCTION_NOT_PAID").body,
            "Quien ganó «Volcán Galeras» no pagó a tiempo. La obra volvió al catálogo.",
        )

    def test_no_se_ofrece_a_cuentas_bloqueadas_inactivas_ni_al_vendedor(self):
        self._pujar(self.second, "150000")
        self._pujar(self.third, "160000")
        self._pujar(self.winner, "200000")
        order = self._cerrar()
        # El vendedor no puede pujar por la API; una fila suya (datos viejos) tampoco cuenta
        Bid.objects.create(auction=self.auction, bidder=self.seller, amount=Decimal("190000"))
        type(self.third).objects.filter(id=self.third.id).update(unpaid_auction_wins=2)
        inactivo = UserFactory(is_active=False)
        Bid.objects.create(auction=self.auction, bidder=inactivo, amount=Decimal("180000"))
        self._vencer(order)
        self.auction.refresh_from_db()
        self.assertEqual(self.auction.second_offer_to, self.second)
        self.assertEqual(self.auction.second_offer_order.total_amount, Decimal("150000.00"))

    def test_si_la_obra_ya_no_esta_reservada_no_se_ofrece(self):
        order = self._ganar_con_segundo()
        Artwork.objects.filter(id=self.artwork.id).update(status=Artwork.Status.VENDIDA)
        self._vencer(order)
        self.auction.refresh_from_db()
        self.artwork.refresh_from_db()
        self.assertIsNone(self.auction.second_offer_to)
        self.assertEqual(self.artwork.status, Artwork.Status.VENDIDA)
        self.assertEqual(self._logs("AUCTION_NOT_PAID")[0].payload["outcome"], "CATALOGO")

    def test_el_ganador_con_la_cuenta_borrada_no_suma_incumplimiento_pero_se_ofrece_igual(self):
        order = self._ganar_con_segundo()
        Order.objects.filter(id=order.id).update(buyer=None)
        self._vencer(order)
        self.auction.refresh_from_db()
        self.assertEqual(self.auction.second_offer_to, self.second)

    def test_solo_el_segundo_ve_la_orden_de_su_oferta_y_la_reconoce_en_sus_ordenes(self):
        order = self._ganar_con_segundo()
        self._vencer(order)
        self.auction.refresh_from_db()
        offer = self.auction.second_offer_order
        url = f"/api/v1/auctions/{self.auction.id}/"
        self.client.force_authenticate(self.second)
        data = self.client.get(url).data
        self.assertEqual(data["payment_order_id"], str(offer.id))
        self.assertEqual(data["second_offer_status"], "OFRECIDA")
        self.assertEqual(self.client.get(f"/api/v1/marketplace/orders/{offer.id}/").data["is_second_offer"], True)
        r = self.client.get("/api/v1/marketplace/orders/")
        (listada,) = r.data["results"] if isinstance(r.data, dict) else r.data
        self.assertTrue(listada["is_second_offer"])
        self.client.force_authenticate(self.winner)
        self.assertEqual(self.client.get(url).data["payment_order_id"], str(order.id))
        self.assertFalse(self.client.get(f"/api/v1/marketplace/orders/{order.id}/").data["is_second_offer"])
        self.client.force_authenticate(self.third)
        self.assertIsNone(self.client.get(url).data["payment_order_id"])
        self.client.force_authenticate(None)
        self.assertIsNone(self.client.get(url).data["payment_order_id"])

    def test_no_me_interesa_solo_para_el_segundo_postor_y_su_oferta(self):
        order = self._ganar_con_segundo()
        self._vencer(order)
        self.auction.refresh_from_db()
        offer = self.auction.second_offer_order
        for usuario, orden in ((self.third, offer.id), (self.winner, order.id), (self.second, uuid.uuid4())):
            self.client.force_authenticate(usuario)
            r = self.client.post(f"/api/v1/marketplace/orders/{orden}/decline-offer/")
            self.assertEqual(r.status_code, 404)
            self.assertEqual(r.data["detail"], "No tienes una oferta con esa orden.")
        self.client.force_authenticate(None)
        self.assertEqual(self.client.post(f"/api/v1/marketplace/orders/{offer.id}/decline-offer/").status_code, 401)

    def test_no_me_interesa_con_un_pago_en_curso_se_rechaza(self):
        self._vencer(self._ganar_con_segundo())
        self.auction.refresh_from_db()
        offer = self.auction.second_offer_order
        Transaction.objects.create(
            order=offer, amount=offer.total_amount, currency="COP", status="PENDIENTE", wompi_transaction_id="pse-1"
        )
        self.client.force_authenticate(self.second)
        r = self.client.post(f"/api/v1/marketplace/orders/{offer.id}/decline-offer/")
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["detail"], "Tienes un pago en curso para esta orden: espera a que Wompi lo resuelva.")
        offer.refresh_from_db()
        self.assertEqual(offer.status, Order.Status.PENDIENTE)

    def test_la_obra_con_la_oferta_al_segundo_sin_pagar_no_se_puede_borrar(self):
        self._vencer(self._ganar_con_segundo())
        self.client.force_authenticate(self.seller)
        r = self.client.delete(f"/api/v1/artworks/{self.artwork.id}/")
        self.assertEqual(r.status_code, 409)
        self.assertTrue(Artwork.objects.filter(id=self.artwork.id).exists())


class BloqueoDePujasTests(PagoDeSubastaBase):
    def _incumplir(self):
        """Una subasta nueva que el ganador no paga."""
        artwork = ArtworkFactory(artist=self.profile, status=Artwork.Status.EN_SUBASTA)
        now = timezone.now()
        self.auction = Auction.objects.create(
            artwork=artwork, seller=self.seller, base_price=Decimal("1000"), current_price=Decimal("1000"),
            starts_at=now - timedelta(hours=1), ends_at=now + timedelta(hours=1), status=Auction.Status.ACTIVA,
        )
        self._pujar(self.winner, "2000")
        self._vencer(self._cerrar())
        self.winner.refresh_from_db()

    def test_a_la_segunda_subasta_sin_pagar_se_bloquean_las_pujas(self):
        self._incumplir()
        self.assertEqual(self.winner.unpaid_auction_wins, 1)
        self.assertFalse(self.winner.bids_blocked)
        self.assertFalse(self._logs("BIDS_BLOCKED"))
        self._incumplir()
        self.assertEqual(self.winner.unpaid_auction_wins, 2)
        self.assertTrue(self.winner.bids_blocked)
        (log,) = self._logs("BIDS_BLOCKED")
        aviso = Notification.objects.get(notification_type="BIDS_BLOCKED")
        self.assertEqual(aviso.recipient, self.winner)
        self.assertEqual(aviso.title, "Tus pujas están bloqueadas")
        self.assertEqual(
            aviso.body,
            "No pagaste dos subastas ganadas, así que no puedes pujar. Escribe al equipo de Nariño Cultura para habilitarte.",
        )
        correo = build_notification_email(log)
        self.assertEqual((correo.to, correo.subject), (self.winner.email, "Tus pujas están bloqueadas"))
        self.assertEqual(correo.context["name"], "Gabriel")

        # Con la cuenta bloqueada, la API de pujas responde 403 con el mensaje
        artwork = ArtworkFactory(artist=self.profile, status=Artwork.Status.EN_SUBASTA)
        now = timezone.now()
        abierta = Auction.objects.create(
            artwork=artwork, seller=self.seller, base_price=Decimal("1000"), current_price=Decimal("1000"),
            starts_at=now - timedelta(hours=1), ends_at=now + timedelta(hours=1), status=Auction.Status.ACTIVA,
        )
        self.client.force_authenticate(self.winner)
        r = self.client.post(f"/api/v1/auctions/{abierta.id}/bid/", {"amount": "5000"}, format="json")
        self.assertEqual(r.status_code, 403)
        self.assertEqual(r.data["detail"], BIDS_BLOCKED_MESSAGE)
        self.assertEqual(r.data["code"], "bids_blocked")
        self.assertFalse(abierta.bids.exists())
        self.assertTrue(self.client.get("/api/v1/users/me/").data["bids_blocked"])

        # Un tercer incumplimiento (otra orden de ganador que vence ya bloqueada) suma, pero no repite el aviso
        AuctionService._count_unpaid_win(self.winner.id)
        self.winner.refresh_from_db()
        self.assertEqual(self.winner.unpaid_auction_wins, 3)
        self.assertEqual(len(self._logs("BIDS_BLOCKED")), 1)

    def test_el_segundo_que_rechaza_o_no_paga_no_incumple(self):
        self._vencer(self._ganar_con_segundo())
        self.auction.refresh_from_db()
        self._vencer(self.auction.second_offer_order)
        self.second.refresh_from_db()
        self.assertEqual(self.second.unpaid_auction_wins, 0)

    def test_el_administrador_ve_las_cuentas_bloqueadas_y_las_habilita(self):
        type(self.winner).objects.filter(id=self.winner.id).update(unpaid_auction_wins=2)
        type(self.second).objects.filter(id=self.second.id).update(unpaid_auction_wins=1)
        admin = AdminUserFactory()
        self.client.force_authenticate(admin)
        bloqueadas = self.client.get("/api/v1/admin/users/?bids_blocked=true").data["results"]
        self.assertEqual([u["email"] for u in bloqueadas], [self.winner.email])
        self.assertEqual(bloqueadas[0]["unpaid_auction_wins"], 2)
        self.assertTrue(bloqueadas[0]["bids_blocked"])
        libres = self.client.get("/api/v1/admin/users/?bids_blocked=false").data["results"]
        self.assertNotIn(self.winner.email, [u["email"] for u in libres])
        self.assertIn(self.second.email, [u["email"] for u in libres])

        r = self.client.post(f"/api/v1/admin/users/{self.winner.id}/enable-bids/")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.data["unpaid_auction_wins"], 0)
        self.assertFalse(r.data["bids_blocked"])
        self.winner.refresh_from_db()
        self.assertEqual(self.winner.unpaid_auction_wins, 0)
        # Ya puede pujar
        self._pujar(self.winner, "200000")
        self.assertEqual(self.client.post(f"/api/v1/admin/users/{uuid.uuid4()}/enable-bids/").status_code, 404)

    def test_solo_el_administrador_habilita_pujas(self):
        type(self.winner).objects.filter(id=self.winner.id).update(unpaid_auction_wins=2)
        self.client.force_authenticate(self.winner)
        self.assertEqual(self.client.post(f"/api/v1/admin/users/{self.winner.id}/enable-bids/").status_code, 403)
        self.winner.refresh_from_db()
        self.assertEqual(self.winner.unpaid_auction_wins, 2)

    def test_una_cuenta_sin_incumplimientos_puede_pujar_y_lo_sabe(self):
        self.client.force_authenticate(self.winner)
        self.assertFalse(self.client.get("/api/v1/users/me/").data["bids_blocked"])
        r = self.client.post(f"/api/v1/auctions/{self.auction.id}/bid/", {"amount": "150000"}, format="json")
        self.assertEqual(r.status_code, 201)


class TransparenciaYAvisosTests(PagoDeSubastaBase):
    def test_el_aviso_y_el_correo_de_ganador_dicen_la_regla(self):
        self._pujar(self.winner, "200000")
        self._cerrar()
        aviso = Notification.objects.get(notification_type="AUCTION_CLOSED", recipient=self.winner)
        self.assertTrue(aviso.body.endswith(REGLA))
        correo = build_notification_email(NotificationLog.objects.get(notification_type="AUCTION_CLOSED"))
        self.assertEqual(correo.context["payment_rule"], REGLA)

    def test_los_avisos_sin_su_orden_o_subasta_no_se_construyen(self):
        falta = {"order_id": str(uuid.uuid4()), "auction_id": str(uuid.uuid4())}
        for tipo in ("AUCTION_PAYMENT_REMINDER", "AUCTION_SECOND_OFFER", "AUCTION_NOT_PAID"):
            self.assertEqual(build_inbox_items(tipo, falta), [])

    def test_una_orden_sin_obras_sale_sin_titulo(self):
        order = Order.objects.create(
            buyer=self.winner, total_amount=Decimal("5000"), order_type=Order.Type.SUBASTA,
            payment_due_at=timezone.now() + timedelta(hours=1),
        )
        (item,) = build_inbox_items("AUCTION_PAYMENT_REMINDER", {"order_id": str(order.id), "hours_left": 2})
        self.assertTrue(item.body.startswith("Te quedan 2 horas para pagar «» ($5.000)."))
        OrderItem.objects.create(order=order, artwork=self.artwork, price=Decimal("5000"))
        (item,) = build_inbox_items("AUCTION_PAYMENT_REMINDER", {"order_id": str(order.id), "hours_left": 2})
        self.assertIn("«Volcán Galeras»", item.body)

    def test_los_correos_sin_usuario_no_llevan_nombre(self):
        for tipo, carga in (
            ("AUCTION_PAYMENT_REMINDER", {"buyer_email": "a@demo.test", "hours_left": 2}),
            ("AUCTION_SECOND_OFFER", {"buyer_email": "a@demo.test"}),
            ("BIDS_BLOCKED", {"user_email": "a@demo.test"}),
        ):
            log = NotificationLog.objects.create(notification_type=tipo, payload=carga)
            self.assertEqual(build_notification_email(log).context["name"], "")

    def test_el_texto_para_el_artista_cubre_cada_desenlace(self):
        base = {"artwork_title": "Laguna"}
        self.assertEqual(
            auction_not_paid_text({**base, "by": "GANADOR", "outcome": "CATALOGO"}),
            "Quien ganó «Laguna» no pagó a tiempo. La obra volvió al catálogo.",
        )
        self.assertEqual(
            auction_not_paid_text({**base, "by": "SEGUNDO_POSTOR", "second_offer_status": "VENCIDA"}),
            "El segundo mejor postor no pagó «Laguna» a tiempo. La obra volvió al catálogo.",
        )

    def test_la_tarea_de_vencimiento_sigue_registrando(self):
        self._pujar(self.winner, "200000")
        order = self._cerrar()
        Order.objects.filter(id=order.id).update(payment_due_at=timezone.now() - timedelta(minutes=1))
        with self.assertLogs("apps.auctions", level="INFO") as registro:
            expire_unpaid_auction_orders()
        self.assertIn("Expired 1 unpaid auction order(s)", registro.output[0])


class GlosarioDelPagoTests(PagoDeSubastaBase):
    """La regla y el mensaje de puja bloqueada son los de docs/GLOSARIO.md, los mismos de la web y la app."""

    def test_los_textos_del_backend_son_los_del_glosario(self):
        from pathlib import Path

        from django.conf import settings

        from services.notification_emails import payment_rule

        doc = (Path(settings.BASE_DIR).parent.parent / "docs" / "GLOSARIO.md").read_text(encoding="utf-8")
        self.assertIn(f"- `reglaDePago`: «{payment_rule()}»", doc)
        self.assertIn(f"- `pujasBloqueadas`: «{BIDS_BLOCKED_MESSAGE}»", doc)
        self.assertEqual(payment_rule(), REGLA)
