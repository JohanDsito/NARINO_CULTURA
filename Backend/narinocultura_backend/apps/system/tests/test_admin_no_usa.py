"""V-0035: el administrador modera y crea eventos institucionales. No compra, no puja, no sigue ni guarda favoritos."""
import uuid

from rest_framework.test import APITestCase

from tests.factories import AdminUserFactory, ArtistProfileFactory, MusicianProfileFactory, UserFactory
from utils.permissions import ADMIN_NO_USA

API = "/api/v1"


class AdminNoUsaTests(APITestCase):
    def setUp(self):
        self.artista = ArtistProfileFactory()
        self.musico = MusicianProfileFactory()
        nada = uuid.uuid4()
        self.acciones = [
            ("get", f"{API}/marketplace/cart/"),
            ("post", f"{API}/marketplace/cart/items/"),
            ("delete", f"{API}/marketplace/cart/items/"),
            ("get", f"{API}/marketplace/favorites/"),
            ("post", f"{API}/marketplace/favorites/"),
            ("post", f"{API}/marketplace/checkout/"),
            ("get", f"{API}/marketplace/orders/"),
            ("post", f"{API}/marketplace/orders/{nada}/decline-offer/"),
            ("post", f"{API}/payments/initiate/"),
            ("post", f"{API}/auctions/{nada}/bid/"),
            ("post", f"{API}/artists/{self.artista.slug}/follow/"),
            ("get", f"{API}/artists/following/"),
            ("post", f"{API}/musicians/{self.musico.slug}/follow/"),
            ("get", f"{API}/musicians/following/"),
        ]

    def test_el_administrador_recibe_403_con_el_motivo(self):
        self.client.force_authenticate(user=AdminUserFactory())
        for metodo, url in self.acciones:
            with self.subTest(url=url, metodo=metodo):
                r = getattr(self.client, metodo)(url, {}, format="json")
                self.assertEqual(r.status_code, 403)
                self.assertEqual(r.data["detail"], ADMIN_NO_USA)

    def test_sin_sesion_sigue_siendo_401(self):
        for metodo, url in self.acciones:
            with self.subTest(url=url, metodo=metodo):
                self.assertEqual(getattr(self.client, metodo)(url, {}, format="json").status_code, 401)

    def test_quien_usa_la_plataforma_sigue_entrando(self):
        # El permiso no le cierra nada a los demás roles: cada acción responde lo de siempre (sin 401 ni 403)
        self.client.force_authenticate(user=UserFactory())
        for metodo, url in self.acciones:
            with self.subTest(url=url, metodo=metodo):
                self.assertNotIn(getattr(self.client, metodo)(url, {}, format="json").status_code, (401, 403))
