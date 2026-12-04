"""V-0037 (G): los Términos y condiciones y la Política de privacidad. Cada cuenta guarda la versión que aceptó de cada
uno y cuándo; con una que no sea la vigente navega, pero no compra, puja, publica, abre subastas ni da un paso del envío
como artista: la API responde 400 con `code: legal_pending` hasta que acepta en «Actualizamos los términos y la
política» (POST /users/me/legal/)."""
import uuid
from datetime import timedelta
from decimal import Decimal
from unittest.mock import patch

from django.conf import settings
from django.test import TestCase, override_settings
from django.utils import timezone
from rest_framework.test import APITestCase
from rest_framework_simplejwt.tokens import RefreshToken

from apps.artworks.models import Artwork
from apps.auctions.models import Auction
from apps.marketplace.models import CartItem, Order
from apps.shipping.models import Shipment
from apps.shipping.tests.test_pasos_del_envio import EnvioPagadoBase
from apps.users.models import User
from apps.users.serializers import ACEPTAR_PRIVACIDAD, ACEPTAR_TERMINOS
from services import aceptacion_legal
from services.auction_service import AuctionService
from services.marketplace_service import MarketplaceService
from services.payout_service import PayoutService
from tests.envios import entrega, envios, listo_para_vender
from tests.factories import ArtistProfileFactory, ArtworkFactory, UserFactory

POR_ACEPTAR = (
    "Actualizamos los Términos y condiciones y la Política de privacidad. Acéptalos para continuar: si no ves cómo, "
    "entra en la web o actualiza la app."
)
CLAVE = "Clave-de-prueba-123"
REGISTRO = "/api/v1/auth/register/"
YO = "/api/v1/users/me/"
ACEPTAR = "/api/v1/users/me/legal/"
LEGAL = "/api/v1/legal/"


def sin_aceptar(user, **campos):
    """La cuenta con una versión anterior de los Términos (o la que se indique): como las que ya existían."""
    for campo, valor in ({"terms_version": "", "terms_accepted_at": None} | campos).items():
        setattr(user, campo, valor)
    user.save()
    return user


class ServicioTests(TestCase):
    def test_pendiente_si_cualquiera_de_las_dos_no_es_la_vigente(self):
        user = UserFactory()
        self.assertFalse(aceptacion_legal.pendiente(user))
        user.terms_version = "0.9"
        self.assertTrue(aceptacion_legal.pendiente(user))
        user.terms_version = settings.TERMS_VERSION
        user.privacy_policy_version = "1.6"
        self.assertTrue(aceptacion_legal.pendiente(user))

    def test_campos_solo_de_lo_aceptado(self):
        antes = timezone.now()
        privacidad = aceptacion_legal.campos(privacidad=True, terminos=False)
        self.assertEqual(set(privacidad), {"privacy_policy_version", "privacy_accepted_at"})
        self.assertEqual(privacidad["privacy_policy_version"], settings.PRIVACY_POLICY_VERSION)
        self.assertGreaterEqual(privacidad["privacy_accepted_at"], antes)
        terminos = aceptacion_legal.campos(privacidad=False, terminos=True)
        self.assertEqual(set(terminos), {"terms_version", "terms_accepted_at"})
        self.assertEqual(terminos["terms_version"], settings.TERMS_VERSION)
        self.assertEqual(aceptacion_legal.campos(privacidad=False, terminos=False), {})

    def test_aceptar_guarda_solo_lo_aceptado(self):
        user = sin_aceptar(UserFactory(), privacy_policy_version="1.6")
        aceptacion_legal.aceptar(user, privacidad=False)
        user.refresh_from_db()
        self.assertEqual((user.privacy_policy_version, user.terms_version), ("1.6", settings.TERMS_VERSION))
        self.assertIsNotNone(user.terms_accepted_at)


