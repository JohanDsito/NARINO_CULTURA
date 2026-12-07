"""V-0037 (F, RF46): «Tengo un problema». El comprador reporta un problema desde que paga hasta el 5.º día hábil
después de la entrega; el envío queda EN_RECLAMO y el pago al artista, retenido. Pedir cancelar lo acepta el artista
(o se acepta solo si pasó el plazo de despacho); el retracto se reembolsa cuando el artista recibe la obra; lo demás
lo decide la administración, que reembolsa por Wompi o por transferencia a la cuenta que escribe el comprador."""
from datetime import date, datetime, time, timedelta
from unittest.mock import patch
from uuid import uuid4

from django.core.files.base import ContentFile
from django.core.files.storage import default_storage
from django.core.files.uploadedfile import SimpleUploadedFile
from django.db import connection
from django.test import SimpleTestCase
from django.test.utils import CaptureQueriesContext
from django.utils import timezone

from apps.administration.models import AuditLog
from apps.artworks.models import Artwork
from apps.marketplace.models import Order
from apps.notifications.models import Notification, NotificationLog
from apps.payments.models import Payout
from apps.shipping.models import Claim, ClaimPhoto, ClaimRefundAccount, Shipment, ShippingSettings
from apps.shipping.tests.test_pasos_del_envio import PNG, EnvioPagadoBase
from apps.users.tests.test_aceptacion_legal import sin_aceptar
from services import notification_emails, notification_inbox, reclamo_service, shipment_service, shipping_service
from services.notification_emails import build_notification_email
from services.notification_reclamos import TIPOS, avisos
from services.pendientes_de_la_cuenta import pendientes
from tests.factories import AdminUserFactory, UserFactory

S = Shipment.Status
R = Claim.Reason
C = Claim.Status

# Entregado el martes 3 de noviembre de 2026: el plazo para reclamar va hasta el 5.º día hábil, el martes 10
# (miércoles 4, jueves 5, viernes 6, lunes 9 y martes 10), y el pago se libera el miércoles 11
ENTREGA = date(2026, 11, 3)
FIN = date(2026, 11, 10)
LIBERA = date(2026, 11, 11)

CUENTA = {
    "holder_name": "Carmen Rosero",
    "document_type": "CC",
    "document_number": "1085123456",
    "method": "BANCO",
    "bank_name": "Bancolombia",
    "account_type": "AHORROS",
    "account_number": "12345678901",
}


def el_dia(dia: date, hora: int = 10):
    """Hoy es `dia` a la `hora` en Colombia (para todo lo que usa `timezone.now` y `timezone.localdate`)."""
    return patch("django.utils.timezone.now", return_value=timezone.make_aware(datetime.combine(dia, time(hora))))


def foto(n=0, contenido=PNG):
    return SimpleUploadedFile(f"foto{n}.png", contenido, content_type="image/png")


class ReclamoBase(EnvioPagadoBase):
    """Carmen pagó el cuadro de Ana ($100.000 + $15.000 de envío a Ipiales) y la vasija de Luis (recoger)."""

    def setUp(self):
        super().setUp()
        self._pagar()
        self.admin = AdminUserFactory()

    # ---- Pasos ----

    def _reclamar(self, reason, description="", photos=(), envio=None, user=None):
        self._como(user or self.buyer)
        datos = {"reason": reason, "description": description}
        if photos:
            datos["photos"] = list(photos)
        return self.client.post(f"/api/v1/shipping/shipments/{(envio or self.envio).id}/claim/", datos,
                                format="multipart")

    def _paso(self, paso, user, datos=None, claim=None):
        self._como(user)
        claim_id = (claim or self._claim()).id
        return self.client.post(f"/api/v1/shipping/claims/{claim_id}/{paso}/", datos or {}, format="json")

    def _admin(self, paso, datos=None, claim=None):
        self._como(self.admin)
        claim_id = (claim or self._claim()).id
        return self.client.post(f"/api/v1/admin/claims/{claim_id}/{paso}/", datos or {}, format="json")

    def _enviado(self):
        Shipment.objects.filter(id=self.envio.id).update(status=S.ENVIADO, shipped_at=timezone.now())
        self.envio.refresh_from_db()

    def _entregado(self, dia=ENTREGA):
        self._enviado()
        with el_dia(dia):
            shipment_service.confirmar_recibido(shipment_id=self.envio.id, user=self.buyer)
        self.envio.refresh_from_db()

    # ---- Lo que queda ----

    def _claim(self, envio=None):
        return Claim.objects.filter(shipment=envio or self.envio).latest("created_at")

    def _payout(self, envio=None):
        envio = envio or self.envio
        return Payout.objects.get(order=self.order, artist=envio.seller)

    def _del_pedido(self, envio=None):
        """El envío como lo ve el comprador en su pedido."""
        self._como(self.buyer)
        r = self.client.get(f"/api/v1/marketplace/orders/{self.order.id}/")
        return next(s for s in r.data["shipments"] if s["id"] == str((envio or self.envio).id))

    def _titulos(self, user, tipo):
        return list(Notification.objects.filter(recipient=user, notification_type=tipo).values_list("title", flat=True))

    def _aviso(self, user, tipo):
        return Notification.objects.filter(recipient=user, notification_type=tipo).latest("created_at")

    def _correo(self, tipo, para="COMPRADOR"):
        log = next(log for log in NotificationLog.objects.filter(notification_type=tipo).order_by("-sent_at")
                   if log.payload.get("para") == para)
        return build_notification_email(log)


