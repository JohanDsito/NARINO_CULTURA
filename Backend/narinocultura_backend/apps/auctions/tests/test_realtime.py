from datetime import timedelta
from decimal import Decimal
from unittest.mock import patch

from asgiref.sync import async_to_sync
from channels.layers import get_channel_layer
from django.db import transaction
from django.test import TestCase
from django.utils import timezone
from rest_framework.test import APIClient

from apps.artworks.models import Artwork
from apps.auctions.models import Auction
from apps.auctions.tasks import close_expired_auctions
from apps.notifications.models import NotificationLog
from services.auction_service import AuctionService
from tests.factories import ArtistProfileFactory, ArtistUserFactory, ArtworkFactory, UserFactory


class AuctionRealtimeTests(TestCase):
    """HU-B03 y HU-B06: contrato WebSocket, emisión tras el commit, cierre automático y reglas de puja."""

    def setUp(self):
        self.seller = ArtistUserFactory()
        self.profile = ArtistProfileFactory(user=self.seller)
        self.bidder = UserFactory(first_name="Ana", last_name="Pérez")
        self.auction = self._auction()

    def _auction(self, *, starts=-1, ends=24):
        now = timezone.now()
        return Auction.objects.create(
            artwork=ArtworkFactory(artist=self.profile, status=Artwork.Status.EN_SUBASTA),
            seller=self.seller,
            base_price=Decimal("100000.00"),
            current_price=Decimal("100000.00"),
            starts_at=now + timedelta(hours=starts),
            ends_at=now + timedelta(hours=ends),
            status=Auction.Status.ACTIVA,
        )

    def _payloads(self, mock):
        return [c.kwargs["payload"] for c in mock.call_args_list]

    # --- contrato de eventos ----------------------------------------------------

    def test_bid_emits_bid_placed_with_web_and_mobile_fields(self):
        with patch.object(AuctionService, "_broadcast") as broadcast, self.captureOnCommitCallbacks(execute=True):
            AuctionService.place_bid(auction=self.auction, bidder=self.bidder, amount=Decimal("120000.00"))
        (payload,) = self._payloads(broadcast)
        self.assertEqual(payload["type"], "bid_placed")
        self.assertEqual(payload["current_price"], "120000.00")
        self.assertEqual(payload["amount"], "120000.00")
        self.assertEqual(payload["highest_bidder_id"], str(self.bidder.id))
        self.assertEqual(payload["bidder_name"], "Ana P.")
        self.assertIn("ends_at", payload)
        # La sala muestra la próxima puja mínima sin pedir la subasta otra vez (HU-27)
        self.assertEqual(payload["minimum_bid"], "126000")

    def test_manual_close_emits_auction_closed(self):
        AuctionService.place_bid(auction=self.auction, bidder=self.bidder, amount=Decimal("120000.00"))
        with patch.object(AuctionService, "_broadcast") as broadcast, self.captureOnCommitCallbacks(execute=True):
            AuctionService.close_auction(auction=self.auction, actor=self.seller)
        (payload,) = self._payloads(broadcast)
        self.assertEqual(payload["type"], "auction_closed")
        self.assertEqual(payload["winner_id"], str(self.bidder.id))
        self.assertEqual(payload["current_price"], "120000.00")

    def test_event_reaches_clients_subscribed_to_the_auction_group(self):
        layer = get_channel_layer()
        channel = async_to_sync(layer.new_channel)()
        async_to_sync(layer.group_add)(f"auction_{self.auction.id}", channel)
        with self.captureOnCommitCallbacks(execute=True):
            AuctionService.place_bid(auction=self.auction, bidder=self.bidder, amount=Decimal("130000.00"))
        message = async_to_sync(layer.receive)(channel)
        self.assertEqual(message["type"], "auction_event")
        self.assertEqual(message["payload"]["type"], "bid_placed")
        async_to_sync(layer.group_discard)(f"auction_{self.auction.id}", channel)

    def test_no_event_when_transaction_rolls_back(self):
        with patch.object(AuctionService, "_broadcast") as broadcast, self.captureOnCommitCallbacks(execute=True):
            try:
                with transaction.atomic():
                    AuctionService.place_bid(auction=self.auction, bidder=self.bidder, amount=Decimal("120000.00"))
                    raise RuntimeError("fallo posterior")
            except RuntimeError:
                pass
        broadcast.assert_not_called()
        self.auction.refresh_from_db()
        self.assertEqual(self.auction.current_price, Decimal("100000.00"))

    # --- cierre automático ----------------------------------------------------------

    def test_automatic_close_emits_event_and_notifies_winner(self):
        AuctionService.place_bid(auction=self.auction, bidder=self.bidder, amount=Decimal("120000.00"))
        Auction.objects.filter(id=self.auction.id).update(ends_at=timezone.now() - timedelta(minutes=1))
        with patch.object(AuctionService, "_broadcast") as broadcast, self.captureOnCommitCallbacks(execute=True):
            close_expired_auctions()
        self.auction.refresh_from_db()
        self.assertEqual(self.auction.status, Auction.Status.CERRADA)
        self.assertEqual(self.auction.winner_id, self.bidder.id)
        (payload,) = self._payloads(broadcast)
        self.assertEqual(payload["type"], "auction_closed")
        log = NotificationLog.objects.get(notification_type="AUCTION_CLOSED")
        self.assertEqual(log.payload["winner_email"], self.bidder.email)

    def test_bid_on_expired_auction_closes_it(self):
        """Antes el cierre se revertía junto con el error de la puja."""
        expired = self._auction(starts=-48, ends=-1)
        with self.assertRaisesMessage(ValueError, "finalizó"):
            AuctionService.place_bid(auction=expired, bidder=self.bidder, amount=Decimal("500000.00"))
        expired.refresh_from_db()
        self.assertEqual(expired.status, Auction.Status.CERRADA)
        self.assertFalse(expired.bids.exists())

    # --- reglas de puja (HU-B06) ------------------------------------------------------

    def test_seller_cannot_bid_on_own_auction(self):
        with self.assertRaisesMessage(ValueError, "propia subasta"):
            AuctionService.place_bid(auction=self.auction, bidder=self.seller, amount=Decimal("200000.00"))
        self.assertFalse(self.auction.bids.exists())

    def test_status_is_checked_on_the_locked_row(self):
        """Una instancia desactualizada (ACTIVA en memoria, CERRADA en BD) no permite pujar."""
        stale = Auction.objects.get(id=self.auction.id)
        Auction.objects.filter(id=self.auction.id).update(status=Auction.Status.CERRADA)
        with self.assertRaisesMessage(ValueError, "no está activa"):
            AuctionService.place_bid(auction=stale, bidder=self.bidder, amount=Decimal("200000.00"))

    def test_price_is_checked_on_the_locked_row(self):
        stale = Auction.objects.get(id=self.auction.id)
        AuctionService.place_bid(auction=self.auction, bidder=UserFactory(), amount=Decimal("150000.00"))
        with self.assertRaisesMessage(ValueError, "La puja mínima es $157.500."):
            AuctionService.place_bid(auction=stale, bidder=self.bidder, amount=Decimal("120000.00"))

    def test_bid_api_rejects_seller(self):
        client = APIClient()
        client.force_authenticate(user=self.seller)
        r = client.post(f"/api/v1/auctions/{self.auction.id}/bid/", {"amount": "200000.00"}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertIn("propia subasta", r.data["detail"])


class PujaMinimaTests(TestCase):
    """HU-27: cada puja sube al menos `AUCTION_MIN_INCREMENT_PCT` sobre el precio actual (la primera, sobre el base)."""

    def setUp(self):
        artist = ArtistUserFactory()
        artwork = ArtworkFactory(artist=ArtistProfileFactory(user=artist), status=Artwork.Status.EN_SUBASTA)
        now = timezone.now()
        self.auction = Auction.objects.create(
            artwork=artwork, seller=artist, base_price=Decimal("100000.00"), current_price=Decimal("100000.00"),
            starts_at=now - timedelta(minutes=1), ends_at=now + timedelta(hours=1), status=Auction.Status.ACTIVA,
        )
        self.ana, self.luis = UserFactory(), UserFactory()

    def pujar(self, bidder, monto):
        return AuctionService.place_bid(auction=self.auction, bidder=bidder, amount=Decimal(monto))

    def test_la_primera_puja_sube_5_por_ciento_sobre_el_base(self):
        with self.assertRaisesMessage(ValueError, "La puja mínima es $105.000."):
            self.pujar(self.ana, "104999")
        self.pujar(self.ana, "105000")
        self.auction.refresh_from_db()
        self.assertEqual(AuctionService.minimum_bid(self.auction), Decimal("110250"))

    def test_quien_va_ganando_puede_subir_su_puja_con_el_mismo_incremento(self):
        self.pujar(self.ana, "105000")
        with self.assertRaisesMessage(ValueError, "La puja mínima es $110.250."):
            self.pujar(self.ana, "110000")
        self.pujar(self.ana, "110250")

    def test_se_redondea_hacia_arriba_al_peso(self):
        self.auction.current_price = Decimal("100001.00")
        self.assertEqual(AuctionService.minimum_bid(self.auction), Decimal("105002"))

    def test_sin_incremento_basta_con_superar_el_precio_por_un_peso(self):
        with self.settings(AUCTION_MIN_INCREMENT_PCT=Decimal("0")):
            self.assertEqual(AuctionService.minimum_bid(self.auction), Decimal("100001"))
            with self.assertRaisesMessage(ValueError, "La puja mínima es $100.001."):
                self.pujar(self.luis, "100000")
            self.pujar(self.luis, "100001")

    def test_la_subasta_dice_su_puja_minima_y_la_regla(self):
        r = APIClient().get(f"/api/v1/auctions/{self.auction.id}/")
        self.assertEqual((r.data["minimum_bid"], r.data["min_increment_pct"]), ("105000", "5"))
        r = APIClient().get("/api/v1/auctions/")
        self.assertEqual(r.data["results"][0]["minimum_bid"], "105000")

    def test_la_api_rechaza_una_puja_bajo_el_minimo_con_el_monto(self):
        client = APIClient()
        client.force_authenticate(self.ana)
        r = client.post(f"/api/v1/auctions/{self.auction.id}/bid/", {"amount": "104000"}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["detail"], "La puja mínima es $105.000.")
