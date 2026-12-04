"""V-0037 (RF45 y RF47): el envío después del pago. El artista lo despacha o lo deja listo para recoger y entrega con
el código; el comprador confirma que lo recibió. Solo los pasos válidos y solo quien puede darlos, con el aviso a
quien corresponde. Al entregarse corre el plazo del retracto y, al terminar, el pago al artista queda por pagar."""
from datetime import datetime, time, timedelta
from decimal import Decimal

from django.core.cache import cache
from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import SimpleTestCase, override_settings
from django.utils import timezone
from rest_framework.test import APITestCase

from apps.artworks.models import Artwork
from apps.marketplace.models import CartItem, Order
from apps.notifications.models import Notification, NotificationLog
from apps.payments.models import Payout
from apps.shipping.models import Shipment
from services import shipping_service
from services.marketplace_service import MarketplaceService
from services.notification_emails import build_notification_email
from services.payment_service import PaymentService
from tests.envios import IPIALES, direccion, envios
from tests.factories import AdminUserFactory, ArtistProfileFactory, ArtworkFactory, UserFactory

PNG = b"\x89PNG\r\n\x1a\n" + b"\x00" * 64
LOCMEM = {"default": {"BACKEND": "django.core.cache.backends.locmem.LocMemCache", "LOCATION": "codigo-de-entrega"}}


def _url(envio, paso):
    return f"/api/v1/shipping/shipments/{envio.id}/{paso}/"


class EnvioPagadoBase(APITestCase):
    """Carmen compra en Ipiales el cuadro de Ana (envío por transportadora, $15.000) y la vasija de Luis (recoger en
    su taller), y paga."""

    def setUp(self):
        self.buyer = UserFactory(first_name="Carmen")
        self.ana = ArtistProfileFactory(artistic_name="Ana Pérez")
        self.luis = ArtistProfileFactory(artistic_name="Luis Botina")
        envios(self.ana)
        envios(self.luis)
        self.cuadro = ArtworkFactory(artist=self.ana, title="Volcán Galeras", price=Decimal("100000.00"),
                                     status=Artwork.Status.DISPONIBLE)
        self.vasija = ArtworkFactory(artist=self.luis, title="Vasija", price=Decimal("80000.00"),
                                     status=Artwork.Status.DISPONIBLE)
        cart = MarketplaceService.get_or_create_cart(user=self.buyer)
        CartItem.objects.create(cart=cart, artwork=self.cuadro)
        CartItem.objects.create(cart=cart, artwork=self.vasija)
        self.casa = direccion(self.buyer, municipality=IPIALES)
        self.order = MarketplaceService.checkout(
            user=self.buyer, order_type=Order.Type.COMPRA_DIRECTA, address_id=self.casa.id,
            deliveries={str(self.ana.id): "ENVIO", str(self.luis.id): "RECOGER"}, expected_total=Decimal("195000.00"),
        )
        self.envio = self.order.shipments.get(seller=self.ana.user)
        self.recoger = self.order.shipments.get(seller=self.luis.user)

    def _pagar(self):
        PaymentService.initiate_payment(user=self.buyer, order_id=self.order.id)
        PaymentService.process_wompi_webhook(payload={"data": {"transaction": {
            "id": "wompi-1", "status": "APPROVED", "reference": str(self.order.id), "amount_in_cents": 19500000,
            "currency": "COP", "payment_method_type": "CARD",
        }}})
        self.envio.refresh_from_db()
        self.recoger.refresh_from_db()

    def _como(self, user):
        self.client.force_authenticate(user)

    def _aviso(self, user, tipo):
        return Notification.objects.get(recipient=user, notification_type=tipo)

    def _correo(self, tipo):
        return build_notification_email(NotificationLog.objects.filter(notification_type=tipo).latest("sent_at"))