class RegistroTests(APITestCase):
    def _registrar(self, **extra):
        datos = {"email": "nuevo@test.com", "password": "StrongPass123!", "first_name": "Carmen", "last_name": "Rosero",
                 "role": "COMPRADOR", "accept_privacy_policy": True, **extra}
        return self.client.post(REGISTRO, datos, format="json")

    def test_con_las_dos_casillas_guarda_las_dos_versiones_y_sus_fechas(self):
        antes = timezone.now()
        self.assertEqual(self._registrar(accept_terms=True).status_code, 201)
        user = User.objects.get(email="nuevo@test.com")
        self.assertEqual((user.privacy_policy_version, user.terms_version),
                         (settings.PRIVACY_POLICY_VERSION, settings.TERMS_VERSION))
        self.assertGreaterEqual(user.terms_accepted_at, antes)
        self.assertFalse(aceptacion_legal.pendiente(user))

    def test_sin_la_de_los_terminos_se_registra_pero_queda_por_aceptar(self):
        # Las apps publicadas antes de la 1.15.0 no mandan la casilla: se registra y acepta después
        for extra in ({}, {"accept_terms": False}):
            User.objects.filter(email="nuevo@test.com").delete()
            self.assertEqual(self._registrar(**extra).status_code, 201, extra)
            user = User.objects.get(email="nuevo@test.com")
            self.assertEqual((user.terms_version, user.terms_accepted_at), ("", None), extra)
            self.assertTrue(aceptacion_legal.pendiente(user), extra)

    def test_la_version_no_se_falsifica_desde_el_registro(self):
        self.assertEqual(self._registrar(terms_version="9.9", terms_accepted_at="2000-01-01T00:00:00Z").status_code, 201)
        user = User.objects.get(email="nuevo@test.com")
        self.assertEqual((user.terms_version, user.terms_accepted_at), ("", None))


class MiCuentaTests(APITestCase):
    def setUp(self):
        self.user = UserFactory()
        self.client.force_authenticate(self.user)

    def test_la_cuenta_dice_sus_versiones_y_si_le_falta_aceptar(self):
        r = self.client.get(YO)
        self.assertEqual((r.data["privacy_policy_version"], r.data["terms_version"], r.data["legal_pending"]),
                         (settings.PRIVACY_POLICY_VERSION, settings.TERMS_VERSION, False))
        sin_aceptar(self.user)
        r = self.client.get(YO)
        self.assertEqual((r.data["terms_version"], r.data["legal_pending"]), ("", True))

    def test_las_versiones_no_se_cambian_editando_la_cuenta(self):
        sin_aceptar(self.user)
        r = self.client.patch(YO, {"terms_version": settings.TERMS_VERSION, "privacy_policy_version": "9.9",
                                   "legal_pending": False}, format="json")
        self.assertEqual(r.status_code, 200)
        self.user.refresh_from_db()
        self.assertEqual((self.user.terms_version, self.user.privacy_policy_version),
                         ("", settings.PRIVACY_POLICY_VERSION))
        self.assertTrue(r.data["legal_pending"])

    def test_aceptar_con_las_dos_casillas(self):
        sin_aceptar(self.user, privacy_policy_version="1.6", privacy_accepted_at=None)
        antes = timezone.now()
        r = self.client.post(ACEPTAR, {"accept_privacy_policy": True, "accept_terms": True}, format="json")
        self.assertEqual(r.status_code, 200)
        self.assertEqual((r.data["privacy_policy_version"], r.data["terms_version"], r.data["legal_pending"]),
                         (settings.PRIVACY_POLICY_VERSION, settings.TERMS_VERSION, False))
        self.assertEqual(r.data["email"], self.user.email)
        self.user.refresh_from_db()
        self.assertGreaterEqual(self.user.privacy_accepted_at, antes)
        self.assertGreaterEqual(self.user.terms_accepted_at, antes)

    def test_cada_casilla_es_obligatoria_y_sin_las_dos_no_se_guarda_nada(self):
        casos = (
            ({"accept_terms": True}, {"accept_privacy_policy": [ACEPTAR_PRIVACIDAD]}),
            ({"accept_privacy_policy": True, "accept_terms": False}, {"accept_terms": [ACEPTAR_TERMINOS]}),
            ({"accept_privacy_policy": None, "accept_terms": None},
             {"accept_privacy_policy": [ACEPTAR_PRIVACIDAD], "accept_terms": [ACEPTAR_TERMINOS]}),
            ({"accept_privacy_policy": False, "accept_terms": True}, {"accept_privacy_policy": [ACEPTAR_PRIVACIDAD]}),
            ({"accept_privacy_policy": True}, {"accept_terms": [ACEPTAR_TERMINOS]}),
        )
        sin_aceptar(self.user)
        for datos, errores in casos:
            r = self.client.post(ACEPTAR, datos, format="json")
            self.assertEqual(r.status_code, 400, datos)
            self.assertEqual({k: [str(m) for m in v] for k, v in r.data.items()}, errores, datos)
        self.user.refresh_from_db()
        self.assertEqual(self.user.terms_version, "")

    def test_sin_sesion_no_se_acepta(self):
        self.client.force_authenticate(None)
        r = self.client.post(ACEPTAR, {"accept_privacy_policy": True, "accept_terms": True}, format="json")
        self.assertEqual(r.status_code, 401)


