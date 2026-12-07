"""Liquidaciones a los artistas (#480): se crean al aprobarse el pago, una por artista y orden; el administrador las
marca pagadas y el artista lo ve en «Mis pagos»."""
from datetime import timedelta
from decimal import Decimal

from django.core import mail
from django.test import TestCase, override_settings
from django.utils import timezone
from rest_framework.test import APIClient

from apps.administration.models import AuditLog
from apps.artists.models import PayoutAccount
from apps.marketplace.models import Order, OrderItem
from apps.notifications.models import Notification, NotificationLog
from apps.payments.checks import commission_in_range
from apps.payments.models import Payout, Transaction
from services.notification_emails import build_notification_email
from services.payout_service import PayoutService
from tests.factories import AdminUserFactory, ArtistProfileFactory, ArtworkFactory, UserFactory
from tests.wompi import signed_wompi_event

WEBHOOK = "/api/v1/payments/wompi-webhook/"
MIS_PAGOS = "/api/v1/payouts/me/"
ADMIN = "/api/v1/admin/payouts/"


def cuenta_bancaria(perfil, numero="0012345678"):
    return PayoutAccount.objects.create(
        artist=perfil,
        holder_name="Ana Pérez",
        document_type=PayoutAccount.DocumentType.CC,
        document_number="1085123456",
        method=PayoutAccount.Method.BANCO,
        bank_name="Banco de Bogotá",
        account_type=PayoutAccount.AccountType.AHORROS,
        account_number=numero,
    )


class LiquidacionBase(TestCase):
    def setUp(self):
        self.client = APIClient()
        self.buyer = UserFactory()
        self.ana = ArtistProfileFactory(artistic_name="Ana Pérez")
        self.luis = ArtistProfileFactory(artistic_name="Luis Botina")
        self.cuadro = ArtworkFactory(artist=self.ana, title="Volcán Galeras", price=Decimal("100000.00"))
        self.mascara = ArtworkFactory(artist=self.ana, title="Máscara de carnaval", price=Decimal("50000.00"))
        self.vasija = ArtworkFactory(artist=self.luis, title="Vasija", price=Decimal("80000.00"))

    def _orden(self, *obras, order_type=Order.Type.COMPRA_DIRECTA):
        total = sum((a.price for a in obras), Decimal("0.00"))
        order = Order.objects.create(buyer=self.buyer, total_amount=total, order_type=order_type)
        for artwork in obras:
            OrderItem.objects.create(order=order, artwork=artwork, price=artwork.price)
        Transaction.objects.create(order=order, amount=total, currency="COP", status=Transaction.Status.PENDIENTE)
        return order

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

    def _pagada(self, *obras, **kwargs):
        order = self._orden(*obras, **kwargs)
        self._webhook(order)
        return order

    def _liberar(self, order):
        """Como si la obra se hubiera entregado y pasado el plazo del retracto (V-0037): queda por pagar."""
        Payout.objects.filter(order=order).update(status=Payout.Status.PENDIENTE)