class DespacharTests(EnvioPagadoBase):
    def setUp(self):
        super().setUp()
        self._pagar()
        self._como(self.ana.user)

    def test_el_artista_despacha_con_la_guia_y_el_comprador_recibe_el_aviso(self):
        r = self.client.post(
            _url(self.envio, "ship"),
            {"carrier": "SERVIENTREGA", "tracking_number": " 123456 ", "tracking_url": "https://rastreo.example/123456",
             "proof_image": SimpleUploadedFile("guia.png", PNG, content_type="image/png")},
            format="multipart",
        )
        self.assertEqual(r.status_code, 200, r.data)
        self.assertEqual((r.data["status"], r.data["status_display"]), ("ENVIADO", "Enviado"))
        self.assertEqual((r.data["carrier_display"], r.data["tracking_number"]), ("Servientrega", "123456"))
        self.assertTrue(r.data["proof_image_url"])
        self.assertNotIn("pickup_code", r.data)
        self.envio.refresh_from_db()
        self.assertIsNotNone(self.envio.shipped_at)
        self.assertTrue(self.envio.proof_image.name.startswith("shipments/proofs/"))
        aviso = self._aviso(self.buyer, "SHIPMENT_SHIPPED")
        self.assertEqual(aviso.title, "Tu obra va en camino")
        self.assertEqual(aviso.body, "Ana Pérez envió tu pedido por Servientrega, guía 123456.")
        self.assertEqual(aviso.data["url"], "/orders")
        correo = self._correo("SHIPMENT_SHIPPED")
        self.assertEqual(correo.to, self.buyer.email)
        self.assertEqual(correo.subject, "Tu obra va en camino — Nariño Cultura")
        self.assertEqual(correo.context["label"], "Ver mi pedido")
        self.assertIn(("Número de guía", "123456"), correo.context["details"])

    def test_sin_comprobante_ni_enlace_tambien_se_despacha(self):
        r = self.client.post(_url(self.envio, "ship"), {"carrier": "472", "tracking_number": "RN1"}, format="json")
        self.assertEqual(r.status_code, 200, r.data)
        self.assertEqual((r.data["proof_image_url"], r.data["tracking_url"]), ("", ""))

    def test_pide_la_transportadora_y_la_guia_y_un_enlace_web(self):
        casos = [
            ({"tracking_number": "1"}, "carrier", "Elige la transportadora."),
            ({"carrier": "DHL", "tracking_number": "1"}, "carrier", "Elige la transportadora."),
            ({"carrier": "ENVIA"}, "tracking_number", "Escribe el número de guía."),
            ({"carrier": "ENVIA", "tracking_number": "  "}, "tracking_number", "Escribe el número de guía."),
            ({"carrier": "ENVIA", "tracking_number": "1", "tracking_url": "ftp://rastreo.example/1"}, "tracking_url",
             "Escribe un enlace que empiece por http:// o https://."),
        ]
        for datos, campo, mensaje in casos:
            with self.subTest(datos=datos):
                r = self.client.post(_url(self.envio, "ship"), datos, format="json")
                self.assertEqual(r.status_code, 400)
                self.assertEqual(str(r.data[campo][0]), mensaje)
        self.envio.refresh_from_db()
        self.assertEqual(self.envio.status, Shipment.Status.POR_DESPACHAR)

    def test_solo_los_pasos_que_corresponden(self):
        datos = {"carrier": "ENVIA", "tracking_number": "1"}
        r = self.client.post(_url(self.envio, "ready"))
        self.assertEqual(r.data["detail"], "Este pedido va por transportadora: márcalo como enviado con la guía.")
        self.assertEqual(self.client.post(_url(self.envio, "ship"), datos, format="json").status_code, 200)
        r = self.client.post(_url(self.envio, "ship"), datos, format="json")
        self.assertEqual((r.status_code, r.data["detail"]), (400, "Este envío ya se despachó."))
        r = self.client.post(_url(self.envio, "deliver"), {"code": "ABCDEF"}, format="json")
        self.assertEqual(r.data["detail"], "Primero marca el pedido como «Lista para recoger».")
        self._como(self.luis.user)
        r = self.client.post(_url(self.recoger, "ship"), datos, format="json")
        self.assertEqual(r.data["detail"], "Este pedido se recoge en persona: márcalo como «Lista para recoger».")

    def test_solo_su_artista_y_con_la_orden_pagada(self):
        datos = {"carrier": "ENVIA", "tracking_number": "1"}
        # El envío de otro artista no existe para él
        self.assertEqual(self.client.post(_url(self.recoger, "ready")).status_code, 404)
        self.assertEqual(
            self.client.post(f"/api/v1/shipping/shipments/{self.order.id}/ship/", datos, format="json").status_code, 404
        )
        for user in (self.buyer, AdminUserFactory()):
            self._como(user)
            self.assertEqual(self.client.post(_url(self.envio, "ship"), datos, format="json").status_code, 403)
        self._como(self.ana.user)
        Order.objects.filter(id=self.order.id).update(status=Order.Status.PENDIENTE)
        r = self.client.post(_url(self.envio, "ship"), datos, format="json")
        self.assertEqual((r.status_code, r.data["detail"]), (400, "Esta orden todavía no está pagada."))