class PlazoTests(ReclamoBase):
    """La frontera del plazo es una sola: reclamar, liberar el pago y cerrar la venta la usan igual."""

    def test_el_ultimo_dia_habil_si_deja_reclamar_y_el_siguiente_no(self):
        self._entregado()
        self.assertEqual(shipping_service.fin_del_plazo_de_reclamo(ENTREGA), FIN)
        with el_dia(FIN, 23):
            motivos = [m["code"] for m in self._del_pedido()["claim_reasons"]]
            self.assertEqual(motivos, [R.NO_LLEGO, R.DANADA, R.NO_CORRESPONDE, R.RETRACTO])
            self.assertFalse(shipping_service.venta_cerrada(self.envio))
        with el_dia(LIBERA, 0):
            self.assertEqual(self._del_pedido()["claim_reasons"], [])
            self.assertTrue(shipping_service.venta_cerrada(self.envio))
            r = self._reclamar(R.DANADA, "Llegó rota")
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["detail"], "El plazo para reportar un problema con este pedido terminó.")

    def test_el_pago_se_libera_el_dia_siguiente_al_fin_del_plazo(self):
        self._entregado()
        self.assertEqual(self._payout().release_at, LIBERA)
        with el_dia(FIN):
            self.assertEqual(shipment_service.liberar_pagos(), 0)
        with el_dia(LIBERA):
            self.assertEqual(shipment_service.liberar_pagos(), 1)

    def test_los_motivos_segun_como_va_el_envio(self):
        self.assertEqual(self._del_pedido()["claim_reasons"], [{"code": "CANCELAR", "label": "Quiero cancelar el pedido"}])
        self._enviado()
        self.assertEqual(self._del_pedido()["claim_reasons"], [{"code": "NO_LLEGO", "label": "No ha llegado"}])
        for estado, motivos in ((S.LISTO_PARA_RECOGER, (R.NO_LLEGO,)), (S.EN_RECLAMO, ()), (S.CANCELADO, ())):
            self.envio.status = estado
            self.assertEqual(reclamo_service.motivos(self.envio), motivos)


class SinPagarTests(EnvioPagadoBase):
    def test_una_orden_sin_pagar_no_tiene_que_reportar(self):
        self._como(self.buyer)
        r = self.client.get(f"/api/v1/marketplace/orders/{self.order.id}/")
        self.assertEqual([(s["claim"], s["claim_reasons"]) for s in r.data["shipments"]], [(None, []), (None, [])])
        r = self.client.post(f"/api/v1/shipping/shipments/{self.envio.id}/claim/", {"reason": "CANCELAR"}, format="json")
        self.assertEqual((r.status_code, r.data["detail"]), (400, "Esta orden todavía no está pagada."))


class AbrirTests(ReclamoBase):
    def test_no_llego_avisa_a_los_dos_y_a_la_administracion(self):
        self._enviado()
        r = self._reclamar(R.NO_LLEGO, "  Han pasado 6 días y la guía no se mueve.  ")
        self.assertEqual(r.status_code, 200, r.data)
        self.assertEqual((r.data["status"], r.data["claim_reasons"]), (S.EN_RECLAMO, []))
        claim = r.data["claim"]
        self.assertEqual(
            (claim["reason"], claim["reason_display"], claim["status"], claim["description"], claim["amount"]),
            ("NO_LLEGO", "No ha llegado", "ABIERTO", "Han pasado 6 días y la guía no se mueve.", "115000.00"),
        )
        self.assertEqual((claim["needs_refund_account"], claim["refund_account"]), (False, ""))
        self.assertEqual(self._claim().previous_status, S.ENVIADO)
        self.assertIsNone(self._claim().hold_days_left)
        self.assertEqual(str(self._claim()), f"{self.envio.id} · NO_LLEGO · ABIERTO")
        # El comprador, el artista y la administración
        self.assertEqual(self._titulos(self.buyer, "RECLAMO_ABIERTO"), ["Recibimos tu reporte"])
        self.assertIn("Reportaste «No ha llegado»", self._aviso(self.buyer, "RECLAMO_ABIERTO").body)
        self.assertEqual(self._titulos(self.ana.user, "RECLAMO_ABIERTO"), ["Un comprador reportó un problema"])
        al_admin = self._aviso(self.admin, "RECLAMO_ABIERTO")
        self.assertEqual((al_admin.title, al_admin.data["url"]), ("Reclamo nuevo", "/admin/claims"))
        self.assertIn("Carmen", al_admin.body)
        correo = self._correo("RECLAMO_ABIERTO")
        self.assertEqual((correo.to, correo.subject), (self.buyer.email, "Recibimos tu reporte — Nariño Cultura"))
        self.assertIn(("Pedido", str(self.order.id)[:8].upper()), correo.context["details"])
        correo = self._correo("RECLAMO_ABIERTO", "ARTISTA")
        self.assertEqual((correo.to, correo.context["label"]), (self.ana.user.email, "Ver mis ventas"))
        # Mientras tanto el pago al artista sigue retenido
        self.assertEqual(self._payout().status, Payout.Status.RETENIDA)

    def test_cuenta_que_paso_con_hasta_cinco_fotos(self):
        self._entregado()
        with el_dia(ENTREGA + timedelta(days=2)):
            r = self._reclamar(R.DANADA)
            self.assertEqual((r.status_code, r.data["detail"]), (400, "Cuéntanos qué pasó."))
            r = self._reclamar(R.DANADA, "El marco llegó partido", [foto(n) for n in range(6)])
            self.assertEqual(r.data["photos"], ["Puedes adjuntar hasta 5 fotos."])
            r = self._reclamar(R.DANADA, "El marco llegó partido", [foto(0, b"no es una imagen")])
            self.assertEqual(r.status_code, 400)
            self.assertIn("photos", r.data)
            r = self._reclamar(R.DANADA, "El marco llegó partido", [foto(n) for n in range(5)])
        self.assertEqual(r.status_code, 200, r.data)
        self.assertEqual(len(r.data["claim"]["photos"]), 5)
        # Abierto el jueves 5: le faltaban el viernes 6, el lunes 9 y el martes 10
        self.assertEqual(self._claim().hold_days_left, 3)
        self.assertEqual(self._claim().previous_status, S.ENTREGADO)

    def test_el_servicio_tampoco_deja_mas_de_cinco_fotos(self):
        self._enviado()
        with self.assertRaisesMessage(reclamo_service.ClaimStateError, "Puedes adjuntar hasta 5 fotos."):
            reclamo_service.abrir(shipment_id=self.envio.id, user=self.buyer, reason=R.NO_LLEGO, description="Nada",
                                  photos=[foto(n) for n in range(6)])

    def test_el_motivo_es_el_del_momento_del_envio(self):
        r = self._reclamar(R.NO_LLEGO, "Nada")
        self.assertEqual(r.data["detail"], "Tu pedido todavía no sale: puedes pedir cancelarlo.")
        self._enviado()
        r = self._reclamar(R.DANADA, "Rota")
        self.assertEqual(r.data["detail"], "Tu pedido todavía no se ha entregado: puedes reportar que no ha llegado.")
        self._entregado()
        with el_dia(ENTREGA):
            r = self._reclamar(R.CANCELAR)
        self.assertEqual(r.data["detail"], "Ese motivo no aplica a un pedido entregado.")
        r = self._reclamar("OTRO")
        self.assertEqual(r.data["reason"], ["Elige qué pasó."])

    def test_un_reclamo_a_la_vez_y_el_envio_no_avanza(self):
        self._enviado()
        self._reclamar(R.NO_LLEGO, "Nada")
        r = self._reclamar(R.NO_LLEGO, "Sigue sin llegar")
        self.assertEqual(r.data["detail"], "Ya reportaste un problema con este pedido: te avisamos cuando se resuelva.")
        self._como(self.buyer)
        r = self.client.post(f"/api/v1/shipping/shipments/{self.envio.id}/received/")
        self.assertEqual(r.data["detail"], "Ya reportaste un problema con este pedido: te avisamos cuando se resuelva.")
        # El artista tampoco da pasos mientras tanto
        Shipment.objects.filter(id=self.recoger.id).update(status=S.LISTO_PARA_RECOGER)
        self._reclamar(R.NO_LLEGO, "No me han abierto el taller", envio=self.recoger)
        self.recoger.refresh_from_db()
        self._como(self.luis.user)
        r = self.client.post(f"/api/v1/shipping/shipments/{self.recoger.id}/deliver/",
                             {"code": self.recoger.pickup_code}, format="json")
        self.assertEqual(
            r.data["detail"],
            "Este pedido tiene un reclamo abierto: respóndelo en tu venta o espera la decisión de la administración.",
        )

    def test_solo_su_comprador_lo_abre(self):
        self.assertEqual(self._reclamar(R.CANCELAR, user=UserFactory()).status_code, 404)
        self.assertEqual(self._reclamar(R.CANCELAR, user=self.ana.user).status_code, 404)
        self.assertEqual(self._reclamar(R.CANCELAR, user=self.admin).status_code, 403)
        self.assertFalse(Claim.objects.exists())

    def test_una_cancelacion_no_lleva_fotos(self):
        # Un cliente que cambió de motivo con fotos elegidas no las deja guardadas en la cancelación
        r = self._reclamar(R.CANCELAR, photos=[foto(), foto(1)])
        self.assertEqual((r.status_code, r.data["detail"]), (400, "Para cancelar no hacen falta fotos."))
        self.assertFalse(Claim.objects.exists())
        self.assertFalse(ClaimPhoto.objects.exists())

    def test_un_envio_cancelado_no_se_reclama(self):
        Shipment.objects.filter(id=self.envio.id).update(status=S.CANCELADO)
        r = self._reclamar(R.CANCELAR)
        self.assertEqual((r.status_code, r.data["detail"]), (400, "Este pedido está cancelado."))


