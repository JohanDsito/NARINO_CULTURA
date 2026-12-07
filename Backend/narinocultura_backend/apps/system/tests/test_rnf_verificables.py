"""RNF verificables con pruebas automatizadas (plan de evaluación del documento de grado).

- RNF01: las contraseñas se guardan con Argon2 en producción (las pruebas usan MD5 por velocidad, a propósito).
- RNF04: la limitación de tasa de producción responde 429 al pasar el límite (también respalda el caso CP-009,
  fuerza bruta en el login).
- RNF03: auditoría del control de acceso de TODAS las rutas de /api/v1/, recorridas con el resolvedor de URL:
  sin token, cada ruta responde 401 salvo las públicas de la lista blanca; las de admin/ responden 403 a un
  usuario que no es administrador. Una ruta nueva sin permisos hace fallar la prueba.
"""

import ast
import importlib
import pathlib
import re

from django.conf import settings
from django.contrib.auth.hashers import check_password, make_password
from django.core.cache import cache
from django.test import SimpleTestCase, override_settings
from django.urls import URLPattern, URLResolver, get_resolver
from rest_framework.test import APITestCase
from rest_framework.views import APIView

from tests.factories import UserFactory

BASE = importlib.import_module("config.settings.base")
CACHE_LOCAL = {"default": {"BACKEND": "django.core.cache.backends.locmem.LocMemCache", "LOCATION": "rnf04"}}


# ── RNF01 ─────────────────────────────────────────────────────────────────────────────────────────────────────────
class Argon2Tests(SimpleTestCase):
    def test_argon2_es_el_primer_hasher_de_la_configuracion_base(self):
        self.assertEqual(BASE.PASSWORD_HASHERS[0], "django.contrib.auth.hashers.Argon2PasswordHasher")

    def test_produccion_no_cambia_los_hashers(self):
        ruta = pathlib.Path(settings.BASE_DIR, "config", "settings", "production.py")
        arbol = ast.parse(ruta.read_text(encoding="utf-8"))
        asignados = {t.id for n in ast.walk(arbol) if isinstance(n, ast.Assign) for t in n.targets if isinstance(t, ast.Name)}
        self.assertNotIn("PASSWORD_HASHERS", asignados)

    def test_con_los_hashers_de_produccion_la_clave_se_guarda_con_argon2(self):
        with override_settings(PASSWORD_HASHERS=BASE.PASSWORD_HASHERS):
            guardada = make_password("Clave-de-prueba-123!")
            self.assertTrue(guardada.startswith("argon2$"), guardada[:12])
            self.assertTrue(check_password("Clave-de-prueba-123!", guardada))
            self.assertFalse(check_password("otra-clave", guardada))