class InformacionLegalTests(APITestCase):
    def test_versiones_vigentes_y_comision_sin_sesion(self):
        r = self.client.get(LEGAL)
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.data, {"terms_version": settings.TERMS_VERSION,
                                  "privacy_policy_version": settings.PRIVACY_POLICY_VERSION,
                                  "commission_percent": "0"})

    def test_la_comision_sin_ceros_de_sobra(self):
        for valor, texto in ((Decimal("10.00"), "10"), (Decimal("2.50"), "2.5"), (Decimal("0.00"), "0")):
            with override_settings(PLATFORM_COMMISSION_PERCENT=valor):
                self.assertEqual(self.client.get(LEGAL).data["commission_percent"], texto, valor)

    def test_la_comision_es_la_misma_que_usa_el_cobro_al_artista(self):
        with patch.object(PayoutService, "porcentaje_de_comision", return_value=Decimal("7.50")):
            self.assertEqual(self.client.get(LEGAL).data["commission_percent"], "7.5")
            self.assertEqual(PayoutService.porcentaje_de_comision(), Decimal("7.50"))

    def test_un_token_vencido_no_la_tapa(self):
        self.client.credentials(HTTP_AUTHORIZATION="Bearer vencido")
        self.assertEqual(self.client.get(LEGAL).status_code, 200)


class ExigenciaAlComprarTests(APITestCase):
    def setUp(self):
        self.perfil = ArtistProfileFactory()
        envios(self.perfil)
        self.obra = ArtworkFactory(artist=self.perfil, price=Decimal("90000.00"), status=Artwork.Status.DISPONIBLE)
        self.comprador = sin_aceptar(UserFactory())
        CartItem.objects.create(cart=MarketplaceService.get_or_create_cart(user=self.comprador), artwork=self.obra)
        self.client.force_authenticate(self.comprador)

    def _pagar(self):
        return self.client.post("/api/v1/marketplace/checkout/", entrega([self.perfil], total="90000.00"),
                                format="json")

    def test_sin_aceptar_no_compra_y_al_aceptar_la_orden_guarda_la_version(self):
        r = self._pagar()
        self.assertEqual((r.status_code, r.data), (400, {"detail": POR_ACEPTAR, "code": "legal_pending"}))
        self.assertFalse(Order.objects.exists())
        self.obra.refresh_from_db()
        self.assertEqual(self.obra.status, Artwork.Status.DISPONIBLE)
        aceptacion_legal.aceptar(self.comprador)
        r = self._pagar()
        self.assertEqual(r.status_code, 201, r.data)
        self.assertEqual(Order.objects.get(id=r.data["order_id"]).terms_version, settings.TERMS_VERSION)

    def test_una_version_de_privacidad_anterior_tambien_frena(self):
        aceptacion_legal.aceptar(self.comprador, privacidad=False)
        sin_aceptar(self.comprador, terms_version=settings.TERMS_VERSION, privacy_policy_version="1.6")
        self.assertEqual(self._pagar().data["code"], "legal_pending")


