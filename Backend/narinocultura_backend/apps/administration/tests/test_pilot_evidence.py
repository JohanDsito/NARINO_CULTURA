"""Evidencia de la prueba piloto: el criterio de éxito de cada tarea T1 a T7 (Tabla 38) y de T8 y T9 (#515), visto desde
la base."""
from datetime import timedelta
from decimal import Decimal

from django.core.files.uploadedfile import SimpleUploadedFile
from django.utils import timezone
from rest_framework.test import APITestCase

from apps.artists.models import Follow, PayoutAccount
from apps.artworks.models import Artwork
from apps.auctions.models import Auction, Bid
from apps.events.models import Event
from apps.marketplace.models import Order, OrderItem
from apps.payments.models import Transaction
from apps.users.models import EmailVerification
from tests.factories import AdminUserFactory, ArtistProfileFactory, ArtworkFactory, UserFactory

URL = "/api/v1/admin/pilot/evidence/"
PNG = b"\x89PNG\r\n\x1a\n" + b"\x00" * 16


class PilotEvidenceTests(APITestCase):
    def setUp(self):
        self.client.force_authenticate(user=AdminUserFactory())
        self.perfil = ArtistProfileFactory(artistic_name="Ana Barniz", bio="Talla en madera", discipline="")
        self.usuario = self.perfil.user
        self.inicio = timezone.now() - timedelta(minutes=1)

    def _evidencia(self, **params):
        r = self.client.get(URL, {"email": self.usuario.email, **params})
        self.assertEqual(r.status_code, 200, r.data)
        return r.data["tasks"]

    def _todo_completo(self):
        EmailVerification.objects.create(user=self.usuario, token="tok", expires_at=timezone.now(), used=True)
        type(self.usuario).objects.filter(pk=self.usuario.pk).update(is_verified=True, last_login=timezone.now())
        ArtworkFactory(artist=self.perfil, title="Volcán", status=Artwork.Status.INACTIVA, ai_description="Texto IA",
                       main_image=SimpleUploadedFile("o.png", PNG))
        Follow.objects.create(follower=self.usuario, artist=ArtistProfileFactory(artistic_name="Luis"))
        orden = Order.objects.create(buyer=self.usuario, total_amount=Decimal("1000"), status=Order.Status.PAGADO)
        OrderItem.objects.create(order=orden, artwork=ArtworkFactory(), price=Decimal("1000"))
        Transaction.objects.create(order=orden, amount=Decimal("1000"), status=Transaction.Status.APROBADO,
                                   payment_method="CARD")
        subasta = Auction.objects.create(
            artwork=ArtworkFactory(), seller=UserFactory(), base_price=Decimal("1000"),
            current_price=Decimal("2000"), highest_bidder=self.usuario, status=Auction.Status.ACTIVA,
            starts_at=timezone.now(), ends_at=timezone.now() + timedelta(hours=2),
        )
        Bid.objects.create(auction=subasta, bidder=self.usuario, amount=Decimal("2000"))
        Event.objects.create(
            organizer=self.usuario, title="Noche andina", event_type=Event.Type.CONCIERTO,
            start_date=timezone.now(), end_date=timezone.now() + timedelta(hours=2),
            flyer=SimpleUploadedFile("afiche.png", PNG),
        )
        self.usuario.refresh_from_db()
        self.usuario.instagram_url = "https://www.instagram.com/ana.barniz"
        self.usuario.show_public_contact = True
        self.usuario.save()
        PayoutAccount.objects.create(
            artist=self.perfil, holder_name="Participante de prueba", document_type="CC", document_number="1000000001",
            method="BANCO", bank_name="Banco de prueba", account_type="AHORROS", account_number="000111222333",
        )

    def test_con_todo_hecho_cada_tarea_cumple_su_criterio(self):
        self._todo_completo()
        tareas = self._evidencia(since=self.inicio.isoformat())
        self.assertEqual({t: v["ok"] for t, v in tareas.items()}, {f"T{i}": True for i in range(1, 10)})
        self.assertEqual(tareas["T1"]["detail"], "Cuenta verificada y sesión iniciada.")
        self.assertEqual(tareas["T2"]["detail"], "Perfil «Ana Barniz» guardado.")
        self.assertEqual(tareas["T3"]["detail"], "«Volcán» enviada a moderación (Inactiva); usó la mejora con IA.")
        self.assertIn("Sigue a «Luis»", tareas["T4"]["detail"])
        self.assertRegex(tareas["T5"]["detail"], r"^Orden [0-9A-F]{8} pagada con CARD\.$")
        self.assertEqual(tareas["T6"]["detail"], "Su puja de $2.000 es la oferta más alta.")
        self.assertEqual(tareas["T7"]["detail"], "«Noche andina» enviado a revisión, con su afiche.")
        self.assertEqual(tareas["T8"]["detail"], "1 enlace(s) visibles para el público.")
        self.assertEqual(tareas["T9"]["detail"], "Datos de pago guardados (Cuenta bancaria).")
        self.assertTrue(all(v["at"] for v in tareas.values()))

    def test_lo_anterior_al_inicio_de_la_sesion_no_cuenta(self):
        self._todo_completo()
        tareas = self._evidencia(since=(timezone.now() + timedelta(minutes=5)).isoformat())
        # T1 es la cuenta: no depende de la sesión. Lo demás se hizo antes y no cuenta.
        self.assertEqual({t: v["ok"] for t, v in tareas.items()}, {"T1": True, **{f"T{i}": False for i in range(2, 10)}})
        self.assertEqual(tareas["T8"]["detail"], "La cuenta no cambió desde el inicio de la tarea.")

    def test_cada_tarea_incompleta_dice_que_falta(self):
        type(self.usuario).objects.filter(pk=self.usuario.pk).update(is_verified=False)
        tareas = self._evidencia()
        self.assertEqual(tareas["T1"]["detail"], "La cuenta todavía no está verificada.")
        self.assertEqual(tareas["T3"]["detail"], "No publicó ninguna obra en la sesión.")
        self.assertIn("No siguió a ningún artista", tareas["T4"]["detail"])
        self.assertEqual(tareas["T5"]["detail"], "No creó ninguna orden en la sesión.")
        self.assertEqual(tareas["T6"]["detail"], "No pujó en la sesión.")
        self.assertEqual(tareas["T7"]["detail"], "No creó ningún evento en la sesión.")
        self.assertEqual(tareas["T8"]["detail"], "La cuenta no tiene redes ni página web.")
        self.assertEqual(tareas["T9"]["detail"], "No registró datos de pago en la sesión.")
        # El perfil de la fábrica tiene nombre y descripción: T2 sí se cumple
        self.assertTrue(tareas["T2"]["ok"])

    def test_casos_a_medias(self):
        type(self.usuario).objects.filter(pk=self.usuario.pk).update(is_verified=True)
        self.perfil.bio = ""
        self.perfil.save()
        ArtworkFactory(artist=self.perfil, title="Sin foto", main_image=None)
        Order.objects.create(buyer=self.usuario, total_amount=Decimal("1000"))
        subasta = Auction.objects.create(
            artwork=ArtworkFactory(), seller=UserFactory(), base_price=Decimal("1000"),
            current_price=Decimal("3000"), highest_bidder=UserFactory(), status=Auction.Status.ACTIVA,
            starts_at=timezone.now(), ends_at=timezone.now() + timedelta(hours=2),
        )
        Bid.objects.create(auction=subasta, bidder=self.usuario, amount=Decimal("2000"))
        Event.objects.create(
            organizer=self.usuario, title="Sin afiche", event_type=Event.Type.CONCIERTO, is_published=True,
            start_date=timezone.now(), end_date=timezone.now() + timedelta(hours=2),
        )
        self.usuario.refresh_from_db()
        self.usuario.website_url = "https://ana.example.com"
        self.usuario.save()
        tareas = self._evidencia()
        self.assertEqual(tareas["T1"]["detail"], "Verificada, pero todavía no inicia sesión.")
        self.assertEqual(tareas["T2"]["detail"], "El perfil existe, pero falta la descripción o la disciplina.")
        self.assertEqual(tareas["T3"]["detail"], "«Sin foto» se publicó sin imagen; sin la mejora con IA.")
        self.assertRegex(tareas["T5"]["detail"], r"^Orden [0-9A-F]{8} creada, en estado Pendiente\.$")
        self.assertEqual(tareas["T6"]["detail"], "Pujó $2.000, pero ya no es la oferta más alta.")
        self.assertEqual(tareas["T7"]["detail"], "«Sin afiche» publicado, sin afiche.")
        self.assertEqual(tareas["T8"]["detail"], "Agregó 1 enlace(s), pero no los dejó visibles.")
        self.assertFalse(any(v["ok"] for t, v in tareas.items()))

    def test_pagada_sin_transaccion_aprobada_usa_la_hora_de_la_orden(self):
        Order.objects.create(buyer=self.usuario, total_amount=Decimal("1000"), status=Order.Status.PAGADO)
        tarea = self._evidencia()["T5"]
        self.assertTrue(tarea["ok"])
        self.assertRegex(tarea["detail"], r"^Orden [0-9A-F]{8} pagada\.$")

    def test_sin_perfil_artistico(self):
        comprador = UserFactory()
        r = self.client.get(URL, {"email": comprador.email.upper()})
        self.assertEqual(r.data["tasks"]["T2"]["detail"], "No hay perfil artístico guardado en la sesión.")
        self.assertTrue(r.data["found"])

    def test_cuenta_que_no_existe(self):
        r = self.client.get(URL, {"email": "nadie@test.com"})
        self.assertEqual(r.data["found"], False)
        self.assertEqual(r.data["tasks"]["T1"]["detail"], "No hay una cuenta con ese correo.")

    def test_parametros_invalidos_400(self):
        self.assertEqual(self.client.get(URL).data["email"], "Escribe el correo de la cuenta del participante.")
        self.assertIn("ISO 8601", self.client.get(URL, {"email": "a@b.co", "since": "ayer"}).data["since"])

    def test_solo_un_administrador(self):
        self.client.force_authenticate(user=UserFactory())
        self.assertEqual(self.client.get(URL, {"email": "a@b.co"}).status_code, 403)


class PilotEvidenceLoginRealTests(APITestCase):
    """T1 con un inicio de sesión de verdad, por la API, como lo hace el participante (no con `last_login` a mano)."""

    def test_entrar_por_la_api_cumple_t1(self):
        usuario = UserFactory(email="p01@piloto.test", is_verified=True)
        usuario.set_password("Piloto12345!")
        usuario.save()
        r = self.client.post("/api/v1/auth/login/", {"email": usuario.email, "password": "Piloto12345!"}, format="json")
        self.assertEqual(r.status_code, 200)

        self.client.force_authenticate(user=AdminUserFactory())
        t1 = self.client.get(URL, {"email": usuario.email}).data["tasks"]["T1"]
        self.assertEqual((t1["ok"], t1["detail"]), (True, "Cuenta verificada y sesión iniciada."))