# ── RNF04 ─────────────────────────────────────────────────────────────────────────────────────────────────────────
@override_settings(
    CACHES=CACHE_LOCAL,
    REST_FRAMEWORK={
        **settings.REST_FRAMEWORK,
        "DEFAULT_THROTTLE_CLASSES": BASE.REST_FRAMEWORK["DEFAULT_THROTTLE_CLASSES"],
        "DEFAULT_THROTTLE_RATES": BASE.REST_FRAMEWORK["DEFAULT_THROTTLE_RATES"],
    },
)
class LimiteDeTasaTests(APITestCase):
    """Con las tasas de config/settings/base.py y una caché real (en las pruebas la caché es DummyCache)."""

    def setUp(self):
        cache.clear()

    def tearDown(self):
        cache.clear()

    def _hasta_429(self, enviar, maximo):
        estados = [enviar(i).status_code for i in range(maximo)]
        return estados.index(429) + 1 if 429 in estados else None, estados

    def test_las_tasas_de_produccion_son_las_que_se_prueban(self):
        tasas = BASE.REST_FRAMEWORK["DEFAULT_THROTTLE_RATES"]
        self.assertEqual(tasas["auth_anon"], "20/minute")
        self.assertEqual(tasas["password_reset"], "3/hour")
        self.assertEqual(tasas["chat"], "10/minute")
        self.assertEqual(tasas["ai"], "20/minute")

    def test_fuerza_bruta_en_el_login_se_corta_en_el_intento_21(self):
        UserFactory(email="victima@demo.test")
        primero, estados = self._hasta_429(lambda i: self.client.post(
            "/api/v1/auth/login/", {"email": "victima@demo.test", "password": f"mala-{i}"}, format="json"), 25)
        self.assertEqual(primero, 21, estados)
        self.assertEqual(set(estados[:20]), {400})
        # Mientras dura la ventana, tampoco entra la clave correcta
        r = self.client.post("/api/v1/auth/login/", {"email": "victima@demo.test", "password": "x"}, format="json")
        self.assertEqual(r.status_code, 429)

    def test_restablecer_la_clave_se_corta_en_la_cuarta_solicitud_por_hora(self):
        primero, estados = self._hasta_429(lambda i: self.client.post(
            "/api/v1/auth/password-reset/", {"email": f"nadie{i}@demo.test"}, format="json"), 6)
        self.assertEqual(primero, 4, estados)

    def test_el_chat_se_corta_por_encima_de_10_mensajes_por_minuto(self):
        # Cuerpo vacío: responde 400 sin llamar a la IA; la limitación se evalúa antes
        primero, estados = self._hasta_429(lambda i: self.client.post("/api/v1/chat/", {}, format="json"), 12)
        self.assertEqual(primero, 11, estados)

    def test_la_busqueda_con_ia_se_corta_por_encima_de_20_por_minuto(self):
        self.client.force_authenticate(user=UserFactory())
        primero, estados = self._hasta_429(lambda i: self.client.post(
            "/api/v1/music-discovery/recommendations/", {}, format="json"), 22)
        self.assertEqual(primero, 21, estados)


# ── RNF03 ─────────────────────────────────────────────────────────────────────────────────────────────────────────
UUID = "00000000-0000-0000-0000-000000000000"
METODOS = ("get", "post", "put", "patch", "delete")

# Rutas que cualquiera puede usar sin cuenta, con su razón. Una ruta pública nueva debe agregarse aquí a propósito.
PUBLICAS = {
    # Cuenta: entrar, registrarse, verificar el correo (el enlace del correo es un GET) y recuperar el acceso
    ("auth/register/", "post"), ("auth/login/", "post"), ("auth/token/refresh/", "post"),
    ("auth/verify-email/", "get"), ("auth/verify-email/", "post"), ("auth/resend-verification/", "post"),
    ("auth/password-reset/", "post"), ("auth/password-reset/confirm/", "post"),
    # Vitrina pública: el visitante ve artistas, obras, subastas, eventos y músicos sin cuenta (solo lectura)
    ("artists/", "get"), ("artists/<slug>/", "get"), ("artists/<slug>/portfolio/", "get"),
    ("artworks/", "get"), ("artworks/<pk>/", "get"), ("artworks/recommendations/", "get"),
    ("artworks/categories/", "get"), ("artworks/categories/<slug>/", "get"),
    ("auctions/", "get"), ("auctions/<pk>/", "get"), ("auctions/<pk>/bids/", "get"),
    ("events/", "get"), ("events/<pk>/", "get"),
    ("musicians/", "get"), ("musicians/<slug>/", "get"), ("musicians/<slug>/works/", "get"),
    ("musicians/<slug>/reviews/", "get"), ("musicians/genres/", "get"), ("musicians/genres/<pk>/", "get"),
    # Las obras musicales del catálogo, de la más reciente a la más antigua: las mismas que ya muestra cada perfil
    # público de músico, solo de músicos activos y sin datos de contacto
    ("musicians/works/catalog/", "get"),
    # Asistente y búsqueda de músicos con IA: también para visitantes, con límite de tasa (RNF04)
    ("chat/", "post"), ("music-discovery/recommendations/", "post"),
    # Prueba piloto guiada: el participante empieza la T1 antes de tener cuenta. Exige el código de ingreso aleatorio
    # que da el observador (vence a las 12 horas), con límite de tasa por IP, y no muestra datos personales
    ("pilot/<join_code>/", "get"), ("pilot/<join_code>/<action>/", "post"),
    # El consentimiento y el cuestionario del piloto (#515) van con el mismo código; el enlace del QR es un token
    # aleatorio de un solo uso que vence a las 12 horas, y el texto de las preguntas no tiene datos de nadie
    ("pilot/<join_code>/consent/", "post"), ("pilot/<join_code>/answers/", "post"),
    ("pilot/link/<token>/", "post"), ("pilot/questionnaire/", "get"),
    # Las opciones de los filtros de los directorios (V-0034): solo valores de perfiles públicos o activos
    ("artists/filter-options/", "get"), ("musicians/filter-options/", "get"),
    # Departamentos y municipios del DANE para los selectores de dirección (V-0037): datos abiertos, de nadie
    ("shipping/divipola/", "get"),
    # Las versiones vigentes de los Términos y la privacidad y la comisión de hoy (V-0037, G): lo que dice la página
    # pública de los Términos
    ("legal/", "get"),
}


