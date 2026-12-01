"""`client_ip`: la IP del cliente con la misma regla que los límites de peticiones, y siempre una IP válida."""

from django.test import SimpleTestCase, override_settings
from rest_framework.test import APIRequestFactory

from config.settings import base as base_settings
from utils.http import client_ip


def peticion(xff=None, remote="10.0.0.1"):
    extra = {"REMOTE_ADDR": remote}
    if xff is not None:
        extra["HTTP_X_FORWARDED_FOR"] = xff
    return APIRequestFactory().post("/api/v1/x/", **extra)


class ClientIpTests(SimpleTestCase):
    def test_con_num_proxies_cuenta_la_ip_que_agrego_el_proxy(self):
        rest = {**base_settings.REST_FRAMEWORK, "NUM_PROXIES": 1}
        with override_settings(REST_FRAMEWORK=rest):
            self.assertEqual(client_ip(peticion("203.0.113.7")), "203.0.113.7")
            # Lo que el cliente ponga antes en la cabecera no cambia la IP
            self.assertEqual(client_ip(peticion("6.6.6.6, 203.0.113.7")), "203.0.113.7")
            self.assertEqual(client_ip(peticion(None)), "10.0.0.1")

    def test_sin_num_proxies_una_sola_ip_en_la_cabecera_cuenta(self):
        self.assertEqual(client_ip(peticion("200.1.2.3")), "200.1.2.3")
        self.assertEqual(client_ip(peticion("2001:db8::1")), "2001:db8::1")

    def test_algo_que_no_es_una_ip_cae_a_remote_addr_y_si_tampoco_sirve_queda_vacia(self):
        self.assertEqual(client_ip(peticion("no-es-una-ip")), "10.0.0.1")
        self.assertEqual(client_ip(peticion("1.1.1.1, 2.2.2.2")), "10.0.0.1")
        self.assertEqual(client_ip(peticion("no-es-una-ip", remote="")), "")