class CancelarTests(ReclamoBase):
    """Antes del despacho: lo acepta el artista, o se acepta solo si ya pasó su plazo."""

    def test_el_artista_acepta_cancelar(self):
        r = self._reclamar(R.CANCELAR)
        self.assertEqual(r.status_code, 200, r.data)
        self.assertEqual(self._titulos(self.buyer, "RECLAMO_ABIERTO"), ["Recibimos tu solicitud de cancelación"])
        self.assertEqual(self._titulos(self.ana.user, "RECLAMO_ABIERTO"), ["Te piden cancelar un pedido"])
        # Otro artista no la acepta
        self.assertEqual(self._paso("accept-cancel", self.luis.user).status_code, 404)
        r = self._paso("accept-cancel", self.ana.user)
        self.assertEqual(r.status_code, 200, r.data)
        self.assertEqual((r.data["status"], r.data["claim"]["status"]), (S.CANCELADO, C.POR_REEMBOLSAR))
        self.assertNotIn("claim_reasons", r.data)
        self.assertEqual(self._claim().decided_by, Claim.DecidedBy.ARTISTA)
        self.cuadro.refresh_from_db()
        self.assertEqual(self.cuadro.status, Artwork.Status.DISPONIBLE)
        self.assertEqual(self._payout().status, Payout.Status.ANULADA)
        al_comprador = self._aviso(self.buyer, "CANCELACION_ACEPTADA")
        self.assertEqual(al_comprador.title, "Cancelamos tu pedido")
        self.assertTrue(al_comprador.body.startswith("Ana Pérez aceptó cancelar tu pedido."))
        al_artista = self._aviso(self.ana.user, "CANCELACION_ACEPTADA")
        self.assertEqual(al_artista.title, "Se canceló un pedido")
        self.assertTrue(al_artista.body.startswith("Aceptaste cancelar el pedido"))
        self.assertEqual(self._titulos(self.admin, "CANCELACION_ACEPTADA"), ["Cancelación por reembolsar"])
        # La orden sigue pagada: falta el reembolso y la vasija de Luis sigue su curso
        self.order.refresh_from_db()
        self.assertEqual(self.order.status, Order.Status.PAGADO)
        r = self._paso("accept-cancel", self.ana.user)
        self.assertEqual((r.status_code, r.data["detail"]), (400, "Esta solicitud de cancelación ya se resolvió."))

    def test_pasado_el_plazo_de_despacho_se_cancela_sola(self):
        Shipment.objects.filter(id=self.envio.id).update(dispatch_due_date=timezone.localdate() - timedelta(days=1))
        r = self._reclamar(R.CANCELAR)
        self.assertEqual((r.data["status"], r.data["claim"]["status"]), (S.CANCELADO, C.POR_REEMBOLSAR))
        self.assertEqual(self._claim().decided_by, Claim.DecidedBy.AUTOMATICA)
        self.assertFalse(NotificationLog.objects.filter(notification_type="RECLAMO_ABIERTO").exists())
        self.assertTrue(self._aviso(self.buyer, "CANCELACION_ACEPTADA").body.startswith(
            "Ana Pérez pasó su plazo de despacho, así que cancelamos tu pedido."))
        self.assertTrue(self._aviso(self.ana.user, "CANCELACION_ACEPTADA").body.startswith(
            "Pasó tu plazo de despacho y el comprador pidió cancelar el pedido"))

    def test_una_cancelacion_rechazada_no_deja_al_artista_atrasado(self):
        from apps.shipping.tasks import send_shipment_reminders

        # El lunes 23 de noviembre pide cancelar; al artista le faltan el martes 24 y el miércoles 25
        Shipment.objects.filter(id=self.envio.id).update(
            dispatch_due_date=date(2026, 11, 25), dispatch_reminder_sent_at=timezone.now()
        )
        with el_dia(date(2026, 11, 23)):
            self._reclamar(R.CANCELAR)
        self.assertEqual(self._claim().dispatch_days_left, 2)
        # Cinco días después la administración la rechaza: el plazo sigue con esos 2 días hábiles desde hoy
        with el_dia(date(2026, 11, 28)):
            r = self._admin("resolve", {"decision": "ARTISTA", "note": "Ya estaba empacada."})
            self.assertEqual((r.data["shipment"]["status"], r.data["shipment"]["dispatch_due_date"]),
                             (S.POR_DESPACHAR, "2026-12-01"))
            self.assertEqual(send_shipment_reminders()["atrasados"], 0)
        self.assertFalse(NotificationLog.objects.filter(notification_type="SHIPMENT_LATE").exists())
        # Y el recordatorio del día antes vuelve a salir, para el plazo nuevo
        with el_dia(date(2026, 11, 30)):
            self.assertEqual(send_shipment_reminders()["recordatorios"], 1)

    def test_reembolso_por_wompi_y_la_orden_se_cierra_con_el_ultimo_envio(self):
        self._reclamar(R.CANCELAR)
        r = self._admin("refund", {"refund_method": "WOMPI", "refund_reference": "r-1"})
        self.assertEqual((r.status_code, r.data["detail"]), (400, "Este reclamo no está por reembolsar."))
        self._paso("accept-cancel", self.ana.user)
        r = self._admin("refund", {"refund_method": "WOMPI", "refund_reference": "  wompi-r-1 "})
        self.assertEqual(r.status_code, 200, r.data)
        self.assertEqual((r.data["status"], r.data["refund_reference"]), (C.REEMBOLSADO, "wompi-r-1"))
        claim = self._claim()
        self.assertEqual((claim.refunded_by, claim.refund_method), (self.admin, Claim.RefundMethod.WOMPI))
        # Solo el paso que se hizo: el intento rechazado (400) no deja registro
        self.assertEqual(list(AuditLog.objects.values_list("action", "target_id", "detail")),
                         [(AuditLog.Action.RECLAMO_REEMBOLSADO, str(claim.id), "wompi-r-1")])
        al_comprador = self._aviso(self.buyer, "REEMBOLSO_HECHO")
        self.assertEqual(al_comprador.title, "Te devolvimos tu dinero")
        self.assertIn("por Wompi, al mismo medio con que pagaste", al_comprador.body)
        self.assertIn(("Referencia del reembolso", "wompi-r-1"), self._correo("REEMBOLSO_HECHO").context["details"])
        r = self._admin("refund", {"refund_method": "WOMPI", "refund_reference": "otra"})
        self.assertEqual(r.data["detail"], "Este reclamo ya está reembolsado.")
        self.order.refresh_from_db()
        self.assertEqual(self.order.status, Order.Status.PAGADO)
        # La vasija de Luis también se cancela: con su reembolso por hacer la orden sigue pagada; hecho, se cierra
        self._reclamar(R.CANCELAR, envio=self.recoger)
        luis = self._claim(self.recoger)
        self._paso("accept-cancel", self.luis.user, claim=luis)
        self.order.refresh_from_db()
        self.assertEqual(self.order.status, Order.Status.PAGADO)
        self._admin("refund", {"refund_method": "WOMPI", "refund_reference": "wompi-r-2"}, claim=luis)
        self.order.refresh_from_db()
        self.assertEqual(self.order.status, Order.Status.REEMBOLSADO)

    def test_reembolso_por_transferencia_con_la_cuenta_del_comprador(self):
        self._reclamar(R.CANCELAR)
        r = self._admin("request-account")
        self.assertEqual((r.status_code, r.data["detail"]), (400, "Este reclamo no está por reembolsar."))
        self._paso("accept-cancel", self.ana.user)
        r = self._paso("refund-account", self.buyer, CUENTA)
        self.assertEqual((r.status_code, r.data["detail"]), (400, "Este reembolso no necesita una cuenta."))
        r = self._admin("request-account")
        self.assertEqual((r.status_code, r.data["refund_method"]), (200, "TRANSFERENCIA"))
        self.assertTrue(AuditLog.objects.filter(action=AuditLog.Action.RECLAMO_CUENTA_PEDIDA).exists())
        self.assertEqual(self._titulos(self.buyer, "CUENTA_PARA_REEMBOLSO"), ["Escribe la cuenta para tu reembolso"])
        self.assertEqual(self._del_pedido()["claim"]["needs_refund_account"], True)
        r = self._admin("refund", {"refund_method": "TRANSFERENCIA", "refund_reference": "tr-1"})
        self.assertEqual(r.data["detail"], "El comprador todavía no escribe la cuenta para el reembolso.")
        # Solo el comprador, y con datos válidos
        self.assertEqual(self._paso("refund-account", UserFactory(), CUENTA).status_code, 404)
        r = self._paso("refund-account", self.buyer, {**CUENTA, "account_number": "12"})
        self.assertEqual(r.status_code, 400)
        r = self._paso("refund-account", self.buyer, CUENTA)
        self.assertEqual(r.status_code, 200, r.data)
        self.assertEqual(r.data["claim"]["refund_account"], "Bancolombia •••• 8901")
        # La administración la ve completa en el reclamo
        self._como(self.admin)
        detalle = self.client.get(f"/api/v1/admin/claims/{self._claim().id}/").data
        self.assertEqual((detalle["refund_account"]["account_number"], detalle["refund_account_ready"]),
                         ("12345678901", True))
        r = self._admin("refund", {"refund_method": "TRANSFERENCIA", "refund_reference": "tr-1"})
        self.assertEqual(r.data["status"], C.REEMBOLSADO)
        # Hecho el reembolso, la cuenta queda solo con los últimos dígitos
        cuenta = ClaimRefundAccount.objects.get()
        self.assertEqual((cuenta.account_number, cuenta.document_number), ("8901", ""))
        self.assertIn("por transferencia a Bancolombia •••• 8901", self._aviso(self.buyer, "REEMBOLSO_HECHO").body)
        self.assertEqual(self._del_pedido()["claim"]["needs_refund_account"], False)

    def test_la_cuenta_puede_ser_nequi(self):
        cuenta = ClaimRefundAccount(method="NEQUI", nequi_phone="3001234567")
        self.assertEqual(cuenta.cuenta(), "Nequi •••• 4567")