def _rutas():
    """(plantilla, url concreta, vista) de cada ruta DRF bajo api/v1/, sin las variantes con sufijo de formato."""
    def recorrer(patrones, prefijo):
        for p in patrones:
            texto = prefijo + str(p.pattern).lstrip("^").rstrip("$")
            if isinstance(p, URLResolver):
                yield from recorrer(p.url_patterns, texto)
            elif isinstance(p, URLPattern):
                yield texto, p.callback

    vistas = []
    for texto, vista in recorrer(get_resolver().url_patterns, ""):
        limpio = texto.replace("\\.", ".")
        if not limpio.startswith("api/v1/") or "format" in limpio or not getattr(vista, "cls", None):
            continue
        if not issubclass(vista.cls, APIView):
            continue
        # Plantilla legible: «artists/<slug>/» tanto para path() como para las rutas del router
        plantilla = re.sub(r"\(\?P<(\w+)>[^)]*\)", r"<\1>", limpio[len("api/v1/"):])
        plantilla = re.sub(r"<\w+:(\w+)>", r"<\1>", plantilla)
        url = re.sub(r"<(?:pk|id|\w+_id)>", UUID, plantilla)
        url = re.sub(r"<\w+>", "x", url)
        vistas.append((plantilla, "/api/v1/" + url, vista))
    return vistas


def _metodos(vista):
    acciones = getattr(vista, "actions", None)
    if acciones:
        return sorted(set(acciones) & set(METODOS))
    return sorted(m for m in METODOS if hasattr(vista.cls, m))


class AuditoriaDeAccesoTests(APITestCase):
    maxDiff = None

    def test_la_auditoria_encuentra_todas_las_rutas(self):
        # Si el recorrido dejara de ver rutas (por ejemplo, por un cambio de router), la auditoría no auditaría nada
        self.assertGreaterEqual(len(_rutas()), 70)

    def test_sin_token_solo_responden_las_rutas_publicas_de_la_lista(self):
        publicas, revisadas = set(), 0
        for plantilla, url, vista in _rutas():
            for metodo in _metodos(vista):
                revisadas += 1
                r = getattr(self.client, metodo)(url, {}, format="json")
                if r.status_code != 401:
                    publicas.add((plantilla, metodo, r.status_code))
        sin_lista = sorted((p, m, s) for p, m, s in publicas if (p, m) not in PUBLICAS)
        self.assertEqual(sin_lista, [], "rutas que responden sin token y no están en la lista blanca")
        print(f"\nRNF03: {revisadas} combinaciones de ruta y método auditadas; {len(publicas)} públicas")

    def test_las_rutas_de_administracion_rechazan_a_quien_no_es_administrador(self):
        self.client.force_authenticate(user=UserFactory())
        revisadas = 0
        for plantilla, url, vista in _rutas():
            if not plantilla.startswith("admin/"):
                continue
            for metodo in _metodos(vista):
                revisadas += 1
                r = getattr(self.client, metodo)(url, {}, format="json")
                self.assertEqual(r.status_code, 403, f"{metodo.upper()} {url}")
        self.assertGreaterEqual(revisadas, 8)