class CrearLiquidacionTests(LiquidacionBase):
    def test_al_aprobarse_el_pago_queda_una_retenida_por_artista(self):
        order = self._pagada(self.cuadro, self.mascara, self.vasija)
        liquidaciones = {
            p.artist_name: (p.gross_amount, p.commission_percent, p.commission_amount, p.net_amount, p.status)
            for p in Payout.objects.filter(order=order)
        }
        cero = Decimal("0.00")
        self.assertEqual(
            liquidaciones,
            {
                "Ana Pérez": (Decimal("150000.00"), cero, cero, Decimal("150000.00"), Payout.Status.RETENIDA),
                "Luis Botina": (Decimal("80000.00"), cero, cero, Decimal("80000.00"), Payout.Status.RETENIDA),
            },
        )

    @override_settings(PLATFORM_COMMISSION_PERCENT=Decimal("12.5"))
    def test_con_comision_guarda_el_bruto_la_comision_y_el_neto(self):
        order = self._pagada(self.vasija)
        payout = Payout.objects.get(order=order)
        self.assertEqual(
            (payout.gross_amount, payout.commission_percent, payout.commission_amount, payout.net_amount),
            (Decimal("80000.00"), Decimal("12.50"), Decimal("10000.00"), Decimal("70000.00")),
        )
        # El correo de la venta dice lo que le corresponde al artista: el neto
        venta = NotificationLog.objects.get(notification_type="ARTWORK_SOLD")
        self.assertEqual(venta.payload["seller_amount"], "70000.00")

    @override_settings(PLATFORM_COMMISSION_PERCENT=Decimal("3.333"))
    def test_la_comision_se_redondea_al_centavo(self):
        order = self._pagada(self.mascara)
        payout = Payout.objects.get(order=order)
        self.assertEqual((payout.commission_amount, payout.net_amount), (Decimal("1666.50"), Decimal("48333.50")))

    def test_un_webhook_repetido_no_la_duplica(self):
        order = self._pagada(self.vasija)
        self._webhook(order)
        self.assertEqual(Payout.objects.filter(order=order).count(), 1)

    def test_tambien_la_orden_de_una_subasta(self):
        order = self._pagada(self.cuadro, order_type=Order.Type.SUBASTA)
        self.assertEqual(Payout.objects.get(order=order).net_amount, Decimal("100000.00"))

    def test_un_renglon_sin_vendedor_no_se_liquida(self):
        # Por el flujo normal no pasa (borrar la cuenta del artista con una orden por pagar se bloquea o la cancela):
        # se arma la orden con el renglón ya sin vendedor y se liquida directo
        order = self._orden(self.cuadro, self.vasija)
        OrderItem.objects.filter(order=order, artwork=self.vasija).update(seller=None)
        payouts = PayoutService.create_for_paid_order(order)
        self.assertEqual([p.artist_name for p in payouts], ["Ana Pérez"])

    def test_un_pago_rechazado_no_crea_ninguna(self):
        order = self._orden(self.vasija)
        self._webhook(order, "DECLINED")
        self.assertFalse(Payout.objects.exists())

    def test_si_el_pago_se_reembolsa_la_pendiente_queda_anulada_y_la_pagada_no_se_toca(self):
        order = self._pagada(self.cuadro, self.vasija)
        Payout.objects.filter(order=order, artist=self.ana.user).update(status=Payout.Status.PAGADA)
        with self.assertLogs("apps.payments", level="WARNING") as logs:
            self._webhook(order, "REFUNDED")
        estados = dict(Payout.objects.filter(order=order).values_list("artist_name", "status"))
        self.assertEqual(estados, {"Ana Pérez": Payout.Status.PAGADA, "Luis Botina": Payout.Status.ANULADA})
        self.assertIn("revisión manual", logs.output[0])

    def test_un_reembolso_sin_liquidaciones_pagadas_no_avisa_nada(self):
        order = self._pagada(self.vasija)
        with self.assertNoLogs("apps.payments", level="WARNING"):
            self._webhook(order, "REFUNDED")
        self.assertEqual(Payout.objects.get(order=order).status, Payout.Status.ANULADA)

    def test_su_texto_resume_artista_orden_y_estado(self):
        order = self._pagada(self.vasija)
        self.assertEqual(str(Payout.objects.get(order=order)), f"Luis Botina · {order.id} · RETENIDA")


