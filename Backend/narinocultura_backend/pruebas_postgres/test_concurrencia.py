"""
Concurrencia real (S7–S8 de la revisión QA del 7-dic): varias personas pujan o compran en el mismo instante.

Cada hilo abre su propia conexión a Postgres y todos arrancan juntos (una barrera). Lo que se comprueba es lo que el
bloqueo de fila (SELECT ... FOR UPDATE) promete: nunca dos ganadores con el mismo precio, nunca una puja aceptada por
debajo del mínimo que ya había subido otro, y nunca dos órdenes para la misma obra.

No corren con `manage.py test apps` (SQLite): ver config/settings/test_postgres.py.
"""
import threading
from concurrent.futures import ThreadPoolExecutor
from datetime import timedelta
from decimal import Decimal

from django.core.exceptions import ImproperlyConfigured
from django.db import connection
from django.test import TransactionTestCase
from django.utils import timezone

from apps.artworks.models import Artwork
from apps.auctions.models import Auction, Bid
from apps.marketplace.models import Cart, CartItem, Order
from services.auction_service import AuctionService
from services.marketplace_service import MarketplaceService
from tests.envios import envios
from tests.factories import ArtistProfileFactory, ArtistUserFactory, ArtworkFactory, UserFactory

PERSONAS = 8


class ConcurrenciaTestCase(TransactionTestCase):
    @classmethod
    def setUpClass(cls):
        super().setUpClass()
        if connection.vendor != "postgresql":
            raise ImproperlyConfigured("Estas pruebas necesitan PostgreSQL: DJANGO_SETTINGS_MODULE=config.settings.test_postgres.")

    @staticmethod
    def en_paralelo(funciones):
        """Corre las funciones a la vez, cada una en su hilo y con su conexión; devuelve (resultado, error) de cada una."""
        barrera = threading.Barrier(len(funciones))

        def correr(funcion):
            try:
                barrera.wait()
                return funcion(), None
            except Exception as error:  # noqa: BLE001 - la prueba revisa qué error recibió cada una
                return None, error
            finally:
                connection.close()

        with ThreadPoolExecutor(max_workers=len(funciones)) as hilos:
            return list(hilos.map(correr, funciones))


class PujasAlMismoTiempoTests(ConcurrenciaTestCase):
    def setUp(self):
        artista = ArtistUserFactory()
        obra = ArtworkFactory(artist=ArtistProfileFactory(user=artista), status=Artwork.Status.EN_SUBASTA)
        ahora = timezone.now()
        self.subasta = Auction.objects.create(
            artwork=obra, seller=artista, base_price=Decimal("100000.00"), current_price=Decimal("100000.00"),
            starts_at=ahora - timedelta(minutes=1), ends_at=ahora + timedelta(hours=1), status=Auction.Status.ACTIVA,
        )
        self.personas = [UserFactory() for _ in range(PERSONAS)]

    def pujar(self, persona, monto):
        return lambda: AuctionService.place_bid(auction=self.subasta, bidder=persona, amount=Decimal(monto))

    def test_ocho_personas_con_la_puja_minima_solo_gana_una(self):
        resultados = self.en_paralelo([self.pujar(p, "105000") for p in self.personas])

        aceptadas = [puja for puja, error in resultados if error is None]
        rechazos = [str(error) for _, error in resultados if error is not None]
        self.assertEqual(len(aceptadas), 1)
        # Las demás ven el precio que dejó la primera: el mínimo ya subió al 5 % sobre $105.000
        self.assertEqual(rechazos, ["La puja mínima es $110.250."] * (PERSONAS - 1))
        self.subasta.refresh_from_db()
        self.assertEqual(self.subasta.current_price, Decimal("105000.00"))
        self.assertEqual(self.subasta.highest_bidder_id, aceptadas[0].bidder_id)
        self.assertEqual(Bid.objects.filter(auction=self.subasta).count(), 1)

    def test_con_montos_distintos_el_historial_siempre_sube_y_el_precio_es_la_ultima_puja(self):
        montos = [105000 + 6000 * n for n in range(PERSONAS)]
        resultados = self.en_paralelo([self.pujar(p, m) for p, m in zip(self.personas, montos, strict=True)])

        errores = {str(error) for _, error in resultados if error is not None}
        self.assertTrue(all(e.startswith("La puja mínima es ") for e in errores), errores)
        pujas = list(Bid.objects.filter(auction=self.subasta).order_by("created_at", "id"))
        self.assertEqual(len(pujas), sum(1 for _, error in resultados if error is None))
        anterior = Decimal("100000.00")
        for puja in pujas:
            # Cada puja aceptada supera en al menos 5 % a la que había cuando entró (la anterior del historial)
            self.assertGreaterEqual(puja.amount, anterior * Decimal("1.05"))
            anterior = puja.amount
        self.subasta.refresh_from_db()
        self.assertEqual(self.subasta.current_price, pujas[-1].amount)
        self.assertEqual(self.subasta.highest_bidder_id, pujas[-1].bidder_id)


class CompraDeLaMismaObraTests(ConcurrenciaTestCase):
    def test_ocho_carritos_con_la_misma_obra_dan_una_sola_orden(self):
        perfil = ArtistProfileFactory()
        envios(perfil)
        obra = ArtworkFactory(artist=perfil, price="90000.00")
        compradores = [UserFactory() for _ in range(PERSONAS)]
        for comprador in compradores:
            CartItem.objects.create(cart=Cart.objects.create(user=comprador), artwork=obra)

        def comprar(comprador):
            return lambda: MarketplaceService.checkout(
                user=comprador, order_type=Order.Type.COMPRA_DIRECTA, deliveries={str(perfil.id): "RECOGER"},
                expected_total=Decimal("90000.00"),
            )

        resultados = self.en_paralelo([comprar(c) for c in compradores])

        ordenes = [orden for orden, error in resultados if error is None]
        rechazos = [str(error) for _, error in resultados if error is not None]
        self.assertEqual(len(ordenes), 1)
        self.assertEqual(rechazos, ["Hay obras en el carrito que ya no están disponibles."] * (PERSONAS - 1))
        self.assertEqual(Order.objects.filter(items__artwork=obra).count(), 1)
        obra.refresh_from_db()
        self.assertEqual(obra.status, Artwork.Status.INACTIVA)