class RetractoTests(ReclamoBase):
    """El retracto: la obra vuelve a la dirección de devolución del artista y se reembolsa cuando la recibe."""

    def _retracto(self):
        self._entregado()
        with el_dia(ENTREGA):
            r = self._reclamar(R.RETRACTO)
        self.assertEqual(r.status_code, 200, r.data)
        return r

    def test_con_la_direccion_de_devolucion_de_envios(self):
        ShippingSettings.objects.filter(artist=self.ana).update(return_address="Calle 20 # 30-10, Pasto")
        r = self._retracto()
        self.assertEqual(r.data["claim"]["return_address"], "Calle 20 # 30-10, Pasto")
        al_comprador = self._correo("RECLAMO_ABIERTO")
        self.assertEqual(al_comprador.subject, "Cómo devolver tu obra — Nariño Cultura")
        self.assertIn(("Dirección de devolución", "Calle 20 # 30-10, Pasto"), al_comprador.context["details"])
        self.assertIn("Le dimos tu dirección de devolución: Calle 20 # 30-10, Pasto.",
                      self._aviso(self.ana.user, "RECLAMO_ABIERTO").body)
        r = self._paso("return-received", self.ana.user)
        self.assertEqual(r.status_code, 200, r.data)
        self.assertEqual((r.data["status"], r.data["claim"]["status"]), (S.CANCELADO, C.POR_REEMBOLSAR))
        self.assertIsNotNone(r.data["claim"]["returned_at"])
        self.cuadro.refresh_from_db()
        self.assertEqual(self.cuadro.status, Artwork.Status.DISPONIBLE)
        self.assertEqual(self._payout().status, Payout.Status.ANULADA)
        self.assertEqual(self._titulos(self.buyer, "DEVOLUCION_RECIBIDA"), ["El artista recibió tu devolución"])
        self.assertEqual(self._titulos(self.admin, "DEVOLUCION_RECIBIDA"), ["Retracto por reembolsar"])
        for paso, datos in (("return-received", None), ("return-address", {"address": "Otra"})):
            r = self._paso(paso, self.ana.user, datos)
            self.assertEqual((r.status_code, r.data["detail"]), (400, "Esta devolución ya se resolvió."))

    def test_sin_direccion_de_devolucion_es_la_del_punto_de_entrega(self):
        r = self._retracto()
        self.assertEqual(r.data["claim"]["return_address"], "Taller de la calle 18 # 25-40, Pasto")

    def test_sin_ninguna_direccion_el_artista_la_escribe(self):
        ShippingSettings.objects.filter(artist=self.ana).update(pickup_address="", return_address="")
        r = self._retracto()
        self.assertEqual(r.data["claim"]["return_address"], "")
        self.assertEqual(self._titulos(self.buyer, "RECLAMO_ABIERTO"), ["Recibimos tu devolución"])
        self.assertIn("Escribe en «Mis ventas» a dónde te la devuelven", self._aviso(self.ana.user, "RECLAMO_ABIERTO").body)
        r = self._paso("return-address", self.ana.user, {"address": "  "})
        self.assertEqual(r.data["address"], ["Escribe la dirección de devolución."])
        self.assertEqual(self._paso("return-address", self.luis.user, {"address": "Otra"}).status_code, 404)
        r = self._paso("return-address", self.ana.user, {"address": "Carrera 5 # 6-7, Pasto"})
        self.assertEqual((r.status_code, r.data["claim"]["return_address"]), (200, "Carrera 5 # 6-7, Pasto"))
        correo = self._correo("DIRECCION_DE_DEVOLUCION")
        self.assertEqual((correo.to, correo.subject), (self.buyer.email, "Cómo devolver tu obra — Nariño Cultura"))

    def test_sin_envios_no_hay_direccion(self):
        ShippingSettings.objects.filter(artist=self.ana).delete()
        self.assertEqual(reclamo_service.direccion_de_devolucion(self.envio), "")

    def test_a_los_20_dias_sin_devolucion_avisa_a_la_administracion(self):
        self._retracto()
        with el_dia(ENTREGA + timedelta(days=19)):
            self.assertEqual(reclamo_service.avisar_retractos_sin_devolucion(), 0)
        with el_dia(ENTREGA + timedelta(days=20)):
            self.assertEqual(reclamo_service.avisar_retractos_sin_devolucion(), 1)
            self.assertEqual(reclamo_service.avisar_retractos_sin_devolucion(), 0)
            self._como(self.admin)
            lista = self.client.get("/api/v1/admin/claims/").data["results"]
        # Pedido el 3 de noviembre: hay que reembolsar a más tardar el 3 de diciembre, en 10 días
        self.assertEqual(lista[0]["refund_days_left"], 10)
        correo = self._correo("RETRACTO_SIN_DEVOLUCION", "ADMINISTRACION")
        self.assertEqual((correo.to, correo.subject),
                         ("narinocultura@gmail.com", "Un retracto espera la devolución — Nariño Cultura"))
        self.assertIn("a más tardar el 3 de diciembre", correo.context["body"])
        self.assertEqual(self._titulos(self.admin, "RETRACTO_SIN_DEVOLUCION"), ["Un retracto espera la devolución"])


