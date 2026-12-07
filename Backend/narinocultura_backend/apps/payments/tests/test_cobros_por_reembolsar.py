"""Cobros que Wompi aprueba pero que no pagan el pedido (#S1) y su reembolso.

Escenarios «y si…»: el pago llega cuando el pedido ya venció o se canceló, el pedido ya estaba pagado con otro cobro,
Wompi devuelve uno de esos cobros, llegan eventos repetidos o fuera de orden, y la administración registra el
reembolso a mano."""
import uuid
from decimal import Decimal

from rest_framework.test import APIClient, APITestCase

from apps.administration.models import AuditLog
from apps.artworks.models import Artwork
from apps.marketplace.models import Order, OrderItem
from apps.notifications.models import Notification, NotificationLog
from apps.payments.models import Payout, Transaction
from services.notification_inbox import build_inbox_items
from tests.factories import AdminUserFactory, ArtistProfileFactory, ArtworkFactory, UserFactory
from tests.wompi import signed_wompi_event

WEBHOOK = "/api/v1/payments/wompi-webhook/"
ADMIN = "/api/v1/admin/transactions/"


class CobrosAparteBase(APITestCase):
    def setUp(self):
        self.client = APIClient()
        self.admin = AdminUserFactory()
        self.buyer = UserFactory(role="COMPRADOR")
        self.artwork = ArtworkFactory(artist=ArtistProfileFactory(), status=Artwork.Status.INACTIVA)
        self.order = Order.objects.create(buyer=self.buyer, total_amount="200000.00")
        OrderItem.objects.create(order=self.order, artwork=self.artwork, price="200000.00", seller=self.artwork.artist.user)
        Transaction.objects.create(order=self.order, amount="200000.00", currency="COP", status="PENDIENTE")

    def _evento(self, status, wompi_id="wompi-1", amount_in_cents=20000000):
        tx = {
            "id": wompi_id,
            "status": status,
            "reference": str(self.order.id),
            "amount_in_cents": amount_in_cents,
            "currency": "COP",
            "payment_method_type": "CARD",
        }
        return self.client.post(WEBHOOK, signed_wompi_event(tx), format="json")

    def _tx(self, wompi_id):
        return Transaction.objects.get(order=self.order, wompi_transaction_id=wompi_id)

    def _avisos(self, tipo):
        return NotificationLog.objects.filter(notification_type=tipo).count()

    def _estado_orden(self):
        self.order.refresh_from_db()
        return self.order.status


