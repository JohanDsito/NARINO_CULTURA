"""V-0037: los días hábiles con festivos de Colombia, la zona de un envío, los «Envíos» del artista y «Mis
direcciones» del comprador."""
from datetime import date
from decimal import Decimal

from django.test import SimpleTestCase
from rest_framework.test import APITestCase

from apps.shipping.models import Address, ShippingSettings, Zone
from services import shipping_service
from tests.envios import CALI, IPIALES, PASTO, direccion, envios
from tests.factories import AdminUserFactory, ArtistProfileFactory, ArtistUserFactory, UserFactory

ENVIOS = "/api/v1/artists/me/shipping/"
DIRECCIONES = "/api/v1/shipping/addresses/"


class DiasHabilesYZonaTests(SimpleTestCase):
    def test_no_cuenta_fines_de_semana_ni_festivos(self):
        # Viernes 4-dic-2026 + 2 hábiles: el lunes 7 cuenta, el martes 8 es la Inmaculada Concepción
        self.assertEqual(shipping_service.sumar_dias_habiles(date(2026, 12, 4), 2), date(2026, 12, 9))
        self.assertFalse(shipping_service.es_habil(date(2026, 12, 8)))
        self.assertFalse(shipping_service.es_habil(date(2026, 12, 5)))
        self.assertTrue(shipping_service.es_habil(date(2026, 12, 9)))
        self.assertEqual(shipping_service.sumar_dias_habiles(date(2026, 12, 9), 0), date(2026, 12, 9))

    def test_la_zona_compara_municipio_y_departamento(self):
        self.assertEqual(shipping_service.zona(PASTO, PASTO), Zone.LOCAL)
        self.assertEqual(shipping_service.zona(PASTO, IPIALES), Zone.DEPARTAMENTO)
        self.assertEqual(shipping_service.zona(PASTO, CALI), Zone.NACIONAL)

    def test_las_zonas_son_las_del_glosario(self):
        from pathlib import Path

        from django.conf import settings

        doc = (Path(settings.BASE_DIR).parent.parent / "docs" / "GLOSARIO.md").read_text(encoding="utf-8")
        for valor, etiqueta in Zone.choices:
            self.assertIn(f"- `{valor}`: «{etiqueta}»", doc)
        self.assertEqual(Zone.LOCAL.label, "Mismo municipio del artista")