class RecogerTests(EnvioPagadoBase):
    def setUp(self):
        super().setUp()
        self._pagar()
        self._como(self.luis.user)

    def test_lista_para_recoger_y_entrega_con_el_codigo(self):
        r = self.client.post(_url(self.recoger, "ready"))
        self.assertEqual(r.status_code, 200, r.data)
        self.assertEqual(r.data["status"], "LISTO_PARA_RECOGER")
        aviso = self._aviso(self.buyer, "SHIPMENT_READY")
        self.assertEqual(aviso.title, "Tu obra está lista para recoger")
        self.assertEqual(
            aviso.body,
            "Recógela en Taller de la calle 18 # 25-40, Pasto (Lunes a viernes, de 9 a. m. a 5 p. m.). Muestra el "
            "código de entrega que está en tu pedido.",
        )
        r = self.client.post(_url(self.recoger, "ready"))
        self.assertEqual(r.data["detail"], "Este pedido ya está listo para recoger.")
        r = self.client.post(_url(self.recoger, "deliver"), {"code": "ZZZZZZ"}, format="json")
        self.assertEqual(
            r.data["detail"], "El código no coincide. Pídele al comprador el código de 6 caracteres de su pedido."
        )
        r = self.client.post(_url(self.recoger, "deliver"), {"code": " "}, format="json")
        self.assertEqual(str(r.data["code"][0]), "Escribe el código de entrega.")
        # Se escribe como lo dicta el comprador: sin importar mayúsculas ni espacios
        r = self.client.post(_url(self.recoger, "deliver"), {"code": f" {self.recoger.pickup_code.lower()} "}, format="json")
        self.assertEqual(r.status_code, 200, r.data)
        self.recoger.refresh_from_db()
        self.assertEqual((self.recoger.status, self.recoger.delivery_confirmed_by), ("ENTREGADO", "ARTISTA"))
        # El pago se libera el día siguiente al 5.º día hábil, que es el último para reclamar
        libera = shipping_service.sumar_dias_habiles(timezone.localdate(self.recoger.delivered_at), 5) + timedelta(days=1)
        self.assertEqual(Payout.objects.get(order=self.order, artist=self.luis.user).release_at, libera)
        al_artista = self._aviso(self.luis.user, "SHIPMENT_DELIVERED")
        self.assertEqual(al_artista.title, "Entregaste una venta")
        self.assertIn("Tu pago se libera el", al_artista.body)
        al_comprador = self._aviso(self.buyer, "SHIPMENT_DELIVERED")
        self.assertEqual(
            al_comprador.body,
            "Lo confirmó el artista con tu código. Si hay un problema con tu obra, avísanos desde tu pedido.",
        )
        # El correo va al artista, la persona principal de este paso
        correo = self._correo("SHIPMENT_DELIVERED")
        self.assertEqual((correo.to, correo.context["label"]), (self.luis.user.email, "Ver mis ventas"))

    @override_settings(CACHES=LOCMEM)
    def test_el_codigo_no_se_puede_adivinar_a_la_fuerza(self):
        cache.clear()
        self.client.post(_url(self.recoger, "ready"))
        codigos = [
            self.client.post(_url(self.recoger, "deliver"), {"code": "ZZZZZZ"}, format="json").status_code
            for _ in range(11)
        ]
        self.assertEqual(codigos, [400] * 10 + [429])