class CobroFueraDePlazoTests(CobrosAparteBase):
    def test_un_pago_aprobado_despues_de_cancelar_el_pedido_queda_por_reembolsar_y_avisa(self):
        self._evento("DECLINED", "wompi-1")
        r = self._evento("APPROVED", "wompi-2")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(self._estado_orden(), Order.Status.CANCELADO)
        tx = self._tx("wompi-2")
        self.assertEqual(tx.status, Transaction.Status.POR_REEMBOLSAR)
        self.assertEqual(tx.refund_reason, Transaction.RefundReason.FUERA_DE_PLAZO)
        self.assertEqual((tx.payment_method, tx.amount), ("CARD", Decimal("200000.00")))
        self.assertEqual(self._avisos("PAYMENT_TO_REFUND"), 1)
        comprador = Notification.objects.get(recipient=self.buyer, notification_type="PAYMENT_TO_REFUND")
        self.assertIn("ya no estaba por pagar", comprador.body)
        admin = Notification.objects.get(recipient=self.admin, notification_type="PAYMENT_TO_REFUND")
        self.assertEqual(admin.title, "Hay un cobro por devolver")
        self.assertIn("wompi-2", admin.body)
        # Ninguna liquidación para el artista: la obra no se vendió
        self.assertFalse(Payout.objects.exists())

    def test_el_mismo_pago_tardio_repetido_no_avisa_dos_veces(self):
        self._evento("DECLINED", "wompi-1")
        self._evento("APPROVED", "wompi-2")
        self._evento("APPROVED", "wompi-2")
        self.assertEqual(self._avisos("PAYMENT_TO_REFUND"), 1)
        self.assertEqual(Transaction.objects.filter(order=self.order).count(), 2)

    def test_un_rechazo_que_se_vuelve_aprobado_con_el_mismo_id_tambien_queda_por_reembolsar(self):
        self._evento("DECLINED", "wompi-1")
        self._evento("APPROVED", "wompi-1")
        self.assertEqual(self._estado_orden(), Order.Status.CANCELADO)
        self.assertEqual(self._tx("wompi-1").status, Transaction.Status.POR_REEMBOLSAR)

    def test_si_wompi_anula_el_cobro_tardio_queda_reembolsado_sin_tocar_el_pedido(self):
        self._evento("DECLINED", "wompi-1")
        self._evento("APPROVED", "wompi-2")
        self._evento("VOIDED", "wompi-2")
        tx = self._tx("wompi-2")
        self.assertEqual(tx.status, Transaction.Status.REEMBOLSADO)
        self.assertEqual(tx.refund_reference, "Wompi VOIDED")
        self.assertIsNotNone(tx.refunded_at)
        self.assertIsNone(tx.refunded_by)
        self.assertEqual(self._estado_orden(), Order.Status.CANCELADO)
        self.assertEqual(
            Notification.objects.get(recipient=self.buyer, notification_type="PAYMENT_REFUNDED").title,
            "Te devolvimos un cobro",
        )
        # Ya devuelto: otro evento de ese cobro no lo cambia ni vuelve a avisar
        self._evento("APPROVED", "wompi-2")
        self._evento("REFUNDED", "wompi-2")
        self.assertEqual(self._tx("wompi-2").status, Transaction.Status.REEMBOLSADO)
        self.assertEqual(self._avisos("PAYMENT_REFUNDED"), 1)

    def test_un_evento_en_curso_del_cobro_por_reembolsar_no_lo_cambia(self):
        self._evento("DECLINED", "wompi-1")
        self._evento("APPROVED", "wompi-2")
        self._evento("PENDING", "wompi-2")
        self.assertEqual(self._tx("wompi-2").status, Transaction.Status.POR_REEMBOLSAR)


class CobroRepetidoTests(CobrosAparteBase):
    def test_un_segundo_cobro_sobre_un_pedido_pagado_queda_por_reembolsar(self):
        self._evento("APPROVED", "wompi-1")
        self._evento("APPROVED", "wompi-2")
        self.assertEqual(self._estado_orden(), Order.Status.PAGADO)
        self.assertEqual(self._tx("wompi-1").status, Transaction.Status.APROBADO)
        repetido = self._tx("wompi-2")
        self.assertEqual(repetido.status, Transaction.Status.POR_REEMBOLSAR)
        self.assertEqual(repetido.refund_reason, Transaction.RefundReason.REPETIDO)
        comprador = Notification.objects.get(recipient=self.buyer, notification_type="PAYMENT_TO_REFUND")
        self.assertIn("ya estaba pagado", comprador.body)
        self.assertEqual(self._avisos("PAYMENT_WEBHOOK"), 1)

    def test_el_reembolso_del_cobro_repetido_no_reembolsa_el_pedido_ni_anula_la_liquidacion(self):
        # Antes: el REFUNDED del cobro repetido marcaba REEMBOLSADO el pedido pagado y anulaba lo del artista
        self._evento("APPROVED", "wompi-1")
        self._evento("APPROVED", "wompi-2")
        self._evento("REFUNDED", "wompi-2")
        self.assertEqual(self._estado_orden(), Order.Status.PAGADO)
        self.assertEqual(self._tx("wompi-1").status, Transaction.Status.APROBADO)
        self.assertEqual(self._tx("wompi-2").status, Transaction.Status.REEMBOLSADO)
        self.assertFalse(Payout.objects.filter(order=self.order, status=Payout.Status.ANULADA).exists())
        self.assertTrue(Payout.objects.filter(order=self.order).exists())

    def test_el_reembolso_del_cobro_bueno_si_reembolsa_el_pedido(self):
        self._evento("APPROVED", "wompi-1")
        self._evento("APPROVED", "wompi-2")
        self._evento("REFUNDED", "wompi-1")
        self.assertEqual(self._estado_orden(), Order.Status.REEMBOLSADO)
        self.assertEqual(self._tx("wompi-1").status, Transaction.Status.REEMBOLSADO)
        self.assertEqual(self._tx("wompi-2").status, Transaction.Status.POR_REEMBOLSAR)