class MisPagosTests(LiquidacionBase):
    def test_el_artista_ve_las_suyas_con_totales_y_su_cuenta_enmascarada(self):
        order = self._pagada(self.cuadro, self.mascara, self.vasija)
        pagada = self._pagada(self.cuadro.__class__.objects.create(
            artist=self.ana, title="Ruana", price=Decimal("30000.00"), status="DISPONIBLE"
        ))
        Payout.objects.filter(order=pagada).update(status=Payout.Status.PAGADA)
        cuenta_bancaria(self.ana)
        self.client.force_authenticate(user=self.ana.user)
        r = self.client.get(MIS_PAGOS)
        self.assertEqual(r.status_code, 200)
        # La venta sin entregar está retenida; la otra ya se pagó
        self.assertEqual(
            (r.data["held_total"], r.data["pending_total"], r.data["paid_total"]), ("150000.00", "0.00", "30000.00")
        )
        self.assertEqual(
            r.data["payout_account"],
            {"holder_name": "Ana Pérez", "method": "BANCO", "bank_name": "Banco de Bogotá", "account": "•••• 5678"},
        )
        pendiente = next(p for p in r.data["results"] if p["order_id"] == order.id)
        self.assertEqual(pendiente["artworks"], ["Máscara de carnaval", "Volcán Galeras"])
        # Retenida hasta la entrega: «Mis pagos» dice por qué y, entregada la obra, cuándo se libera (V-0037)
        self.assertEqual((pendiente["status"], pendiente["status_display"]), ("RETENIDA", "Retenida"))
        self.assertIsNone(pendiente["release_at"])
        self.assertEqual(
            pendiente["hold_reason"], "Se libera 5 días hábiles después de que el comprador reciba la obra."
        )
        self.assertEqual(pendiente["shipping_amount"], "0.00")
        Payout.objects.filter(order=order).update(release_at=timezone.datetime(2026, 12, 14).date())
        pendiente = next(p for p in self.client.get(MIS_PAGOS).data["results"] if p["order_id"] == order.id)
        self.assertEqual((pendiente["release_at"], pendiente["hold_reason"]),
                         ("2026-12-14", "Se libera el 14 de diciembre, si no hay reclamos."))
        pagada_ = next(p for p in r.data["results"] if p["order_id"] == pagada.id)
        self.assertEqual((pagada_["status_display"], pagada_["hold_reason"]), ("Pagada", ""))
        self.assertEqual(pendiente["order_reference"], str(order.id)[:8].upper())
        self.assertEqual(pendiente["order_type"], Order.Type.COMPRA_DIRECTA)
        self.assertEqual(len(r.data["results"]), 2)

    def test_sin_datos_de_pago_ni_ventas_todo_en_cero(self):
        self.client.force_authenticate(user=self.luis.user)
        r = self.client.get(MIS_PAGOS)
        self.assertEqual(
            r.data,
            {"held_total": "0.00", "pending_total": "0.00", "paid_total": "0.00", "payout_account": None, "results": []},
        )

    def test_con_nequi_se_ven_los_ultimos_cuatro_del_celular(self):
        PayoutAccount.objects.create(
            artist=self.luis, holder_name="Luis", document_type="CC", document_number="98765",
            method=PayoutAccount.Method.NEQUI, nequi_phone="3001234567",
        )
        self.client.force_authenticate(user=self.luis.user)
        self.assertEqual(self.client.get(MIS_PAGOS).data["payout_account"]["account"], "•••• 4567")

    def test_sin_sesion_401(self):
        self.assertEqual(self.client.get(MIS_PAGOS).status_code, 401)

    def test_quien_no_vende_no_tiene_mis_pagos(self):
        # V-0035: el comprador y el administrador no venden: 403
        for quien in (UserFactory(), AdminUserFactory()):
            with self.subTest(rol=quien.role):
                self.client.force_authenticate(user=quien)
                self.assertEqual(self.client.get(MIS_PAGOS).status_code, 403)