class ResolverTests(ReclamoBase):
    def _danada(self, dia=ENTREGA + timedelta(days=2)):
        self._entregado()
        with el_dia(dia):
            self._reclamar(R.DANADA, "El marco llegó partido")

    def test_a_favor_del_artista_el_plazo_del_pago_sigue(self):
        self._danada()
        with el_dia(date(2026, 11, 20)):
            r = self._admin("resolve", {"decision": "ARTISTA", "note": "Las fotos muestran la obra bien embalada."})
        self.assertEqual(r.status_code, 200, r.data)
        self.assertEqual((r.data["status"], r.data["shipment"]["status"]), (C.RECHAZADO, S.ENTREGADO))
        # Le faltaban 3 días hábiles: viernes 20 → lunes 23, martes 24 y miércoles 25; se libera el jueves 26
        self.assertEqual(self._payout().release_at, date(2026, 11, 26))
        self.assertEqual(self._payout().status, Payout.Status.RETENIDA)
        claim = self._claim()
        self.assertEqual((claim.decided_by, claim.decided_by_admin), (Claim.DecidedBy.ADMINISTRACION, self.admin))
        correo = self._correo("RECLAMO_RESUELTO")
        self.assertEqual(correo.subject, "Tu reclamo se resolvió a favor del artista — Nariño Cultura")
        self.assertIn(("Razón", "Las fotos muestran la obra bien embalada."), correo.context["details"])
        self.assertEqual(self._titulos(self.ana.user, "RECLAMO_RESUELTO"), ["Un reclamo se resolvió a tu favor"])
        r = self._admin("resolve", {"decision": "ARTISTA", "note": "Otra vez"})
        self.assertEqual((r.status_code, r.data["detail"]), (400, "Este reclamo ya se resolvió."))

    def test_una_cancelacion_rechazada_vuelve_a_por_despachar(self):
        self._reclamar(R.CANCELAR)
        r = self._admin("resolve", {"decision": "ARTISTA", "note": "Ya estaba empacada."})
        self.assertEqual(r.data["shipment"]["status"], S.POR_DESPACHAR)
        registro = AuditLog.objects.get(action=AuditLog.Action.RECLAMO_RESUELTO)
        self.assertEqual((registro.target_type, registro.detail), ("reclamo", "A favor del artista: Ya estaba empacada."))
        self.assertIsNone(self._payout().release_at)

    def test_a_favor_del_comprador_por_wompi(self):
        self._danada()
        r = self._admin("resolve", {"decision": "COMPRADOR", "note": "La obra llegó rota.", "refund_method": "WOMPI",
                                    "refund_reference": "wompi-r-9"})
        self.assertEqual((r.data["status"], r.data["shipment"]["status"]), (C.REEMBOLSADO, S.CANCELADO))
        self.assertEqual(self._payout().status, Payout.Status.ANULADA)
        self.assertEqual(AuditLog.objects.get().detail, "A favor del comprador: La obra llegó rota.")
        # La obra la tiene el comprador: no vuelve a estar disponible
        self.cuadro.refresh_from_db()
        self.assertEqual(self.cuadro.status, Artwork.Status.VENDIDA)
        correo = self._correo("RECLAMO_RESUELTO")
        self.assertEqual(correo.subject, "Tu reclamo se resolvió a tu favor — Nariño Cultura")
        self.assertIn("por Wompi, al mismo medio con que pagaste", correo.context["body"])
        self.assertIn(("Referencia del reembolso", "wompi-r-9"), correo.context["details"])
        self.assertEqual(self._titulos(self.ana.user, "RECLAMO_RESUELTO"), ["Un reclamo se resolvió a favor del comprador"])

    def test_a_favor_del_comprador_por_transferencia(self):
        self._enviado()
        self._reclamar(R.NO_LLEGO, "Se perdió")
        r = self._admin("resolve", {"decision": "COMPRADOR", "note": "La transportadora la perdió.",
                                    "refund_method": "TRANSFERENCIA"})
        self.assertEqual((r.data["status"], r.data["refund_method"]), (C.POR_REEMBOLSAR, "TRANSFERENCIA"))
        self.assertIn("escribe en tu pedido la cuenta", self._aviso(self.buyer, "RECLAMO_RESUELTO").body)
        self.assertTrue(self._del_pedido()["claim"]["needs_refund_account"])

    def test_la_decision_lleva_a_favor_de_quien_como_y_por_que(self):
        self._enviado()
        self._reclamar(R.NO_LLEGO, "Se perdió")
        casos = (
            ({"note": "x"}, "decision", "Elige a favor de quién."),
            ({"decision": "ARTISTA", "note": " "}, "note", "Escribe la razón de la decisión."),
            ({"decision": "COMPRADOR", "note": "x"}, "refund_method", "Elige cómo se reembolsa."),
            ({"decision": "COMPRADOR", "note": "x", "refund_method": "WOMPI"}, "refund_reference",
             "Escribe la referencia del reembolso en Wompi."),
        )
        for datos, campo, mensaje in casos:
            r = self._admin("resolve", datos)
            self.assertEqual((r.status_code, r.data[campo]), (400, [mensaje]))
        r = self._admin("refund", {})
        self.assertEqual(r.data["refund_method"], ["Elige cómo se reembolsó."])

    def test_una_liquidacion_ya_pagada_queda_para_revision(self):
        self._danada()
        Payout.objects.filter(order=self.order, artist=self.ana.user).update(status=Payout.Status.PAGADA)
        with self.assertLogs("apps.shipping", "WARNING") as logs:
            self._admin("resolve", {"decision": "COMPRADOR", "note": "Rota.", "refund_method": "WOMPI",
                                    "refund_reference": "wompi-r-9"})
        self.assertIn("requiere revisión manual", logs.output[0])
        self.assertEqual(self._payout().status, Payout.Status.PAGADA)

    def test_solo_la_administracion(self):
        self._reclamar(R.CANCELAR)
        for user in (self.buyer, self.ana.user):
            self._como(user)
            self.assertEqual(self.client.get("/api/v1/admin/claims/").status_code, 403)
            r = self.client.post(f"/api/v1/admin/claims/{self._claim().id}/resolve/",
                                 {"decision": "ARTISTA", "note": "x"}, format="json")
            self.assertEqual(r.status_code, 403)

    def test_la_lista_y_el_detalle(self):
        self._enviado()
        self._reclamar(R.NO_LLEGO, "Se perdió")
        # Dos reclamos seguidos pueden quedar con la misma hora: el primero, un segundo antes, para probar el orden
        Claim.objects.filter(shipment=self.envio).update(created_at=timezone.now() - timedelta(seconds=1))
        self._reclamar(R.CANCELAR, envio=self.recoger)
        self._paso("accept-cancel", self.luis.user, claim=self._claim(self.recoger))
        self._como(self.admin)
        todos = self.client.get("/api/v1/admin/claims/").data["results"]
        self.assertEqual([c["reason"] for c in todos], ["CANCELAR", "NO_LLEGO"])
        por_reembolsar = self.client.get("/api/v1/admin/claims/?status=POR_REEMBOLSAR").data["results"]
        self.assertEqual([c["artist_name"] for c in por_reembolsar], ["Luis Botina"])
        # Un estado que no existe no filtra
        self.assertEqual(len(self.client.get("/api/v1/admin/claims/?status=OTRO").data["results"]), 2)
        detalle = self.client.get(f"/api/v1/admin/claims/{self._claim().id}/").data
        self.assertEqual(
            (detalle["order_id"], detalle["buyer_name"], detalle["artist_name"], detalle["buyer_email"],
             detalle["artist_email"], detalle["refund_days_left"], detalle["refund_account_ready"],
             detalle["refund_account"]),
            (str(self.order.id), self.order.buyer_name, "Ana Pérez", self.buyer.email, self.ana.user.email, None, False, None),
        )
        # La administración ve a dónde iba el envío
        self.assertEqual(detalle["shipment"]["recipient_name"], "Carmen Rosero")
        self.assertNotIn("claim", detalle["shipment"])

    def test_la_lista_no_hace_una_consulta_por_reclamo(self):
        self._enviado()
        self._reclamar(R.NO_LLEGO, "Se perdió", [foto()])
        self._como(self.admin)
        with CaptureQueriesContext(connection) as uno:
            self.client.get("/api/v1/admin/claims/")
        self._reclamar(R.CANCELAR, envio=self.recoger)
        self._como(self.admin)
        with CaptureQueriesContext(connection) as dos:
            self.client.get("/api/v1/admin/claims/")
        self.assertEqual(len(uno), len(dos))