class ExigenciaEnLaSubastaTests(APITestCase):
    def setUp(self):
        self.perfil = listo_para_vender(ArtistProfileFactory())
        self.obra = ArtworkFactory(artist=self.perfil, status=Artwork.Status.EN_SUBASTA)
        ahora = timezone.now()
        self.subasta = Auction.objects.create(
            artwork=self.obra, seller=self.perfil.user, base_price=Decimal("100000.00"),
            current_price=Decimal("100000.00"), starts_at=ahora - timedelta(hours=1), ends_at=ahora + timedelta(hours=1),
            status=Auction.Status.ACTIVA,
        )
        self.postor = UserFactory()

    def test_sin_aceptar_no_puja(self):
        sin_aceptar(self.postor)
        self.client.force_authenticate(self.postor)
        url = f"/api/v1/auctions/{self.subasta.id}/bid/"
        r = self.client.post(url, {"amount": "120000.00"}, format="json")
        self.assertEqual((r.status_code, r.data["code"]), (400, "legal_pending"))
        self.assertFalse(self.subasta.bids.exists())
        aceptacion_legal.aceptar(self.postor)
        self.assertEqual(self.client.post(url, {"amount": "120000.00"}, format="json").status_code, 201)

    def test_sin_aceptar_no_elige_la_entrega_de_la_subasta_ganada_y_al_aceptar_la_orden_guarda_la_version(self):
        envios(self.perfil)
        AuctionService.place_bid(auction=self.subasta, bidder=self.postor, amount=Decimal("120000.00"))
        AuctionService.close_auction(auction=self.subasta, actor=self.perfil.user)
        self.subasta.refresh_from_db()
        orden = self.subasta.payment_order
        self.assertEqual(orden.terms_version, "")
        sin_aceptar(self.postor)
        self.client.force_authenticate(self.postor)
        url = f"/api/v1/marketplace/orders/{orden.id}/delivery/"
        r = self.client.put(url, entrega([self.perfil], total="120000.00"), format="json")
        self.assertEqual((r.status_code, r.data["code"]), (400, "legal_pending"))
        self.assertFalse(orden.shipments.exists())
        aceptacion_legal.aceptar(self.postor)
        self.assertEqual(self.client.put(url, entrega([self.perfil], total="120000.00"), format="json").status_code, 200)
        orden.refresh_from_db()
        self.assertEqual(orden.terms_version, settings.TERMS_VERSION)

    def test_sin_aceptar_el_artista_no_abre_una_subasta(self):
        obra = ArtworkFactory(artist=self.perfil, status=Artwork.Status.DISPONIBLE)
        ahora = timezone.now()
        datos = {"artwork": str(obra.id), "base_price": "50000", "starts_at": (ahora + timedelta(hours=1)).isoformat(),
                 "ends_at": (ahora + timedelta(days=2)).isoformat()}
        sin_aceptar(self.perfil.user)
        self.client.force_authenticate(self.perfil.user)
        r = self.client.post("/api/v1/auctions/", datos, format="json")
        self.assertEqual((r.status_code, r.data["code"]), (400, "legal_pending"))
        self.assertFalse(Auction.objects.filter(artwork=obra).exists())
        aceptacion_legal.aceptar(self.perfil.user)
        self.assertEqual(self.client.post("/api/v1/auctions/", datos, format="json").status_code, 201)


class ExigenciaAlPublicarTests(APITestCase):
    def test_sin_aceptar_el_artista_no_publica_una_obra_ni_en_el_piloto(self):
        from apps.pilot.models import PilotSession

        perfil = listo_para_vender(ArtistProfileFactory())
        sin_aceptar(perfil.user)
        self.client.force_authenticate(perfil.user)
        PilotSession.objects.create(code="P01", profile="Creador", participant=perfil.user)
        r = self.client.post("/api/v1/artworks/", {"title": "Volcán Galeras", "price": "100000"}, format="json")
        self.assertEqual((r.status_code, r.data["code"]), (400, "legal_pending"))
        self.assertFalse(Artwork.objects.exists())
        aceptacion_legal.aceptar(perfil.user)
        r = self.client.post("/api/v1/artworks/", {"title": "Volcán Galeras", "price": "100000"}, format="json")
        self.assertEqual(r.status_code, 201, r.data)