class PagosAArtistasTests(LiquidacionBase):
    def setUp(self):
        super().setUp()
        self.admin = AdminUserFactory()
        self.order = self._pagada(self.cuadro, self.vasija)
        self._liberar(self.order)
        self.payout_ana = Payout.objects.get(order=self.order, artist=self.ana.user)
        self.client.force_authenticate(user=self.admin)

    def _marcar(self, payout=None, **datos):
        datos = {"paid_at": timezone.localdate().isoformat(), "transfer_reference": "TRF-0001", **datos}
        return self.client.post(f"{ADMIN}{(payout or self.payout_ana).id}/mark-paid/", datos, format="json")

    def test_lista_con_los_datos_de_pago_completos(self):
        cuenta_bancaria(self.ana)
        r = self.client.get(ADMIN)
        self.assertEqual(r.status_code, 200)
        self.assertEqual((r.data["pending_total"], r.data["paid_total"]), ("180000.00", "0.00"))
        ana = next(p for p in r.data["results"] if p["id"] == str(self.payout_ana.id))
        self.assertEqual(ana["artist"], {"id": str(self.ana.user.id), "name": "Ana Pérez", "email": self.ana.user.email})
        self.assertEqual(ana["payout_account"]["account_number"], "0012345678")
        luis = next(p for p in r.data["results"] if p["id"] != str(self.payout_ana.id))
        self.assertIsNone(luis["payout_account"])

    def test_filtra_por_estado_y_por_artista(self):
        self._marcar()
        self.assertEqual(len(self.client.get(ADMIN, {"status": "PAGADA"}).data["results"]), 1)
        por_artista = self.client.get(ADMIN, {"artist": str(self.luis.user.id)}).data["results"]
        self.assertEqual([p["artist"]["name"] for p in por_artista], ["Luis Botina"])

    def test_los_totales_no_dependen_de_la_pestana_de_estado_pero_si_del_artista(self):
        self._marcar()
        payout_luis = Payout.objects.get(order=self.order, artist=self.luis.user)
        global_ = (str(payout_luis.net_amount), str(self.payout_ana.net_amount))
        for estado in ("PENDIENTE", "PAGADA", "ANULADA", ""):
            r = self.client.get(ADMIN, {"status": estado} if estado else {})
            self.assertEqual((r.data["pending_total"], r.data["paid_total"]), global_, estado)
        self.assertEqual([p["id"] for p in self.client.get(ADMIN, {"status": "PENDIENTE"}).data["results"]], [str(payout_luis.id)])
        de_luis = self.client.get(ADMIN, {"artist": str(self.luis.user.id), "status": "PAGADA"}).data
        self.assertEqual((de_luis["pending_total"], de_luis["paid_total"], de_luis["results"]), (str(payout_luis.net_amount), "0.00", []))

    def test_filtros_invalidos_400(self):
        self.assertEqual(self.client.get(ADMIN, {"status": "OTRO"}).data["status"], "Usa RETENIDA, PENDIENTE, PAGADA o ANULADA.")
        self.assertEqual(self.client.get(ADMIN, {"artist": "no-es-id"}).status_code, 400)

    def test_solo_un_administrador(self):
        self.client.force_authenticate(user=self.ana.user)
        self.assertEqual(self.client.get(ADMIN).status_code, 403)
        self.assertEqual(self._marcar().status_code, 403)

    def test_marcar_pagada_registra_fecha_referencia_y_quien_y_avisa_al_artista(self):
        ayer = timezone.localdate() - timedelta(days=1)
        r = self._marcar(paid_at=ayer.isoformat(), transfer_reference="  TRF-778  ")
        self.assertEqual(r.status_code, 200)
        self.assertEqual((r.data["status"], r.data["transfer_reference"]), ("PAGADA", "TRF-778"))
        self.payout_ana.refresh_from_db()
        self.assertEqual((self.payout_ana.paid_at, self.payout_ana.registered_by), (ayer, self.admin))
        self.assertIsNotNone(self.payout_ana.registered_at)
        registro = AuditLog.objects.get(action=AuditLog.Action.PAGO_A_ARTISTA)
        self.assertEqual((registro.actor_email, registro.target_id, registro.detail),
                         (self.admin.email, str(self.payout_ana.id), "TRF-778"))
        aviso = Notification.objects.get(recipient=self.ana.user, notification_type="PAYOUT_PAID")
        referencia = str(self.order.id)[:8].upper()
        self.assertEqual(
            (aviso.title, aviso.body, aviso.data),
            (
                "Te pagamos una venta",
                f"Te transferimos $100.000 por tu venta de la orden {referencia}. Referencia de la transferencia: TRF-778.",
                {"url": "/dashboard/payouts"},
            ),
        )

    def test_el_correo_del_pago(self):
        self._marcar(paid_at="2026-11-30")
        email = build_notification_email(NotificationLog.objects.get(notification_type="PAYOUT_PAID"))
        self.assertEqual((email.to, email.subject), (self.ana.user.email, "Te pagamos una venta — Nariño Cultura"))
        self.assertEqual(email.template, "emails/notifications/payout_paid.html")
        self.assertIn(("Fecha", "30 de noviembre de 2026"), email.context["details"])
        self.assertIn(("Referencia de la transferencia", "TRF-0001"), email.context["details"])
        self.assertTrue(email.context["payouts_url"].endswith("/dashboard/payouts"))

    @override_settings(CELERY_TASK_ALWAYS_EAGER=True)
    def test_el_correo_se_envia(self):
        with self.captureOnCommitCallbacks(execute=True):
            self._marcar()
        self.assertTrue(any("Te pagamos una venta" in m.subject for m in mail.outbox))

    def test_una_retenida_no_se_paga_hasta_liberarse(self):
        Payout.objects.filter(pk=self.payout_ana.pk).update(status=Payout.Status.RETENIDA)
        r = self._marcar()
        self.assertEqual(
            (r.status_code, r.data["detail"]),
            (409, "Esta liquidación está retenida: se paga cuando la obra se entregó y pasaron 5 días hábiles sin reclamo."),
        )
        self.payout_ana.refresh_from_db()
        self.assertEqual(self.payout_ana.status, Payout.Status.RETENIDA)

    def test_no_se_marca_dos_veces_ni_una_anulada(self):
        self._marcar()
        r = self._marcar()
        self.assertEqual((r.status_code, r.data["detail"]), (409, "Esta liquidación ya está marcada como pagada."))
        Payout.objects.filter(pk=self.payout_ana.pk).update(status=Payout.Status.ANULADA)
        r = self._marcar()
        self.assertEqual(r.status_code, 409)
        self.assertIn("anulada", r.data["detail"])

    def test_fecha_futura_o_sin_referencia_400(self):
        manana = timezone.localdate() + timedelta(days=1)
        self.assertEqual(self._marcar(paid_at=manana.isoformat()).data["paid_at"], ["La fecha de pago no puede ser posterior a hoy."])
        self.assertIn("transfer_reference", self._marcar(transfer_reference="").data)
        self.payout_ana.refresh_from_db()
        self.assertEqual(self.payout_ana.status, Payout.Status.PENDIENTE)

    def test_una_que_no_existe_404(self):
        r = self.client.post(f"{ADMIN}00000000-0000-0000-0000-000000000000/mark-paid/",
                             {"paid_at": "2026-11-30", "transfer_reference": "x"}, format="json")
        self.assertEqual(r.status_code, 404)

    def test_si_el_artista_elimino_su_cuenta_se_marca_igual_sin_aviso(self):
        self.ana.user.delete()
        r = self._marcar()
        self.assertEqual((r.data["status"], r.data["artist"]), ("PAGADA", {"id": None, "name": "Ana Pérez", "email": ""}))
        self.assertFalse(Notification.objects.filter(notification_type="PAYOUT_PAID").exists())
        self.assertIsNone(build_notification_email(NotificationLog.objects.get(notification_type="PAYOUT_PAID")))


class AvisoSinLiquidacionTests(TestCase):
    def test_un_aviso_de_una_liquidacion_que_ya_no_existe_no_llega_a_nadie(self):
        from services.notification_inbox import build_inbox_items

        self.assertEqual(build_inbox_items("PAYOUT_PAID", {"payout_id": "00000000-0000-0000-0000-000000000000"}), [])


class ComisionTests(TestCase):
    def test_entre_0_y_100_esta_bien(self):
        for valor in ("0", "12.5", "100"):
            with self.subTest(valor), override_settings(PLATFORM_COMMISSION_PERCENT=Decimal(valor)):
                self.assertEqual(commission_in_range(None), [])

    def test_fuera_de_rango_django_no_arranca(self):
        for valor in ("-1", "100.01"):
            with self.subTest(valor), override_settings(PLATFORM_COMMISSION_PERCENT=Decimal(valor)):
                (error,) = commission_in_range(None)
                self.assertEqual(error.id, "payments.E001")
                self.assertIn(valor, error.msg)