class RespuestaDelArtistaTests(ReclamoBase):
    """El artista cuenta su versión mientras la administración revisa; el comprador no la ve."""

    def setUp(self):
        super().setUp()
        self._entregado()
        with el_dia(ENTREGA):
            self._reclamar(R.DANADA, "El marco llegó partido", [foto()])

    def _responder(self, datos, user=None):
        self._como(user or self.ana.user)
        return self.client.post(f"/api/v1/shipping/claims/{self._claim().id}/artist-response/", datos,
                                format="multipart")

    def test_el_artista_responde_con_texto_y_fotos(self):
        r = self._responder({"response": "  La empaqué en doble caja; la guía dice entregada sin novedad. ",
                             "photos": [foto(n) for n in range(3)]})
        self.assertEqual(r.status_code, 200, r.data)
        claim = r.data["claim"]
        self.assertEqual(claim["artist_response"], "La empaqué en doble caja; la guía dice entregada sin novedad.")
        self.assertEqual((len(claim["artist_photos"]), len(claim["photos"])), (3, 1))
        self.assertIsNotNone(claim["artist_responded_at"])
        # La administración: en la bandeja (sin correo) y en el panel, junto a lo del comprador
        aviso = self._aviso(self.admin, "RESPUESTA_DEL_ARTISTA")
        self.assertEqual((aviso.title, aviso.data["url"]), ("El artista respondió un reclamo", "/admin/claims"))
        self.assertIn("Ana Pérez respondió el reclamo «Llegó dañada»", aviso.body)
        self.assertIsNone(self._correo("RESPUESTA_DEL_ARTISTA", "ADMINISTRACION"))
        self._como(self.admin)
        detalle = self.client.get(f"/api/v1/admin/claims/{self._claim().id}/").data
        self.assertEqual((len(detalle["artist_photos"]), len(detalle["photos"])), (3, 1))
        self.assertTrue(detalle["artist_response"].startswith("La empaqué"))
        # El comprador no la ve
        del_comprador = self._del_pedido()["claim"]
        self.assertNotIn("artist_response", del_comprador)
        self.assertNotIn("artist_photos", del_comprador)
        self.assertEqual(len(del_comprador["photos"]), 1)
        self.assertFalse(Notification.objects.filter(recipient=self.buyer, notification_type="RESPUESTA_DEL_ARTISTA")
                         .exists())

    def test_responder_otra_vez_reemplaza_el_texto_y_conserva_las_fotos_si_no_hay_nuevas(self):
        self._responder({"response": "Primera", "photos": [foto(), foto(1)]})
        r = self._responder({"response": "Segunda, sin fotos"})
        self.assertEqual((r.data["claim"]["artist_response"], len(r.data["claim"]["artist_photos"])),
                         ("Segunda, sin fotos", 2))
        r = self._responder({"photos": [foto()]})
        self.assertEqual((r.data["claim"]["artist_response"], len(r.data["claim"]["artist_photos"])), ("", 1))

    def test_lo_que_no_se_puede(self):
        r = self._responder({"response": "  "})
        self.assertEqual((r.status_code, r.data["detail"]), (400, "Escribe tu versión o adjunta una foto."))
        r = self._responder({"response": "x", "photos": [foto(n) for n in range(4)]})
        self.assertEqual(r.data["photos"], ["Puedes adjuntar hasta 3 fotos."])
        r = self._responder({"response": "x" * 1501})
        self.assertEqual(r.data["response"], ["Cuéntalo en máximo 1500 caracteres."])
        with self.assertRaisesMessage(reclamo_service.ClaimStateError, "Puedes adjuntar hasta 3 fotos."):
            reclamo_service.responder(claim_id=self._claim().id, user=self.ana.user, response="x",
                                      photos=[foto(n) for n in range(4)])
        # Solo el artista del envío
        self.assertEqual(self._responder({"response": "x"}, self.luis.user).status_code, 404)
        self.assertEqual(self._responder({"response": "x"}, self.buyer).status_code, 403)
        # Resuelto, ya no
        self._admin("resolve", {"decision": "ARTISTA", "note": "Bien embalada."})
        r = self._responder({"response": "Tarde"})
        self.assertEqual(r.data["detail"], "Este reclamo ya se resolvió.")

    def test_las_fotos_que_se_reemplazan_o_se_borran_salen_del_almacenamiento(self):
        with self.captureOnCommitCallbacks(execute=True):
            self._responder({"response": "Primera", "photos": [foto()]})
        vieja = ClaimPhoto.objects.get(from_artist=True).image.name
        self.assertTrue(default_storage.exists(vieja))
        # Corregir solo el texto conserva la foto y su archivo
        with self.captureOnCommitCallbacks(execute=True):
            self._responder({"response": "Segunda"})
        self.assertEqual(ClaimPhoto.objects.get(from_artist=True).image.name, vieja)
        self.assertTrue(default_storage.exists(vieja))
        # Una foto nueva la reemplaza y borra el archivo viejo
        with self.captureOnCommitCallbacks(execute=True):
            self._responder({"photos": [foto(1)]})
        nueva = ClaimPhoto.objects.get(from_artist=True).image.name
        self.assertNotEqual(nueva, vieja)
        self.assertFalse(default_storage.exists(vieja))
        self.assertTrue(default_storage.exists(nueva))
        # Un reclamo que desaparece se lleva las fotos del comprador; un envío, también su comprobante
        del_comprador = ClaimPhoto.objects.get(from_artist=False).image.name
        self.envio.proof_image.save("guia.png", ContentFile(PNG))
        guia = self.envio.proof_image.name
        self.assertTrue(default_storage.exists(guia))
        with self.captureOnCommitCallbacks(execute=True):
            Shipment.objects.filter(id=self.envio.id).delete()
        self.assertFalse(default_storage.exists(del_comprador))
        self.assertFalse(default_storage.exists(nueva))
        self.assertFalse(default_storage.exists(guia))

    def test_en_una_cancelacion_no_aplica(self):
        self._reclamar(R.CANCELAR, envio=self.recoger)
        self._como(self.luis.user)
        r = self.client.post(f"/api/v1/shipping/claims/{self._claim(self.recoger).id}/artist-response/",
                             {"response": "No quiero"}, format="multipart")
        self.assertEqual(r.data["detail"], "En una cancelación puedes aceptarla; si no, la decide la administración.")