class RecibiMiObraTests(EnvioPagadoBase):
    def setUp(self):
        super().setUp()
        self._pagar()
        self._como(self.buyer)

    def test_el_comprador_confirma_lo_que_ya_salio(self):
        r = self.client.post(_url(self.envio, "received"))
        self.assertEqual((r.status_code, r.data["detail"]), (400, "Este pedido todavía no se ha enviado."))
        Shipment.objects.filter(id=self.envio.id).update(status=Shipment.Status.ENVIADO, shipped_at=timezone.now())
        r = self.client.post(_url(self.envio, "received"))
        self.assertEqual(r.status_code, 200, r.data)
        self.assertEqual(r.data["status"], "ENTREGADO")
        self.envio.refresh_from_db()
        self.assertEqual(self.envio.delivery_confirmed_by, "COMPRADOR")
        # Quien confirmó no recibe aviso de lo que acaba de hacer; el artista sí
        self.assertFalse(Notification.objects.filter(recipient=self.buyer, notification_type="SHIPMENT_DELIVERED").exists())
        self.assertTrue(Notification.objects.filter(recipient=self.ana.user, notification_type="SHIPMENT_DELIVERED").exists())
        r = self.client.post(_url(self.envio, "received"))
        self.assertEqual(r.data["detail"], "Este pedido ya no se puede marcar como recibido.")
        # Lo listo para recoger también se puede confirmar
        Shipment.objects.filter(id=self.recoger.id).update(status=Shipment.Status.LISTO_PARA_RECOGER)
        self.assertEqual(self.client.post(_url(self.recoger, "received")).status_code, 200)

    def test_solo_su_comprador(self):
        self._como(UserFactory())
        self.assertEqual(self.client.post(_url(self.envio, "received")).status_code, 404)
        self._como(AdminUserFactory())
        self.assertEqual(self.client.post(_url(self.envio, "received")).status_code, 403)