class EventosFueraDeOrdenTests(CobrosAparteBase):
    def test_un_rechazo_tardio_no_cambia_la_transaccion_aprobada(self):
        self._evento("APPROVED", "wompi-1")
        self._evento("DECLINED", "wompi-1")
        self.assertEqual(self._tx("wompi-1").status, Transaction.Status.APROBADO)
        self.assertEqual(self._estado_orden(), Order.Status.PAGADO)

    def test_una_aprobacion_tardia_no_deshace_el_reembolso(self):
        self._evento("APPROVED", "wompi-1")
        self._evento("REFUNDED", "wompi-1")
        self._evento("APPROVED", "wompi-1")
        self.assertEqual(self._tx("wompi-1").status, Transaction.Status.REEMBOLSADO)
        self.assertEqual(self._estado_orden(), Order.Status.REEMBOLSADO)
        self.assertEqual(self._avisos("PAYMENT_TO_REFUND"), 0)

    def test_el_evento_del_primer_cobro_llega_despues_de_otro_y_se_aplica_a_su_transaccion(self):
        # Antes se tomaba siempre la transacción más reciente y se creaba otra fila por cada id distinto
        self._evento("DECLINED", "wompi-1")
        self._evento("APPROVED", "wompi-2")
        self._evento("DECLINED", "wompi-1")
        self.assertEqual(Transaction.objects.filter(order=self.order).count(), 2)


class MontoDistintoReembolsoTests(CobrosAparteBase):
    def test_si_wompi_devuelve_el_cobro_por_otro_monto_queda_reembolsado(self):
        self._evento("APPROVED", "wompi-9", amount_in_cents=25000000)
        self.assertEqual(self._tx("wompi-9").status, Transaction.Status.MONTO_DISTINTO)
        self.assertEqual(self._tx("wompi-9").refund_reason, Transaction.RefundReason.MONTO_DISTINTO)
        r = self._evento("REFUNDED", "wompi-9", amount_in_cents=25000000)
        self.assertEqual(r.status_code, 200)
        self.assertEqual(self._tx("wompi-9").status, Transaction.Status.REEMBOLSADO)
        self.assertEqual(self._estado_orden(), Order.Status.PENDIENTE)

    def test_un_reembolso_por_otro_monto_sin_cobro_registrado_sigue_rechazandose(self):
        r = self._evento("REFUNDED", "wompi-desconocido", amount_in_cents=25000000)
        self.assertEqual(r.status_code, 400)


