"""Registro de auditoría (HU-07, HU-31, HU-42): cada acción de la administración deja quién, qué, sobre qué y qué
cambió, y el panel lo lee en GET /admin/audit-log/. Los reembolsos, los pagos a artistas y los reclamos se prueban en
sus propios módulos (test_cobros_por_reembolsar, test_liquidaciones, test_reclamos)."""
from datetime import timedelta
from decimal import Decimal
from types import SimpleNamespace

from django.test import SimpleTestCase
from django.utils import timezone
from rest_framework.test import APITestCase

from apps.administration.models import AuditLog
from apps.artworks.models import Artwork
from apps.auctions.models import Auction
from apps.events.models import Event
from apps.users.models import User
from services import auditoria
from tests.envios import listo_para_vender
from tests.factories import (
    AdminUserFactory,
    ArtistProfileFactory,
    ArtistUserFactory,
    ArtworkFactory,
    EventFactory,
    UserFactory,
)

A = AuditLog.Action
USERS = "/api/v1/admin/users/"
LOG = "/api/v1/admin/audit-log/"


class AuditoriaBase(APITestCase):
    def setUp(self):
        self.admin = AdminUserFactory()
        self.client.force_authenticate(user=self.admin)

    def registro(self):
        return AuditLog.objects.get()


class CuentasTests(AuditoriaBase):
    def test_crear_una_cuenta_registra_el_rol(self):
        r = self.client.post(USERS, {"email": "nueva@example.com", "first_name": "Rosa", "last_name": "Muñoz",
                                     "role": "GESTOR_CULTURAL"}, format="json")
        self.assertEqual(r.status_code, 201, r.data)
        registro = self.registro()
        self.assertEqual(
            (registro.actor, registro.actor_email, registro.action, registro.target_type, registro.target_id,
             registro.target_label, registro.changes),
            (self.admin, self.admin.email, A.USUARIO_CREADO, "cuenta", r.data["id"], "nueva@example.com",
             {"role": [None, "GESTOR_CULTURAL"]}),
        )

    def test_cambiar_el_rol_registra_antes_y_despues(self):
        persona = UserFactory(role="COMPRADOR")
        r = self.client.patch(f"{USERS}{persona.id}/", {"role": "ARTISTA", "first_name": persona.first_name},
                              format="json")
        self.assertEqual(r.status_code, 200, r.data)
        # Solo lo que cambió: el nombre era el mismo
        self.assertEqual((self.registro().action, self.registro().changes),
                         (A.USUARIO_EDITADO, {"role": ["COMPRADOR", "ARTISTA"]}))

    def test_una_edicion_sin_cambios_no_deja_registro(self):
        persona = UserFactory()
        r = self.client.patch(f"{USERS}{persona.id}/", {"role": persona.role}, format="json")
        self.assertEqual(r.status_code, 200)
        self.assertFalse(AuditLog.objects.exists())

    def test_suspender_registra_el_estado_y_la_razon(self):
        persona = UserFactory()
        r = self.client.patch(f"{USERS}{persona.id}/", {"is_active": False, "suspension_reason": "Suplantación."},
                              format="json")
        self.assertEqual(r.status_code, 200, r.data)
        self.assertEqual((self.registro().changes, self.registro().detail),
                         ({"is_active": [True, False]}, "Suplantación."))

    def test_un_cambio_que_las_reglas_impiden_no_deja_registro(self):
        r = self.client.patch(f"{USERS}{self.admin.id}/", {"role": "COMPRADOR"}, format="json")
        self.assertEqual(r.status_code, 400)
        self.assertFalse(AuditLog.objects.exists())

    def test_eliminar_una_cuenta_la_deja_reconocible_en_el_registro(self):
        persona = UserFactory(role="ARTISTA")
        r = self.client.delete(f"{USERS}{persona.id}/")
        self.assertEqual(r.status_code, 204)
        registro = self.registro()
        self.assertEqual((registro.action, registro.target_label, registro.changes),
                         (A.USUARIO_ELIMINADO, persona.email, {"role": ["ARTISTA", None]}))

    def test_habilitar_las_pujas(self):
        persona = UserFactory(unpaid_auction_wins=3)
        r = self.client.post(f"{USERS}{persona.id}/enable-bids/")
        self.assertEqual(r.status_code, 200)
        self.assertEqual((self.registro().action, self.registro().target_id), (A.PUJAS_HABILITADAS, str(persona.id)))

    def test_si_se_borra_la_cuenta_de_quien_actuo_el_registro_conserva_su_correo(self):
        otro_admin = AdminUserFactory()
        self.client.force_authenticate(user=otro_admin)
        self.client.post(f"{USERS}{UserFactory(unpaid_auction_wins=3).id}/enable-bids/")
        User.objects.filter(id=otro_admin.id).delete()
        registro = self.registro()
        self.assertEqual((registro.actor, registro.actor_email), (None, otro_admin.email))