class TareasDelEnvioTests(EnvioPagadoBase):
    """Celery Beat: recordatorios, atrasos, confirmación a los 7 días y liberación del pago."""

    def setUp(self):
        super().setUp()
        self._pagar()
        self.admin = AdminUserFactory()
        self.hoy = timezone.localdate()

    def _plazo(self, envio, dia):
        Shipment.objects.filter(id=envio.id).update(dispatch_due_date=dia)

    def _enviado_hace(self, envio, dias):
        Shipment.objects.filter(id=envio.id).update(
            status=Shipment.Status.ENVIADO, shipped_at=timezone.now() - timedelta(days=dias, hours=1)
        )

    def test_recuerda_el_plazo_un_dia_habil_antes_y_el_mismo_dia(self):
        from apps.shipping.tasks import send_shipment_reminders

        self._plazo(self.envio, shipping_service.sumar_dias_habiles(self.hoy, 1))
        self._plazo(self.recoger, self.hoy)
        self.assertEqual(send_shipment_reminders(), {"recordatorios": 2, "atrasados": 0, "sin_recoger": 0, "retractos": 0})
        manana = self._aviso(self.ana.user, "SHIPMENT_DISPATCH_REMINDER")
        self.assertEqual(manana.title, "Despacha tu venta mañana")
        hoy = self._aviso(self.luis.user, "SHIPMENT_DISPATCH_REMINDER")
        self.assertEqual(hoy.title, "Deja lista para recoger tu venta hoy")
        # Cada recordatorio una sola vez
        self.assertEqual(send_shipment_reminders(), {"recordatorios": 0, "atrasados": 0, "sin_recoger": 0, "retractos": 0})
        # Al día siguiente el de mañana es de hoy: llega el segundo
        self._plazo(self.envio, self.hoy)
        self.assertEqual(send_shipment_reminders()["recordatorios"], 1)
        # Lo ya despachado no se recuerda
        Shipment.objects.filter(id=self.recoger.id).update(
            status=Shipment.Status.LISTO_PARA_RECOGER, dispatch_due_reminder_sent_at=None
        )
        self.assertEqual(send_shipment_reminders()["recordatorios"], 0)

    def test_dos_dias_habiles_despues_del_plazo_avisa_al_comprador_y_a_la_administracion(self):
        from apps.shipping.tasks import send_shipment_reminders

        self._plazo(self.envio, self.hoy - timedelta(days=1))
        self.assertEqual(send_shipment_reminders()["atrasados"], 0)
        self._plazo(self.envio, self.hoy - timedelta(days=10))
        self.assertEqual(send_shipment_reminders()["atrasados"], 1)
        self.assertEqual(send_shipment_reminders()["atrasados"], 0)
        al_comprador = self._aviso(self.buyer, "SHIPMENT_LATE")
        self.assertEqual(al_comprador.title, "Tu pedido está atrasado")
        self.assertTrue(al_comprador.body.endswith("Ya le avisamos a la administración."))
        al_admin = self._aviso(self.admin, "SHIPMENT_LATE")
        self.assertEqual(al_admin.title, "Un envío está atrasado")
        self.assertEqual(al_admin.data["url"], "/admin/transactions")
        self.assertIn("Ana Pérez no ha despachado el pedido", al_admin.body)

    def _listo_desde(self, envio, dias_habiles, *, falta_un_dia=False):
        """Lo deja listo para recoger el último día desde el que ya pasaron `dias_habiles` (o el siguiente)."""
        dia = self.hoy
        while shipping_service.sumar_dias_habiles(dia, dias_habiles) > self.hoy:
            dia -= timedelta(days=1)
        if falta_un_dia:
            dia += timedelta(days=1)
        listo = timezone.make_aware(datetime.combine(dia, time(8, 0)))
        Shipment.objects.filter(id=envio.id).update(status=Shipment.Status.LISTO_PARA_RECOGER, ready_at=listo)

    def test_un_pedido_sin_recoger_se_le_recuerda_al_comprador_a_los_5_dias_habiles_y_a_los_10_va_a_la_admin(self):
        from apps.shipping.tasks import send_shipment_reminders

        self._listo_desde(self.recoger, 5, falta_un_dia=True)
        self.assertEqual(send_shipment_reminders()["sin_recoger"], 0)

        self._listo_desde(self.recoger, 5)
        self.assertEqual(send_shipment_reminders()["sin_recoger"], 1)
        self.assertEqual(send_shipment_reminders()["sin_recoger"], 0)
        recordatorio = self._aviso(self.buyer, "SHIPMENT_PICKUP_REMINDER")
        self.assertEqual(recordatorio.title, "Tu obra te espera")
        self.assertIn("listo para recoger en Taller de la calle 18 # 25-40, Pasto (Lunes a viernes", recordatorio.body)
        self.assertEqual(self._correo("SHIPMENT_PICKUP_REMINDER").to, self.buyer.email)
        self.assertFalse(Notification.objects.filter(recipient=self.admin).exists())

        self._listo_desde(self.recoger, 10, falta_un_dia=True)
        self.assertEqual(send_shipment_reminders()["sin_recoger"], 0)
        self._listo_desde(self.recoger, 10)
        self.assertEqual(send_shipment_reminders()["sin_recoger"], 1)
        self.assertEqual(send_shipment_reminders()["sin_recoger"], 0)
        al_comprador = self._aviso(self.buyer, "SHIPMENT_PICKUP_STALE")
        self.assertEqual(al_comprador.title, "Tu obra sigue sin recoger")
        self.assertTrue(al_comprador.body.endswith("Le avisamos a la administración para ayudarte a resolverlo."))
        self.assertEqual(self._correo("SHIPMENT_PICKUP_STALE").to, self.buyer.email)
        al_admin = self._aviso(self.admin, "SHIPMENT_PICKUP_STALE")
        self.assertEqual(al_admin.title, "Un pedido sigue sin recoger")
        self.assertEqual(al_admin.data["url"], "/admin/transactions")
        self.assertIn("de Luis Botina lleva 10 días hábiles listo para recoger", al_admin.body)
        # Sin el código no hay prueba: no se da por entregado y el pago sigue retenido
        self.recoger.refresh_from_db()
        self.assertEqual(self.recoger.status, Shipment.Status.LISTO_PARA_RECOGER)
        self.assertEqual(Payout.objects.get(order=self.order, artist=self.luis.user).status, Payout.Status.RETENIDA)

    def test_lo_recogido_o_lo_de_una_orden_sin_pagar_no_se_recuerda(self):
        from apps.shipping.tasks import send_shipment_reminders

        self._listo_desde(self.recoger, 10)
        Shipment.objects.filter(id=self.recoger.id).update(status=Shipment.Status.ENTREGADO)
        self.assertEqual(send_shipment_reminders()["sin_recoger"], 0)
        self._listo_desde(self.recoger, 10)
        Order.objects.filter(id=self.order.id).update(status=Order.Status.REEMBOLSADO)
        self.assertEqual(send_shipment_reminders()["sin_recoger"], 0)

    def test_una_compra_de_prueba_del_piloto_no_recuerda_avisa_ni_se_entrega_sola(self):
        from apps.shipping.tasks import close_shipments_and_release_payouts, send_shipment_reminders

        Order.objects.filter(id=self.order.id).update(is_pilot_test=True)
        self._plazo(self.envio, self.hoy - timedelta(days=10))
        self._listo_desde(self.recoger, 10)
        self.assertEqual(send_shipment_reminders(), {"recordatorios": 0, "atrasados": 0, "sin_recoger": 0, "retractos": 0})
        self._enviado_hace(self.envio, 9)
        self.assertEqual(close_shipments_and_release_payouts(), {"entregados": 0, "liberados": 0})
        self.assertFalse(NotificationLog.objects.filter(notification_type__startswith="SHIPMENT_").exists())

    def test_lo_enviado_sin_confirmar_se_recuerda_al_dia_5_y_se_entrega_solo_al_7(self):
        from apps.shipping.tasks import close_shipments_and_release_payouts

        self._enviado_hace(self.envio, 1)
        self.assertEqual(close_shipments_and_release_payouts(), {"entregados": 0, "liberados": 0})
        self.assertFalse(NotificationLog.objects.filter(notification_type="SHIPMENT_CONFIRM_REMINDER").exists())
        self._enviado_hace(self.envio, 5)
        close_shipments_and_release_payouts()
        close_shipments_and_release_payouts()
        recordatorio = self._aviso(self.buyer, "SHIPMENT_CONFIRM_REMINDER")
        self.assertEqual(
            recordatorio.body,
            "Si ya llegó, márcala como recibida en tu pedido. Si no nos dices nada, la daremos por entregada en 2 días.",
        )
        self._enviado_hace(self.envio, 7)
        self.assertEqual(close_shipments_and_release_payouts(), {"entregados": 1, "liberados": 0})
        self.envio.refresh_from_db()
        self.assertEqual((self.envio.status, self.envio.delivery_confirmed_by), ("ENTREGADO", "AUTOMATICA"))
        aviso = self._aviso(self.buyer, "SHIPMENT_DELIVERED")
        self.assertEqual(
            aviso.body,
            "Lo confirmó la plataforma, a los 7 días del envío. Si hay un problema con tu obra, avísanos desde tu pedido.",
        )

    def test_el_envio_viejo_sin_recordatorio_se_entrega_sin_recordarlo(self):
        self._enviado_hace(self.envio, 9)
        from apps.shipping.tasks import close_shipments_and_release_payouts

        self.assertEqual(close_shipments_and_release_payouts()["entregados"], 1)
        self.assertFalse(NotificationLog.objects.filter(notification_type="SHIPMENT_CONFIRM_REMINDER").exists())

    def test_el_pago_se_libera_cuando_paso_el_plazo_y_la_obra_sigue_entregada(self):
        from apps.shipping.tasks import close_shipments_and_release_payouts

        payout = Payout.objects.get(order=self.order, artist=self.ana.user)
        self.assertEqual((payout.status, payout.shipping_amount), (Payout.Status.RETENIDA, Decimal("15000.00")))
        Shipment.objects.filter(id=self.envio.id).update(status=Shipment.Status.ENTREGADO, delivered_at=timezone.now())
        Payout.objects.filter(id=payout.id).update(release_at=self.hoy + timedelta(days=1))
        self.assertEqual(close_shipments_and_release_payouts()["liberados"], 0)
        # Con un reclamo, el plazo vence pero el pago sigue retenido
        Payout.objects.filter(id=payout.id).update(release_at=self.hoy)
        Shipment.objects.filter(id=self.envio.id).update(status=Shipment.Status.EN_RECLAMO)
        self.assertEqual(close_shipments_and_release_payouts()["liberados"], 0)
        Shipment.objects.filter(id=self.envio.id).update(status=Shipment.Status.ENTREGADO)
        self.assertEqual(close_shipments_and_release_payouts()["liberados"], 1)
        payout.refresh_from_db()
        self.assertEqual((payout.status, payout.get_status_display()), (Payout.Status.PENDIENTE, "Por pagar"))
        aviso = self._aviso(self.ana.user, "PAYOUT_RELEASED")
        self.assertEqual(aviso.title, "Tu pago quedó por pagar")
        self.assertIn("sin reclamos: te vamos a transferir", aviso.body)
        correo = self._correo("PAYOUT_RELEASED")
        self.assertEqual((correo.to, correo.context["label"]), (self.ana.user.email, "Ver mis pagos"))
        self.assertEqual(close_shipments_and_release_payouts()["liberados"], 0)

    def test_una_liquidacion_sin_envio_no_se_libera_sola(self):
        from apps.shipping.tasks import close_shipments_and_release_payouts

        Shipment.objects.filter(order=self.order).delete()
        Payout.objects.filter(order=self.order).update(release_at=self.hoy)
        self.assertEqual(close_shipments_and_release_payouts()["liberados"], 0)