class MisEnviosTests(APITestCase):
    def setUp(self):
        self.perfil = ArtistProfileFactory()
        self.client.force_authenticate(self.perfil.user)

    def _guardar(self, **campos):
        datos = {
            "origin_municipality": PASTO,
            "ships": True,
            "rate_local": "0",
            "rate_department": "12000",
            "rate_national": None,
            "pickup": False,
            "dispatch_days": 3,
            **campos,
        }
        return self.client.put(ENVIOS, datos, format="json")

    def test_sin_configurar_responde_404(self):
        r = self.client.get(ENVIOS)
        self.assertEqual(r.status_code, 404)
        self.assertEqual(r.data["detail"], "Aún no configuras tus envíos.")

    def test_guarda_y_devuelve_los_envios_con_el_municipio_de_origen(self):
        r = self._guardar()
        self.assertEqual(r.status_code, 200, r.data)
        self.assertEqual(
            r.data["origin"],
            {"code": PASTO, "name": "Pasto", "department_code": "52", "department_name": "Nariño"},
        )
        self.assertEqual(r.data["rate_local"], "0.00")
        self.assertIsNone(r.data["rate_national"])
        config = ShippingSettings.objects.get(artist=self.perfil)
        self.assertEqual(config.rate_for(Zone.DEPARTAMENTO), Decimal("12000.00"))
        self.assertIsNone(config.rate_for(Zone.NACIONAL))
        self.assertEqual(self.client.get(ENVIOS).data["dispatch_days"], 3)
        self.assertIn(str(self.perfil.id), str(config))
        # Un segundo guardado cambia lo que hay, no crea otro
        self.assertEqual(self._guardar(dispatch_days=7).status_code, 200)
        self.assertEqual(ShippingSettings.objects.get(artist=self.perfil).dispatch_days, 7)

    def test_explica_cada_dato_que_falta(self):
        casos = [
            ({"ships": False, "pickup": False}, "non_field_errors",
             "Elige al menos una forma de entrega: envío por transportadora o recoger en persona."),
            ({"rate_local": None, "rate_department": None}, "rate_local",
             "Pon la tarifa de al menos una zona, o marca «gratis» (0)."),
            ({"pickup": True, "pickup_address": "  "}, "pickup_address", "Escribe la dirección o el punto donde entregas."),
            ({"origin_municipality": "99999"}, "origin_municipality", "Elige un municipio de la lista."),
            ({"dispatch_days": 0}, "dispatch_days", "El plazo de despacho va de 1 a 10 días hábiles."),
            ({"dispatch_days": 11}, "dispatch_days", "El plazo de despacho va de 1 a 10 días hábiles."),
            ({"rate_local": "-1"}, "rate_local", "Asegúrese de que este valor es mayor o igual a 0."),
        ]
        for campos, campo, mensaje in casos:
            with self.subTest(campo=campo, campos=campos):
                r = self._guardar(**campos)
                self.assertEqual(r.status_code, 400)
                self.assertEqual(str(r.data[campo][0]), mensaje)
        self.assertFalse(ShippingSettings.objects.exists())

    def test_al_editar_valida_contra_lo_que_ya_estaba_guardado(self):
        envios(self.perfil, ships=False, pickup=True)
        r = self.client.put(ENVIOS, {"origin_municipality": PASTO, "pickup": False}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertIn("al menos una forma de entrega", str(r.data))

    def test_solo_el_artista(self):
        for user in (UserFactory(), AdminUserFactory()):
            self.client.force_authenticate(user)
            self.assertEqual(self.client.get(ENVIOS).status_code, 403)
        self.client.force_authenticate(ArtistUserFactory())
        r = self.client.get(ENVIOS)
        self.assertEqual(r.status_code, 404)
        self.assertEqual(r.data["detail"], "No tienes perfil de artista.")


class MisDireccionesTests(APITestCase):
    def setUp(self):
        self.user = UserFactory()
        self.client.force_authenticate(self.user)

    def _crear(self, **campos):
        datos = {
            "recipient_name": "Carmen Rosero",
            "recipient_phone": "300 123 4567",
            "municipality": IPIALES,
            "address_line": "Calle 15 # 6-20",
            **campos,
        }
        return self.client.post(DIRECCIONES, datos, format="json")

    def test_la_primera_queda_predeterminada_y_trae_su_municipio(self):
        r = self._crear(is_default=False)
        self.assertEqual(r.status_code, 201, r.data)
        self.assertTrue(r.data["is_default"])
        self.assertEqual(r.data["place"]["name"], "Ipiales")
        self.assertEqual(r.data["place"]["department_name"], "Nariño")
        self.assertIn("Carmen Rosero", str(Address.objects.get()))

    def test_una_nueva_predeterminada_le_quita_la_marca_a_la_anterior(self):
        primera = direccion(self.user)
        r = self._crear(is_default=True)
        self.assertEqual(r.status_code, 201)
        primera.refresh_from_db()
        self.assertFalse(primera.is_default)
        self.assertEqual(Address.objects.filter(user=self.user, is_default=True).count(), 1)
        # Una que no se pide predeterminada no cambia la marca
        self.assertFalse(self._crear().data["is_default"])
        self.assertEqual([a["is_default"] for a in self.client.get(DIRECCIONES).data], [True, False, False])

    def test_cambiar_la_predeterminada_al_editar(self):
        primera = direccion(self.user)
        segunda = direccion(self.user, municipality=CALI)
        r = self.client.patch(f"{DIRECCIONES}{segunda.id}/", {"is_default": True}, format="json")
        self.assertEqual(r.status_code, 200)
        primera.refresh_from_db()
        self.assertFalse(primera.is_default)
        # La predeterminada no se puede desmarcar sola: siempre hay una mientras haya direcciones
        r = self.client.patch(f"{DIRECCIONES}{segunda.id}/", {"is_default": False}, format="json")
        self.assertTrue(r.data["is_default"])
        # Editar otro dato no toca la marca
        r = self.client.patch(f"{DIRECCIONES}{primera.id}/", {"neighborhood": "Centro"}, format="json")
        self.assertEqual(r.data["neighborhood"], "Centro")
        self.assertFalse(r.data["is_default"])

    def test_al_borrar_la_predeterminada_pasa_a_la_siguiente(self):
        primera = direccion(self.user)
        segunda = direccion(self.user, municipality=CALI)
        self.assertEqual(self.client.delete(f"{DIRECCIONES}{segunda.id}/").status_code, 204)
        primera.refresh_from_db()
        self.assertTrue(primera.is_default)
        tercera = direccion(self.user, municipality=CALI)
        self.assertEqual(self.client.delete(f"{DIRECCIONES}{primera.id}/").status_code, 204)
        tercera.refresh_from_db()
        self.assertTrue(tercera.is_default)
        self.assertEqual(self.client.delete(f"{DIRECCIONES}{tercera.id}/").status_code, 204)
        self.assertFalse(Address.objects.exists())

    def test_valida_en_lenguaje_llano(self):
        casos = [
            ({"recipient_name": ""}, "recipient_name", "Escribe quién recibe."),
            ({"recipient_phone": ""}, "recipient_phone", "Escribe el teléfono de quien recibe."),
            ({"recipient_phone": "12ab"}, "recipient_phone", "Escribe un teléfono válido (7 a 15 dígitos)"),
            ({"address_line": ""}, "address_line", "Escribe la dirección."),
            ({"municipality": "52999"}, "municipality", "Elige un municipio de la lista."),
        ]
        for campos, campo, mensaje in casos:
            with self.subTest(campo=campo):
                r = self._crear(**campos)
                self.assertEqual(r.status_code, 400)
                self.assertEqual(str(r.data[campo][0]), mensaje)

    def test_hasta_diez_direcciones(self):
        for _ in range(10):
            direccion(self.user)
        r = self._crear()
        self.assertEqual(r.status_code, 400)
        self.assertEqual(
            r.data["detail"], "Puedes guardar hasta 10 direcciones. Borra una que ya no uses para agregar otra."
        )
        self.assertEqual(Address.objects.filter(user=self.user).count(), 10)

    def test_un_municipio_que_salio_de_la_divipola_no_tumba_la_libreta(self):
        # Si una actualización del DANE retira un código, la dirección guardada se sigue mostrando, sin su lugar
        Address.objects.create(user=self.user, recipient_name="Ana", recipient_phone="3001234567", municipality="99999",
                               address_line="Calle 1", is_default=True)
        r = self.client.get(DIRECCIONES)
        self.assertEqual(r.status_code, 200)
        self.assertIsNone(r.data[0]["place"])

    def test_nadie_ve_ni_toca_la_direccion_ajena(self):
        ajena = direccion(UserFactory())
        self.assertEqual(self.client.get(DIRECCIONES).data, [])
        self.assertEqual(self.client.get(f"{DIRECCIONES}{ajena.id}/").status_code, 404)
        self.assertEqual(self.client.delete(f"{DIRECCIONES}{ajena.id}/").status_code, 404)
        self.client.force_authenticate(AdminUserFactory())
        self.assertEqual(self.client.get(DIRECCIONES).status_code, 403)
        self.client.force_authenticate(None)
        self.assertEqual(self.client.get(DIRECCIONES).status_code, 401)