class ModeracionTests(AuditoriaBase):
    def setUp(self):
        super().setUp()
        self.perfil = listo_para_vender(ArtistProfileFactory())

    def moderar(self, obra, estado, motivo=""):
        datos = {"status": estado, **({"reason": motivo} if motivo else {})}
        return self.client.patch(f"/api/v1/admin/artworks/{obra.id}/moderate/", datos, format="json")

    def test_aprobar_rechazar_y_retirar_una_obra(self):
        obra = ArtworkFactory(artist=self.perfil, status=Artwork.Status.INACTIVA, title="Volcán Galeras")
        self.assertEqual(self.moderar(obra, "INACTIVA", "La foto está borrosa.").status_code, 200)
        self.assertEqual(self.moderar(obra, "DISPONIBLE").status_code, 200)
        self.assertEqual(self.moderar(obra, "INACTIVA").status_code, 200)
        self.assertEqual(
            [(r.action, r.target_label, r.changes, r.detail) for r in AuditLog.objects.order_by("created_at", "id")],
            [
                (A.OBRA_RECHAZADA, "Volcán Galeras", {}, "La foto está borrosa."),
                (A.OBRA_APROBADA, "Volcán Galeras", {"status": ["INACTIVA", "DISPONIBLE"]}, ""),
                (A.OBRA_RETIRADA, "Volcán Galeras", {"status": ["DISPONIBLE", "INACTIVA"]}, ""),
            ],
        )

    def test_una_moderacion_que_no_procede_no_deja_registro(self):
        obra = ArtworkFactory(artist=self.perfil, status=Artwork.Status.VENDIDA)
        self.assertEqual(self.moderar(obra, "DISPONIBLE").status_code, 400)
        self.assertFalse(AuditLog.objects.exists())

    def test_eliminar_una_obra_por_las_dos_rutas(self):
        una, otra = (ArtworkFactory(artist=self.perfil, title=t) for t in ("Una", "Otra"))
        self.assertEqual(self.client.delete(f"/api/v1/admin/artworks/{una.id}/moderate/").status_code, 204)
        self.assertEqual(self.client.delete(f"/api/v1/artworks/{otra.id}/delete/").status_code, 204)
        self.assertEqual(sorted(AuditLog.objects.values_list("action", "target_label")),
                         [(A.OBRA_ELIMINADA, "Otra"), (A.OBRA_ELIMINADA, "Una")])

    def test_aprobar_y_rechazar_subastas(self):
        artista = ArtistUserFactory()
        perfil = listo_para_vender(ArtistProfileFactory(user=artista))
        ahora = timezone.now()

        def subasta(titulo):
            return Auction.objects.create(
                artwork=ArtworkFactory(artist=perfil, title=titulo), seller=artista, base_price=Decimal("100000"),
                current_price=Decimal("100000"), starts_at=ahora + timedelta(hours=1), ends_at=ahora + timedelta(days=3),
                status=Auction.Status.PENDIENTE,
            )

        buena, mala = subasta("Buena"), subasta("Mala")
        self.assertEqual(self.client.post(f"/api/v1/auctions/{buena.id}/approve/").status_code, 200)
        self.assertEqual(self.client.post(f"/api/v1/auctions/{mala.id}/reject/").status_code, 200)
        # Una que ya no está pendiente no se aprueba otra vez ni deja registro
        self.assertEqual(self.client.post(f"/api/v1/auctions/{buena.id}/approve/").status_code, 400)
        self.assertEqual(sorted(AuditLog.objects.values_list("action", "target_type", "target_label")),
                         [(A.SUBASTA_APROBADA, "subasta", "Buena"), (A.SUBASTA_RECHAZADA, "subasta", "Mala")])

    def test_aprobar_y_rechazar_eventos(self):
        pendiente, otro = EventFactory(is_published=False, title="Feria"), EventFactory(is_published=False, title="Otro")
        self.assertEqual(self.client.post(f"/api/v1/events/{pendiente.id}/approve/").status_code, 200)
        self.assertEqual(self.client.post(f"/api/v1/events/{otro.id}/reject/").status_code, 200)
        self.assertFalse(Event.objects.filter(id=otro.id).exists())
        self.assertEqual(sorted(AuditLog.objects.values_list("action", "target_type", "target_label")),
                         [(A.EVENTO_APROBADO, "evento", "Feria"), (A.EVENTO_RECHAZADO, "evento", "Otro")])