class TiposDeAvisoTests(SimpleTestCase):
    def test_cada_paso_tiene_su_aviso_en_la_bandeja_y_por_correo(self):
        from services import notification_emails, notification_inbox
        from services.notification_envios import TIPOS

        for tipo in TIPOS:
            with self.subTest(tipo=tipo):
                self.assertIn(tipo, notification_inbox.BUILDERS)
                self.assertIn(tipo, notification_emails.BUILDERS)


class AvisosSinDatosTests(EnvioPagadoBase):
    def test_un_envio_o_una_liquidacion_que_ya_no_existen_no_avisan(self):
        from services.notification_envios import avisos

        self.assertEqual(avisos("SHIPMENT_SHIPPED", {"shipment_id": str(self.order.id)}), [])
        self.assertEqual(avisos("PAYOUT_RELEASED", {"payout_id": str(self.order.id)}), [])

    def test_el_correo_de_un_envio_que_ya_no_existe_no_sale(self):
        log = NotificationLog.objects.create(notification_type="SHIPMENT_SHIPPED", payload={"shipment_id": str(self.order.id)})
        self.assertIsNone(build_notification_email(log))

    def test_sin_la_cuenta_del_artista_el_aviso_queda_sin_correo(self):
        from services.notification_envios import avisos

        Shipment.objects.filter(id=self.envio.id).update(seller=None)
        aviso = avisos("SHIPMENT_DISPATCH_REMINDER", {"shipment_id": str(self.envio.id)})[0]
        self.assertEqual((aviso.user_id, aviso.email), (None, ""))