class AdminCobrosPorDevolverTests(CobrosAparteBase):
    def setUp(self):
        super().setUp()
        self._evento("DECLINED", "wompi-1")
        self._evento("APPROVED", "wompi-2")
        self.tx = self._tx("wompi-2")
        self.client.force_authenticate(self.admin)

    def test_la_lista_filtra_los_cobros_por_devolver_y_muestra_el_motivo(self):
        (fila,) = self.client.get(ADMIN, {"status": "POR_DEVOLVER"}).data
        self.assertEqual(fila["id"], str(self.tx.id))
        self.assertEqual(fila["refund_reason"], "FUERA_DE_PLAZO")
        self.assertEqual(fila["wompi_transaction_id"], "wompi-2")
        self.assertEqual((fila["refund_reference"], fila["refunded_at"], fila["refunded_by"]), ("", None, ""))
        self.assertEqual(len(self.client.get(ADMIN, {"status": "RECHAZADO"}).data), 1)
        self.assertEqual(len(self.client.get(ADMIN).data), 2)

    def test_un_estado_desconocido_responde_400(self):
        r = self.client.get(ADMIN, {"status": "INVENTADO"})
        self.assertEqual(r.status_code, 400)

    def test_registrar_el_reembolso_lo_cierra_y_avisa_al_comprador(self):
        antes = self.tx.status
        r = self.client.post(f"{ADMIN}{self.tx.id}/refund/", {"reference": "  RF-2026-001 "}, format="json")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.data["status"], "REEMBOLSADO")
        self.assertEqual(r.data["refund_reference"], "RF-2026-001")
        self.assertEqual(r.data["refunded_by"], self.admin.email)
        self.tx.refresh_from_db()
        self.assertEqual(self.tx.refunded_by, self.admin)
        self.assertEqual(self._avisos("PAYMENT_REFUNDED"), 1)
        self.assertEqual(self.client.get(ADMIN, {"status": "POR_DEVOLVER"}).data, [])
        # HU-42: el cambio manual del cobro queda en el registro de auditoría
        registro = AuditLog.objects.get(action=AuditLog.Action.COBRO_REEMBOLSADO)
        self.assertEqual(
            (registro.actor, registro.target_type, registro.target_id, registro.target_label, registro.changes,
             registro.detail),
            (self.admin, "cobro", str(self.tx.id), f"Orden {str(self.tx.order_id)[:8].upper()}",
             {"status": [antes, "REEMBOLSADO"]}, "RF-2026-001"),
        )
        # Dos veces no: ya no está por devolver
        r = self.client.post(f"{ADMIN}{self.tx.id}/refund/", {"reference": "RF-2026-001"}, format="json")
        self.assertEqual(r.status_code, 409)
        self.assertEqual(self._avisos("PAYMENT_REFUNDED"), 1)

    def test_sin_referencia_o_con_una_muy_larga_responde_400(self):
        for referencia in ("", "   ", "x" * 121):
            r = self.client.post(f"{ADMIN}{self.tx.id}/refund/", {"reference": referencia}, format="json")
            self.assertEqual(r.status_code, 400)
        self.assertEqual(self.client.post(f"{ADMIN}{self.tx.id}/refund/", {}, format="json").status_code, 400)

    def test_un_cobro_que_no_esta_por_devolver_responde_409(self):
        rechazado = self._tx("wompi-1")
        r = self.client.post(f"{ADMIN}{rechazado.id}/refund/", {"reference": "RF-1"}, format="json")
        self.assertEqual(r.status_code, 409)
        self.assertEqual(r.data["detail"], "Este cobro no está por devolver.")

    def test_una_transaccion_inexistente_responde_404(self):
        r = self.client.post(f"{ADMIN}{uuid.uuid4()}/refund/", {"reference": "RF-1"}, format="json")
        self.assertEqual(r.status_code, 404)

    def test_solo_la_administracion_registra_reembolsos(self):
        self.client.force_authenticate(self.buyer)
        self.assertEqual(self.client.post(f"{ADMIN}{self.tx.id}/refund/", {"reference": "x"}).status_code, 403)
        self.client.force_authenticate(None)
        self.assertEqual(self.client.post(f"{ADMIN}{self.tx.id}/refund/", {"reference": "x"}).status_code, 401)


class AvisosSinPedidoTests(APITestCase):
    def test_sin_pedido_no_avisa_a_nadie(self):
        for tipo in ("PAYMENT_TO_REFUND", "PAYMENT_REFUNDED"):
            self.assertEqual(build_inbox_items(tipo, {"order_id": str(uuid.uuid4())}), [])

    def test_el_aviso_al_admin_sin_id_de_wompi_lo_dice(self):
        admin = AdminUserFactory()
        order = Order.objects.create(buyer=UserFactory(), total_amount="1000.00")
        items = build_inbox_items("PAYMENT_TO_REFUND", {"order_id": str(order.id), "amount": "1000.00"})
        del_admin = next(item for item in items if item.recipient_id == admin.id)
        self.assertIn("sin id", del_admin.body)