class ListaDelRegistroTests(AuditoriaBase):
    def setUp(self):
        super().setUp()
        self.ana, self.luis = UserFactory(), UserFactory()
        self.primero = auditoria.registrar(self.admin, A.PUJAS_HABILITADAS, self.ana)
        AuditLog.objects.filter(id=self.primero.id).update(created_at=timezone.now() - timedelta(minutes=1))
        self.segundo = auditoria.registrar(self.admin, A.USUARIO_ELIMINADO, self.luis, cambios={"role": ["X", None]})

    def test_lo_mas_reciente_primero_con_la_accion_legible(self):
        r = self.client.get(LOG)
        self.assertEqual(r.status_code, 200)
        self.assertEqual([x["id"] for x in r.data["results"]], [str(self.segundo.id), str(self.primero.id)])
        self.assertEqual(
            {k: r.data["results"][0][k] for k in ("actor_email", "action", "action_label", "target_type",
                                                   "target_id", "target_label", "changes", "detail")},
            {"actor_email": self.admin.email, "action": "USUARIO_ELIMINADO", "action_label": "Eliminó una cuenta",
             "target_type": "cuenta", "target_id": str(self.luis.id), "target_label": self.luis.email,
             "changes": {"role": ["X", None]}, "detail": ""},
        )
        # En el admin de Django se lee igual: quién, qué y sobre qué
        self.assertEqual(str(self.segundo), f"{self.admin.email} · Eliminó una cuenta · {self.luis.email}")

    def test_filtra_por_accion_por_tipo_y_por_objeto(self):
        def ids(**filtros):
            return [x["id"] for x in self.client.get(LOG, filtros).data["results"]]

        self.assertEqual(ids(action="PUJAS_HABILITADAS"), [str(self.primero.id)])
        self.assertEqual(ids(target_type="cuenta"), [str(self.segundo.id), str(self.primero.id)])
        self.assertEqual(ids(target_type="obra"), [])
        self.assertEqual(ids(target_id=str(self.luis.id)), [str(self.segundo.id)])

    def test_una_accion_que_no_existe_responde_400(self):
        r = self.client.get(LOG, {"action": "BORRAR_TODO"})
        self.assertEqual((r.status_code, r.data["action"]), (400, "Esa acción no existe."))

    def test_solo_la_administracion_lo_lee_y_nadie_lo_cambia(self):
        self.assertEqual(self.client.post(LOG, {}).status_code, 405)
        self.client.force_authenticate(user=self.ana)
        self.assertEqual(self.client.get(LOG).status_code, 403)
        self.client.force_authenticate(user=None)
        self.assertEqual(self.client.get(LOG).status_code, 401)


class EtiquetaTests(SimpleTestCase):
    def test_como_se_reconoce_cada_objeto(self):
        self.assertEqual(auditoria.etiqueta(SimpleNamespace(email="a@b.co")), "a@b.co")
        self.assertEqual(auditoria.etiqueta(SimpleNamespace(title="Feria")), "Feria")
        self.assertEqual(auditoria.etiqueta(SimpleNamespace(artwork=SimpleNamespace(title="Cuadro"))), "Cuadro")
        self.assertEqual(auditoria.etiqueta(SimpleNamespace(order_id="abcdef12-3456")), "Orden ABCDEF12")
        self.assertEqual(auditoria.etiqueta(SimpleNamespace(pk="9f1c")), "9f1c")

    def test_solo_los_campos_que_cambiaron(self):
        self.assertEqual(auditoria.cambios({"a": 1, "b": 2}, {"a": 1, "b": 3, "c": None}), {"b": [2, 3]})