class DireccionAlCerrarLaVentaTests(EnvioPagadoBase):
    """Ley 1581: cerrada la venta, el artista deja de ver cómo contactar y dónde vive quien recibió."""

    def setUp(self):
        super().setUp()
        self._pagar()
        self._como(self.ana.user)

    def _venta(self):
        return self.client.get("/api/v1/marketplace/sales/").data["results"][0]["shipment"]

    def test_la_ve_mientras_prepara_y_entrega_el_pedido(self):
        envio = self._venta()
        self.assertEqual((envio["recipient_phone"], envio["address_line"]), ("300 123 4567", "Carrera 27 # 14-50"))
        Shipment.objects.filter(id=self.envio.id).update(status=Shipment.Status.ENTREGADO, delivered_at=timezone.now())
        self.assertEqual(self._venta()["address_line"], "Carrera 27 # 14-50")

    def test_pasado_el_plazo_del_retracto_o_cancelado_deja_de_verla(self):
        Shipment.objects.filter(id=self.envio.id).update(
            status=Shipment.Status.ENTREGADO, delivered_at=timezone.now() - timedelta(days=15)
        )
        envio = self._venta()
        for campo in ("recipient_phone", "address_line", "neighborhood", "instructions"):
            self.assertIsNone(envio[campo])
        # Le queda el nombre y el municipio, como soporte de la venta
        self.assertEqual((envio["recipient_name"], envio["municipality_name"]), ("Carmen Rosero", "Ipiales"))
        # El comprador la sigue viendo en su pedido
        self._como(self.buyer)
        orden = self.client.get(f"/api/v1/marketplace/orders/{self.order.id}/").data
        propio = next(e for e in orden["shipments"] if e["artist_name"] == "Ana Pérez")
        self.assertEqual(propio["address_line"], "Carrera 27 # 14-50")
        self._como(self.ana.user)
        Shipment.objects.filter(id=self.envio.id).update(status=Shipment.Status.CANCELADO)
        self.assertIsNone(self._venta()["address_line"])

    def test_con_un_reclamo_no_se_cierra(self):
        Shipment.objects.filter(id=self.envio.id).update(
            status=Shipment.Status.EN_RECLAMO, delivered_at=timezone.now() - timedelta(days=15)
        )
        self.assertEqual(self._venta()["address_line"], "Carrera 27 # 14-50")
