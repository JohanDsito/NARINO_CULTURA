"""HU-26: una subasta dura entre 1 y 30 días, al crearla y al editarla, por la API y por el servicio."""
from datetime import timedelta
from decimal import Decimal

from django.utils import timezone
from rest_framework.test import APITestCase

from apps.auctions.models import Auction
from services.auction_service import DURACION_FUERA_DE_RANGO, AuctionService
from tests.envios import listo_para_vender
from tests.factories import ArtistProfileFactory, ArtistUserFactory, ArtworkFactory

URL = "/api/v1/auctions/"


class DuracionDeLaSubastaTests(APITestCase):
    def setUp(self):
        self.artista = ArtistUserFactory(is_verified=True)
        self.perfil = listo_para_vender(ArtistProfileFactory(user=self.artista))
        self.client.force_authenticate(user=self.artista)
        self.inicio = timezone.now() + timedelta(hours=1)

    def crear(self, duracion):
        obra = ArtworkFactory(artist=self.perfil, status="DISPONIBLE")
        return self.client.post(URL, {
            "artwork": str(obra.id), "base_price": "100000.00",
            "starts_at": self.inicio.isoformat(), "ends_at": (self.inicio + duracion).isoformat(),
        }, format="json")

    def test_un_dia_y_treinta_dias_son_validos(self):
        self.assertEqual(self.crear(timedelta(days=1)).status_code, 201)
        self.assertEqual(self.crear(timedelta(days=30)).status_code, 201)

    def test_menos_de_un_dia_o_mas_de_treinta_no(self):
        for duracion in (timedelta(minutes=10), timedelta(days=1) - timedelta(seconds=1),
                         timedelta(days=30, seconds=1), timedelta(days=365)):
            with self.subTest(duracion=duracion):
                r = self.crear(duracion)
                self.assertEqual(r.status_code, 400)
                self.assertIn(DURACION_FUERA_DE_RANGO, str(r.data))
        self.assertFalse(Auction.objects.exists())

    def test_el_fin_antes_del_inicio_sigue_con_su_mensaje(self):
        r = self.crear(-timedelta(days=2))
        self.assertEqual(r.status_code, 400)
        self.assertIn("La fecha fin debe ser mayor que la fecha inicio.", str(r.data))

    def test_al_editar_se_revisa_con_las_fechas_guardadas(self):
        subasta = Auction.objects.get(id=self.crear(timedelta(days=7)).data["id"])
        # Solo el fin: 40 días después del inicio guardado
        r = self.client.patch(f"{URL}{subasta.id}/", {"ends_at": (self.inicio + timedelta(days=40)).isoformat()},
                              format="json")
        self.assertEqual(r.status_code, 400)
        self.assertIn(DURACION_FUERA_DE_RANGO, str(r.data))
        # Solo el inicio: a dos horas del fin guardado
        r = self.client.patch(f"{URL}{subasta.id}/", {"starts_at": (subasta.ends_at - timedelta(hours=2)).isoformat()},
                              format="json")
        self.assertEqual(r.status_code, 400)
        subasta.refresh_from_db()
        self.assertEqual(subasta.ends_at - subasta.starts_at, timedelta(days=7))

    def test_el_servicio_tambien_lo_revisa(self):
        obra = ArtworkFactory(artist=self.perfil, status="DISPONIBLE")
        with self.assertRaisesMessage(ValueError, DURACION_FUERA_DE_RANGO):
            AuctionService.create_auction(
                seller=self.artista, artwork=obra, base_price=Decimal("100000.00"),
                starts_at=self.inicio, ends_at=self.inicio + timedelta(days=31),
            )