class ElUltimoReclamoTests(ReclamoBase):
    def test_el_pedido_y_la_venta_muestran_el_ultimo_reclamo(self):
        self._enviado()
        with el_dia(date(2026, 12, 1)):
            self._reclamar(R.NO_LLEGO, "Nada")
            self._admin("resolve", {"decision": "ARTISTA", "note": "La guía dice que va en camino."})
        with el_dia(date(2026, 12, 3)):
            r = self._reclamar(R.NO_LLEGO, "Sigue sin llegar")
        self.assertEqual(r.status_code, 200, r.data)
        self.assertEqual((r.data["claim"]["status"], r.data["claim"]["description"]), (C.ABIERTO, "Sigue sin llegar"))
        self._como(self.ana.user)
        venta = self.client.get("/api/v1/marketplace/sales/").data["results"]
        envio = next(v["shipment"] for v in venta if v["id"] == str(self.order.id))
        self.assertEqual(envio["claim"]["description"], "Sigue sin llegar")
        self.assertEqual(envio["claim"]["amount"], "115000.00")
        # Lo que el comprador puede reportar y su cuenta no son asunto del artista
        self.assertNotIn("claim_reasons", envio)
        self.assertNotIn("needs_refund_account", envio["claim"])


class SinArtistaTests(ReclamoBase):
    def test_si_el_artista_elimino_su_cuenta_el_reclamo_sigue(self):
        self._enviado()
        self._reclamar(R.NO_LLEGO, "Nada")
        Shipment.objects.filter(id=self.envio.id).update(seller=None)
        r = self._admin("resolve", {"decision": "ARTISTA", "note": "La guía dice entregado."})
        self.assertEqual((r.status_code, r.data["artist_email"]), (200, ""))
        # Sin correo para el artista; el comprador sí lo recibe
        self.assertIsNone(self._correo("RECLAMO_RESUELTO", "ARTISTA"))
        self.assertEqual(self._correo("RECLAMO_RESUELTO").to, self.buyer.email)