class ExigenciaEnElEnvioTests(EnvioPagadoBase):
    """El artista no da un paso del envío sin aceptar; quien compra sí confirma que recibió su obra."""

    def setUp(self):
        super().setUp()
        self._pagar()

    def _paso(self, envio, paso, datos=None):
        return self.client.post(f"/api/v1/shipping/shipments/{envio.id}/{paso}/", datos or {}, format="json")

    def test_sin_aceptar_el_artista_no_despacha_ni_deja_listo_ni_entrega_con_el_codigo(self):
        sin_aceptar(self.ana.user)
        sin_aceptar(self.luis.user)
        self._como(self.ana.user)
        r = self._paso(self.envio, "ship", {"carrier": "ENVIA", "tracking_number": "1"})
        self.assertEqual((r.status_code, r.data["code"]), (400, "legal_pending"))
        self._como(self.luis.user)
        self.assertEqual(self._paso(self.recoger, "ready").data["code"], "legal_pending")
        self.assertEqual(self._paso(self.recoger, "deliver", {"code": "123456"}).data["code"], "legal_pending")
        # Antes de mirar el envío: tampoco se entera de si existe
        self.assertEqual(self._paso(Shipment(id=uuid.uuid4()), "ready").data["code"], "legal_pending")
        self.envio.refresh_from_db()
        self.recoger.refresh_from_db()
        self.assertEqual((self.envio.status, self.recoger.status),
                         (Shipment.Status.POR_DESPACHAR, Shipment.Status.POR_DESPACHAR))
        aceptacion_legal.aceptar(self.ana.user)
        self._como(self.ana.user)
        self.assertEqual(self._paso(self.envio, "ship", {"carrier": "ENVIA", "tracking_number": "1"}).status_code, 200)

    def test_quien_compra_confirma_que_recibio_aunque_le_falte_aceptar(self):
        self._como(self.ana.user)
        self.assertEqual(self._paso(self.envio, "ship", {"carrier": "ENVIA", "tracking_number": "1"}).status_code, 200)
        sin_aceptar(self.buyer)
        self._como(self.buyer)
        r = self._paso(self.envio, "received")
        self.assertEqual(r.status_code, 200, r.data)
        self.envio.refresh_from_db()
        self.assertEqual(self.envio.status, Shipment.Status.ENTREGADO)


class LoQueNuncaSeFrenaTests(APITestCase):
    """Con los Términos por aceptar, la cuenta sigue siendo suya: la ve, la cambia, sale, la elimina y acepta. Lo que
    se frena es comprar, pujar y vender (y «Recibí mi obra» tampoco se frena: ver ExigenciaEnElEnvioTests)."""

    def setUp(self):
        self.user = sin_aceptar(UserFactory(password=CLAVE))
        self.client.force_authenticate(self.user)

    def test_ve_su_cuenta(self):
        r = self.client.get(YO)
        self.assertEqual((r.status_code, r.data["legal_pending"]), (200, True))

    def test_cambia_su_perfil(self):
        r = self.client.patch(YO, {"first_name": "Rosa"}, format="json")
        self.assertEqual(r.status_code, 200, r.data)
        self.user.refresh_from_db()
        self.assertEqual(self.user.first_name, "Rosa")

    def test_cambia_su_contrasena(self):
        r = self.client.patch(f"{YO}password/", {"current_password": CLAVE, "new_password": "frase larga de prueba"},
                              format="json")
        self.assertEqual(r.status_code, 200, r.data)

    def test_cierra_la_sesion(self):
        r = self.client.post("/api/v1/auth/logout/", {"refresh": str(RefreshToken.for_user(self.user))},
                             format="json")
        self.assertEqual(r.status_code, 200, r.data)

    def test_elimina_su_cuenta(self):
        r = self.client.delete("/api/v1/auth/delete-account/", {"password": CLAVE}, format="json")
        self.assertEqual(r.status_code, 204)
        self.assertFalse(User.objects.filter(pk=self.user.pk).exists())

    def test_acepta(self):
        r = self.client.post(ACEPTAR, {"accept_privacy_policy": True, "accept_terms": True}, format="json")
        self.assertEqual((r.status_code, r.data["legal_pending"]), (200, False))
