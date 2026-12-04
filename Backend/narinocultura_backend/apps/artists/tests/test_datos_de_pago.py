"""Datos de pago del artista (#480): solo él los ve y los cambia; una cuenta bancaria o un Nequi."""
from rest_framework.test import APITestCase

from apps.artists.models import PayoutAccount
from tests.factories import (
    AdminUserFactory,
    ArtistProfileFactory,
    ArtistUserFactory,
    CulturalManagerFactory,
    UserFactory,
)

URL = "/api/v1/artists/me/payout-account/"
BANCO = {
    "holder_name": "  Ana Pérez ",
    "document_type": "CC",
    "document_number": " 1085123456 ",
    "method": "BANCO",
    "bank_name": " Bancolombia ",
    "account_type": "AHORROS",
    "account_number": " 0012345678 ",
}
NEQUI = {
    "holder_name": "Ana Pérez",
    "document_type": "CC",
    "document_number": "1085123456",
    "method": "NEQUI",
    "nequi_phone": "3001234567",
}


class DatosDePagoTests(APITestCase):
    def setUp(self):
        self.perfil = ArtistProfileFactory()
        self.client.force_authenticate(user=self.perfil.user)

    def test_sin_datos_todavia_404(self):
        r = self.client.get(URL)
        self.assertEqual((r.status_code, r.data["detail"]), (404, "Aún no registras tus datos de pago."))

    def test_registra_una_cuenta_bancaria_y_la_ve_completa(self):
        r = self.client.put(URL, BANCO, format="json")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(
            {k: r.data[k] for k in ("holder_name", "document_number", "bank_name", "account_number", "nequi_phone")},
            {
                "holder_name": "Ana Pérez",
                "document_number": "1085123456",
                "bank_name": "Bancolombia",
                "account_number": "0012345678",
                "nequi_phone": "",
            },
        )
        self.assertEqual(self.client.get(URL).data["account_number"], "0012345678")

    def test_al_pasar_a_nequi_se_borran_los_datos_del_banco(self):
        self.client.put(URL, BANCO, format="json")
        r = self.client.put(URL, NEQUI, format="json")
        self.assertEqual(r.status_code, 200)
        cuenta = PayoutAccount.objects.get(artist=self.perfil)
        self.assertEqual(
            (cuenta.method, cuenta.nequi_phone, cuenta.bank_name, cuenta.account_type, cuenta.account_number),
            ("NEQUI", "3001234567", "", "", ""),
        )
        self.assertEqual(PayoutAccount.objects.count(), 1)

    def test_una_cuenta_bancaria_incompleta_dice_que_falta(self):
        r = self.client.put(URL, {**BANCO, "bank_name": " ", "account_type": "", "account_number": "12-34"}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertEqual(
            {k: r.data[k][0] for k in ("bank_name", "account_type", "account_number")},
            {
                "bank_name": "Escribe el banco.",
                "account_type": "Elige si la cuenta es de ahorros o corriente.",
                "account_number": "Escribe el número de cuenta, solo dígitos (6 a 20).",
            },
        )

    def test_nequi_pide_un_celular_valido(self):
        for celular in ("", "2001234567", "300123456", "30012345678"):
            with self.subTest(celular=celular):
                r = self.client.put(URL, {**NEQUI, "nequi_phone": celular}, format="json")
                self.assertEqual(r.data["nequi_phone"][0], "Escribe el celular de Nequi: 10 dígitos, empieza por 3.")

    def test_titular_y_documento(self):
        r = self.client.put(URL, {**NEQUI, "holder_name": "   ", "document_number": "12.345"}, format="json")
        self.assertEqual(r.data["holder_name"][0], "Escribe el nombre del titular.")
        self.assertIn("sin espacios ni puntos", r.data["document_number"][0])

    def test_quien_no_es_artista_no_tiene_datos_de_pago(self):
        # V-0035: el comprador, el gestor y el administrador no venden: 403
        for quien in (UserFactory(), CulturalManagerFactory(), AdminUserFactory()):
            with self.subTest(rol=quien.role):
                self.client.force_authenticate(user=quien)
                self.assertEqual(self.client.get(URL).status_code, 403)
                self.assertEqual(self.client.put(URL, NEQUI, format="json").status_code, 403)

    def test_artista_sin_perfil_404(self):
        self.client.force_authenticate(user=ArtistUserFactory())
        self.assertEqual(self.client.get(URL).status_code, 404)
        r = self.client.put(URL, NEQUI, format="json")
        self.assertEqual((r.status_code, r.data["detail"]), (404, "No tienes perfil de artista."))

    def test_sin_sesion_401(self):
        self.client.force_authenticate(user=None)
        self.assertEqual(self.client.get(URL).status_code, 401)

    def test_texto_y_enmascarado(self):
        self.client.put(URL, NEQUI, format="json")
        cuenta = PayoutAccount.objects.get(artist=self.perfil)
        self.assertEqual(str(cuenta), "Ana Pérez (Nequi)")
        self.assertEqual(PayoutAccount.mask(""), "")
        self.assertEqual(cuenta.masked()["account"], "•••• 4567")

    def test_se_borran_con_la_cuenta_del_artista(self):
        self.client.put(URL, NEQUI, format="json")
        self.perfil.user.delete()
        self.assertFalse(PayoutAccount.objects.exists())