class TiposDeAvisoDeReclamoTests(SimpleTestCase):
    def test_cada_tipo_tiene_correo_y_bandeja(self):
        self.assertEqual(len(TIPOS), 9)
        for tipo in TIPOS:
            self.assertIn(tipo, notification_emails.BUILDERS)
            self.assertIn(tipo, notification_inbox.BUILDERS)


class AvisosSinReclamoTests(ReclamoBase):
    def test_sin_el_reclamo_no_hay_aviso(self):
        self.assertEqual(avisos("RECLAMO_ABIERTO", {"claim_id": str(uuid4())}), [])


class PendientesTests(ReclamoBase):
    def test_un_reembolso_por_hacer_frena_eliminar_la_cuenta(self):
        self._reclamar(R.CANCELAR)
        self._paso("accept-cancel", self.ana.user)
        self.assertIn("Tienes 1 reembolso en curso: espera a recibirlo antes de eliminar tu cuenta.",
                      pendientes(self.buyer))
        self._reclamar(R.CANCELAR, envio=self.recoger)
        self._paso("accept-cancel", self.luis.user, claim=self._claim(self.recoger))
        self.assertEqual(pendientes(self.buyer),
                         ["Tienes 2 reembolsos en curso: espera a recibirlos antes de eliminar tu cuenta."])
        self._admin("refund", {"refund_method": "WOMPI", "refund_reference": "r-1"})
        self._admin("refund", {"refund_method": "WOMPI", "refund_reference": "r-2"}, claim=self._claim(self.recoger))
        self.assertEqual(pendientes(self.buyer), [])


class DireccionDeDevolucionEnEnviosTests(ReclamoBase):
    def test_el_artista_la_escribe_en_envios(self):
        self._como(self.ana.user)
        actuales = self.client.get("/api/v1/artists/me/shipping/").data
        self.assertEqual(actuales["return_address"], "")
        r = self.client.put("/api/v1/artists/me/shipping/", {**actuales, "return_address": "Calle 20 # 30-10, Pasto"},
                            format="json")
        self.assertEqual((r.status_code, r.data["return_address"]), (200, "Calle 20 # 30-10, Pasto"))


class LoQueNuncaSeFrenaTests(ReclamoBase):
    """Con los Términos nuevos por aceptar (G), reclamar y responder un reclamo siguen abiertos: son derechos sobre lo
    que ya se compró o se vendió."""

    def setUp(self):
        super().setUp()
        sin_aceptar(self.buyer)
        sin_aceptar(self.ana.user)

    def test_cancelar_y_aceptar(self):
        self.assertEqual(self._reclamar(R.CANCELAR).status_code, 200)
        self.assertEqual(self._paso("accept-cancel", self.ana.user).status_code, 200)
        self._admin("request-account")
        self.assertEqual(self._paso("refund-account", self.buyer, CUENTA).status_code, 200)

    def test_devolver(self):
        ShippingSettings.objects.filter(artist=self.ana).update(pickup_address="")
        self._entregado()
        with el_dia(ENTREGA):
            self.assertEqual(self._reclamar(R.RETRACTO).status_code, 200)
        self.assertEqual(self._paso("return-address", self.ana.user, {"address": "Calle 1"}).status_code, 200)
        self.assertEqual(self._paso("return-received", self.ana.user).status_code, 200)

    def test_responder(self):
        self._enviado()
        self._reclamar(R.NO_LLEGO, "Nada")
        self._como(self.ana.user)
        r = self.client.post(f"/api/v1/shipping/claims/{self._claim().id}/artist-response/",
                             {"response": "Va en camino"}, format="multipart")
        self.assertEqual(r.status_code, 200)
