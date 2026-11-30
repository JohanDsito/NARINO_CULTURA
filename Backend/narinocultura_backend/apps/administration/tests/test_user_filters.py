"""Panel de administración: búsqueda y filtros en /admin/users/ y fecha de registro."""

from rest_framework.test import APITestCase

from tests.factories import AdminUserFactory, ArtistUserFactory, UserFactory

URL = "/api/v1/admin/users/"


class AdminUserFilterTests(APITestCase):
    def setUp(self):
        self.admin = AdminUserFactory(email="admin@narino.test", first_name="Admin")
        self.ana = ArtistUserFactory(email="ana@narino.test", first_name="Ana", last_name="Pérez")
        self.luis = UserFactory(email="luis@correo.test", first_name="Luis", last_name="Guerrero", is_active=False)
        self.client.force_authenticate(user=self.admin)

    def emails(self, **params):
        r = self.client.get(URL, params)
        self.assertEqual(r.status_code, 200)
        return sorted(row["email"] for row in r.data["results"])

    def test_sin_filtros_lista_todos(self):
        self.assertEqual(self.emails(), ["admin@narino.test", "ana@narino.test", "luis@correo.test"])

    def test_busca_por_correo_y_por_nombre(self):
        self.assertEqual(self.emails(search="correo.test"), ["luis@correo.test"])
        self.assertEqual(self.emails(search="pérez"), ["ana@narino.test"])
        self.assertEqual(self.emails(search="  Luis "), ["luis@correo.test"])

    def test_busca_nombre_y_apellido_juntos_palabra_por_palabra(self):
        self.assertEqual(self.emails(search="Ana Pérez"), ["ana@narino.test"])
        self.assertEqual(self.emails(search="pérez ana"), ["ana@narino.test"])
        self.assertEqual(self.emails(search="Ana Guerrero"), [])
        self.assertEqual(self.emails(search="   "), ["admin@narino.test", "ana@narino.test", "luis@correo.test"])

    def test_filtra_por_rol_sin_importar_mayusculas(self):
        self.assertEqual(self.emails(role="artista"), ["ana@narino.test"])

    def test_filtra_por_estado(self):
        self.assertEqual(self.emails(is_active="false"), ["luis@correo.test"])
        self.assertEqual(self.emails(is_active="true"), ["admin@narino.test", "ana@narino.test"])

    def test_un_valor_invalido_de_estado_se_ignora(self):
        self.assertEqual(len(self.emails(is_active="quizas")), 3)

    def test_filtra_por_verificacion(self):
        self.ana.is_verified = False
        self.ana.save(update_fields=["is_verified"])
        self.assertEqual(self.emails(is_verified="false"), ["ana@narino.test"])

    def test_cada_usuario_trae_su_fecha_de_registro_y_ultimo_ingreso(self):
        row = next(r for r in self.client.get(URL).data["results"] if r["email"] == "ana@narino.test")
        self.assertTrue(row["created_at"])
        self.assertIn("last_login", row)

    def test_la_fecha_de_registro_no_se_puede_editar(self):
        r = self.client.patch(f"{URL}{self.ana.id}/", {"created_at": "2000-01-01T00:00:00Z"}, format="json")
        self.assertEqual(r.status_code, 200)
        self.ana.refresh_from_db()
        self.assertNotEqual(self.ana.created_at.year, 2000)


class AdminUserPaginationTests(APITestCase):
    """#152: el listado de usuarios se pagina como los demás (20 por página, `?page_size=` hasta 100)."""

    def setUp(self):
        self.admin = AdminUserFactory()
        UserFactory.create_batch(24, first_name="Lector")
        self.client.force_authenticate(user=self.admin)

    def test_devuelve_20_por_página_con_el_total_y_el_enlace_a_la_siguiente(self):
        r = self.client.get(URL)
        self.assertEqual(r.data["count"], 25)
        self.assertEqual(len(r.data["results"]), 20)
        self.assertIsNone(r.data["previous"])
        self.assertIn("page=2", r.data["next"])

        r = self.client.get(URL, {"page": 2})
        self.assertEqual(len(r.data["results"]), 5)
        self.assertIsNone(r.data["next"])

    def test_page_size_cambia_el_tamaño_hasta_100(self):
        self.assertEqual(len(self.client.get(URL, {"page_size": 10}).data["results"]), 10)
        UserFactory.create_batch(80)
        self.assertEqual(len(self.client.get(URL, {"page_size": 500}).data["results"]), 100)

    def test_los_filtros_se_aplican_antes_de_paginar(self):
        r = self.client.get(URL, {"search": "Lector", "page_size": 5})
        self.assertEqual(r.data["count"], 24)
        self.assertEqual(len(r.data["results"]), 5)

    def test_una_página_que_no_existe_responde_404(self):
        self.assertEqual(self.client.get(URL, {"page": 9}).status_code, 404)

    def test_la_página_hace_las_mismas_consultas_con_pocos_o_muchos_usuarios(self):
        from django.db import connection
        from django.test.utils import CaptureQueriesContext

        def consultas():
            with CaptureQueriesContext(connection) as ctx:
                self.client.get(URL, {"page_size": 100})
            return len(ctx.captured_queries)

        antes = consultas()
        UserFactory.create_batch(30)
        self.assertEqual(consultas(), antes)

