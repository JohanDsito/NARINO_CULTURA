"""HU-24: «Mis pedidos» se filtra por estado y por fechas (días en la hora de Colombia, los dos extremos incluidos)."""
from datetime import datetime
from decimal import Decimal
from zoneinfo import ZoneInfo

from rest_framework.test import APITestCase

from apps.marketplace.models import Order
from tests.factories import UserFactory

URL = "/api/v1/marketplace/orders/"
BOGOTA = ZoneInfo("America/Bogota")


class FiltrosDeMisPedidosTests(APITestCase):
    def setUp(self):
        self.ana = UserFactory()
        self.client.force_authenticate(user=self.ana)

        def orden(estado, dia, hora=12):
            o = Order.objects.create(buyer=self.ana, total_amount=Decimal("1000.00"), status=estado)
            Order.objects.filter(id=o.id).update(created_at=datetime(2026, 11, dia, hora, tzinfo=BOGOTA))
            return str(o.id)

        self.pagada_1 = orden(Order.Status.PAGADO, 1)
        self.pendiente_10 = orden(Order.Status.PENDIENTE, 10)
        # 30 de noviembre a las 11 p. m. en Colombia ya es 1 de diciembre en UTC: cuenta como 30 de noviembre
        self.cancelada_30 = orden(Order.Status.CANCELADO, 30, hora=23)
        Order.objects.create(buyer=UserFactory(), total_amount=Decimal("1.00"))  # de otra persona: nunca aparece

    def ids(self, **filtros):
        r = self.client.get(URL, filtros)
        self.assertEqual(r.status_code, 200, r.data)
        return [o["id"] for o in r.data["results"]]

    def test_sin_filtros_todos_los_suyos_lo_mas_reciente_primero(self):
        self.assertEqual(self.ids(), [self.cancelada_30, self.pendiente_10, self.pagada_1])

    def test_por_estado(self):
        self.assertEqual(self.ids(status="PAGADO"), [self.pagada_1])
        self.assertEqual(self.ids(status="REEMBOLSADO"), [])

    def test_por_fechas_con_los_dos_extremos_incluidos(self):
        self.assertEqual(self.ids(date_from="2026-11-10"), [self.cancelada_30, self.pendiente_10])
        self.assertEqual(self.ids(date_to="2026-11-10"), [self.pendiente_10, self.pagada_1])
        self.assertEqual(self.ids(date_from="2026-11-10", date_to="2026-11-10"), [self.pendiente_10])
        self.assertEqual(self.ids(date_from="2026-11-30", date_to="2026-11-30"), [self.cancelada_30])
        self.assertEqual(self.ids(date_from="2026-12-01"), [])

    def test_estado_y_fechas_juntos(self):
        self.assertEqual(self.ids(status="PENDIENTE", date_from="2026-11-02", date_to="2026-11-29"), [self.pendiente_10])

    def test_un_filtro_mal_escrito_responde_400_y_dice_cual(self):
        casos = [
            ({"status": "PERDIDO"}, "status", "Ese estado no existe."),
            ({"date_from": "10/11/2026"}, "date_from", "Escribe la fecha como AAAA-MM-DD."),
            ({"date_from": "2026-11-20", "date_to": "2026-11-10"}, "date_to",
             "La fecha final no puede ser anterior a la inicial."),
        ]
        for filtros, campo, mensaje in casos:
            with self.subTest(filtros=filtros):
                r = self.client.get(URL, filtros)
                self.assertEqual(r.status_code, 400)
                self.assertEqual(str(r.data[campo][0]), mensaje)
