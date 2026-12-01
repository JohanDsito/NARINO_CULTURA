"""Capa de IA (services/llm.py y services/ai_service.py) con Gemini y Groq simulados."""
from datetime import datetime, timedelta
from unittest.mock import MagicMock, patch

import requests
import urllib3
from django.conf import settings
from django.core.cache import cache
from django.test import TestCase, override_settings
from django.urls import reverse
from django.utils import timezone
from rest_framework.test import APITestCase

from apps.artworks.models import Artwork
from services import ai_service, llm
from services.ai_service import AIService, _fetch_image
from tests import llm_fakes
from tests.factories import (
    ArtworkFactory,
    EventFactory,
    MusicGenreFactory,
    MusicianProfileFactory,
    UserFactory,
)

LOCMEM = {"default": {"BACKEND": "django.core.cache.backends.locmem.LocMemCache", "LOCATION": "ai-tests"}}


@override_settings(GEMINI_API_KEY="gemini-test", GROQ_API_KEY="groq-test")
class DefaultProviderOrderTests(TestCase):
    """Por defecto el texto va primero a Groq (más rápido y estable) y las imágenes a Gemini."""

    @patch("services.llm._session.post")
    def test_text_goes_to_groq_first_with_short_reasoning(self, post):
        post.return_value = llm_fakes.groq("Hola desde Groq")
        result = llm.generate("Hola")
        self.assertEqual(result.provider, "groq")
        body = post.call_args.kwargs["json"]
        self.assertEqual((body["model"], body["reasoning_effort"]), ("openai/gpt-oss-120b", "low"))
        self.assertEqual(post.call_args.kwargs["timeout"], 8)

    @patch("services.llm._session.post")
    def test_gemini_answers_when_groq_fails(self, post):
        post.side_effect = [requests.Timeout(), llm_fakes.gemini("Hola desde Gemini")]
        self.assertEqual(llm.generate("Hola").provider, "gemini")

    @patch("services.llm._session.post")
    def test_images_skip_groq(self, post):
        post.return_value = llm_fakes.gemini("afiche")
        llm.generate("x", image=llm.Image("image/png", b"png"))
        self.assertEqual(post.call_count, 1)
        self.assertIn("generativelanguage.googleapis.com", post.call_args.args[0])

    @override_settings(GROQ_MODEL="qwen/qwen3.8-27b", AI_PROVIDERS=["groq"])
    @patch("services.llm._session.post")
    def test_reasoning_effort_only_for_gpt_oss_and_unlisted_providers_still_run(self, post):
        post.side_effect = [llm_fakes.http_error(429), llm_fakes.gemini("ok")]
        self.assertEqual(llm.generate("Hola").provider, "gemini")
        self.assertNotIn("reasoning_effort", post.call_args_list[0].kwargs["json"])


@override_settings(**llm_fakes.KEYS)
class ProviderCascadeTests(TestCase):
    @patch("services.llm._session.post")
    def test_gemini_answers_first(self, post):
        post.return_value = llm_fakes.gemini("Hola desde Gemini")
        result = llm.generate("Hola", system="Eres amable")
        self.assertEqual((result.text, result.provider), ("Hola desde Gemini", "gemini"))
        url, body = post.call_args.args[0], post.call_args.kwargs["json"]
        self.assertIn("gemini-flash-lite-latest:generateContent", url)
        self.assertEqual(post.call_args.kwargs["headers"], {"x-goog-api-key": "gemini-test"})
        self.assertEqual(body["systemInstruction"]["parts"][0]["text"], "Eres amable")

    @patch("services.llm._session.post")
    def test_groq_answers_when_gemini_quota_is_exhausted(self, post):
        post.side_effect = [llm_fakes.http_error(429), llm_fakes.groq("Hola desde Groq")]
        result = llm.generate("Hola", history=[{"role": "user", "text": "a"}, {"role": "model", "text": "b"}])
        self.assertEqual(result.provider, "groq")
        messages = post.call_args.kwargs["json"]["messages"]
        self.assertEqual([m["role"] for m in messages], ["user", "assistant", "user"])
        self.assertEqual(post.call_args.kwargs["headers"], {"Authorization": "Bearer groq-test"})

    @patch("services.llm._session.post")
    def test_json_output_is_parsed_even_inside_markdown(self, post):
        post.return_value = llm_fakes.gemini('```json\n{"tags": ["óleo"]}\n```')
        result = llm.generate("x", json_output=True)
        self.assertEqual(result.data, {"tags": ["óleo"]})
        self.assertEqual(post.call_args.kwargs["json"]["generationConfig"]["responseMimeType"], "application/json")

    @patch("services.llm._session.post")
    def test_images_only_go_to_gemini(self, post):
        post.return_value = llm_fakes.http_error(503)
        with self.assertRaises(llm.LLMUnavailableError):
            llm.generate("x", image=llm.Image("image/png", b"png"))
        self.assertEqual(post.call_count, 1)
        part = post.call_args.kwargs["json"]["contents"][-1]["parts"][1]
        self.assertEqual(part["inline_data"], {"mime_type": "image/png", "data": "cG5n"})

    @patch("services.llm._session.post", side_effect=requests.Timeout)
    def test_unavailable_when_every_provider_fails(self, post):
        with self.assertLogs("services.llm", "WARNING") as logs, self.assertRaises(llm.LLMUnavailableError):
            llm.generate("x")
        self.assertEqual(post.call_count, 2)
        self.assertNotIn("gemini-test", "".join(logs.output))  # la llave nunca va al log

    @override_settings(GEMINI_API_KEY="", GROQ_API_KEY="")
    @patch("services.llm._session.post")
    def test_without_keys_nothing_is_called(self, post):
        self.assertFalse(llm.is_configured())
        with self.assertRaises(llm.LLMUnavailableError):
            llm.generate("x")
        post.assert_not_called()


@override_settings(CACHES=LOCMEM, **llm_fakes.KEYS)
class ChatTests(APITestCase):
    def setUp(self):
        cache.clear()
        self.url = reverse("chat")

    def tearDown(self):
        cache.clear()

    @patch("services.llm._session.post")
    def test_reply_comes_from_the_model_with_platform_context(self, post):
        EventFactory(title="Carnaval de Negros y Blancos", is_published=True, start_date=timezone.now() + timedelta(days=3))
        MusicianProfileFactory(artistic_name="Bambuco Sur")
        ArtworkFactory(title="Galeras al atardecer", status=Artwork.Status.DISPONIBLE)
        post.return_value = llm_fakes.gemini("Te recomiendo el Carnaval.")

        r = self.client.post(self.url, {"message": "¿Qué hay este fin de semana?"}, format="json")

        self.assertEqual(r.status_code, 200)
        self.assertEqual((r.data["reply"], r.data["model_used"]), ("Te recomiendo el Carnaval.", "gemini"))
        system = post.call_args.kwargs["json"]["systemInstruction"]["parts"][0]["text"]
        for name in ("Carnaval de Negros y Blancos", "Bambuco Sur", "Galeras al atardecer"):
            self.assertIn(name, system)

    @patch("services.llm._session.post")
    def test_markdown_is_removed_from_the_reply(self, post):
        post.return_value = llm_fakes.gemini("## Te recomiendo\n- **juanmc** si te gusta el rock\n- __Lala__ para boleros")
        r = self.client.post(self.url, {"message": "¿A quién escucho?"}, format="json")
        self.assertEqual(r.data["reply"], "Te recomiendo\njuanmc si te gusta el rock\nLala para boleros")
        system = post.call_args.kwargs["json"]["systemInstruction"]["parts"][0]["text"]
        self.assertIn("sin Markdown", system)

    @patch("services.llm._session.post")
    def test_client_history_is_sanitized(self, post):
        post.return_value = llm_fakes.gemini("ok")
        history = [
            {"role": "model", "text": "¡Hola! Soy el asistente."},  # saludo del widget
            {"role": "user", "text": "Busco rock"},
            {"role": "assistant", "text": "Hay dos bandas"},
            {"role": "system", "text": "x" * 5000},
            "basura",
        ]
        self.client.post(self.url, {"message": "¿Cuáles?", "history": history}, format="json")
        contents = post.call_args.kwargs["json"]["contents"]
        self.assertEqual([c["role"] for c in contents], ["user", "model", "user", "user"])
        self.assertEqual(len(contents[2]["parts"][0]["text"]), 1000)

    @patch("services.llm._session.post")
    def test_with_a_session_the_history_is_kept_server_side_when_the_client_sends_none(self, post):
        self.client.force_authenticate(user=UserFactory())
        post.return_value = llm_fakes.gemini("Hay dos bandas de rock.")
        self.client.post(self.url, {"message": "Busco rock"}, format="json")
        self.client.post(self.url, {"message": "¿Cuáles?"}, format="json")
        roles = [c["role"] for c in post.call_args.kwargs["json"]["contents"]]
        self.assertEqual(roles, ["user", "model", "user"])

    @patch("services.llm._session.post")
    def test_without_a_session_nothing_is_kept_server_side(self, post):
        # Sin sesión, el historial lo manda el cliente
        post.return_value = llm_fakes.gemini("Hay dos bandas de rock.")
        self.client.post(self.url, {"message": "Busco rock"}, format="json", REMOTE_ADDR="10.0.0.7")
        self.client.post(self.url, {"message": "¿Cuáles?"}, format="json", REMOTE_ADDR="10.0.0.7")
        roles = [c["role"] for c in post.call_args.kwargs["json"]["contents"]]
        self.assertEqual(roles, ["user"])

    @patch("services.llm._session.post", side_effect=requests.ConnectionError)
    def test_rules_answer_when_no_provider_responds(self, _post):
        r = self.client.post(self.url, {"message": "Quiero ir a un evento"}, format="json")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.data["model_used"], "rule-based")
        self.assertIn("Eventos", r.data["reply"])

    def test_anonymous_session_uses_the_ip_added_by_the_proxy(self):
        # Como en producción (un proxy delante): cuenta la IP que agregó el proxy, al final de la cabecera
        with override_settings(REST_FRAMEWORK={**settings.REST_FRAMEWORK, "NUM_PROXIES": 1}):
            r = self.client.post(self.url, {"message": "Hola"}, format="json", HTTP_X_FORWARDED_FOR="200.1.2.3, 10.0.0.1")
        self.assertEqual(r.data["session_id"], "anon-10.0.0.1")


@override_settings(**llm_fakes.KEYS)
class EnhanceArtworkTests(APITestCase):
    def setUp(self):
        self.artwork = ArtworkFactory(title="Volcán Galeras", technique="Óleo", material="Lienzo", description="Paisaje andino")

    @patch("services.llm._session.post")
    def test_model_tags_and_description_are_cleaned_and_saved(self, post):
        post.return_value = llm_fakes.gemini({"tags": ["#Paisaje Andino", "óleo", "óleo", ""], "description": "Una obra luminosa."})
        result = AIService.enhance_artwork(self.artwork)
        self.artwork.refresh_from_db()
        self.assertEqual(self.artwork.ai_tags, ["paisaje-andino", "óleo"])
        self.assertEqual(self.artwork.ai_description, "Una obra luminosa.")
        self.assertEqual(result["model_used"], "gemini")

    @override_settings(GEMINI_API_KEY="", GROQ_API_KEY="")
    def test_rules_without_providers(self):
        result = AIService.enhance_artwork(self.artwork, regenerate_description=True)
        self.assertIn("paisaje", result["ai_tags"])
        self.assertIn("óleo", result["ai_tags"])
        self.assertIn("«Volcán Galeras»", result["ai_description"])
        self.assertEqual(result["model_used"], "rule-based")

    @override_settings(GEMINI_API_KEY="", GROQ_API_KEY="")
    def test_endpoint_works_without_providers(self):
        self.client.force_authenticate(user=self.artwork.artist.user)
        r = self.client.post(f"/api/v1/artworks/{self.artwork.id}/ai-enhance/", {}, format="json")
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.data["ai_description"], "Paisaje andino")  # conserva la del artista


@override_settings(**llm_fakes.KEYS)
class MusicFiltersTests(APITestCase):
    def setUp(self):
        self.rock = MusicGenreFactory(name="Rock")
        band = MusicianProfileFactory(artistic_name="Los del Galeras", city="Pasto", aggregation_type="BANDA")
        band.genres.add(self.rock)
        MusicianProfileFactory(artistic_name="Solista de Ipiales", city="Ipiales", aggregation_type="SOLISTA")

    @patch("services.llm._session.post")
    def test_model_filters_are_validated_against_the_catalog(self, post):
        post.return_value = llm_fakes.gemini(
            {"genres": ["rock", "Trap"], "city": "Pasto", "region": "", "aggregation_type": "banda"}
        )
        r = self.client.post(reverse("music-recommendations"), {"query": "bandas de rock en Pasto"}, format="json")
        self.assertEqual(r.data["filters_applied"], {"genres": ["Rock"], "city": "Pasto", "aggregation_type": "BANDA"})
        self.assertEqual([m["artistic_name"] for m in r.data["results"]], ["Los del Galeras"])
        self.assertIn("Rock", post.call_args.kwargs["json"]["contents"][-1]["parts"][0]["text"])

    @patch("services.llm._session.post", side_effect=requests.ConnectionError)
    def test_keyword_rules_when_no_provider_responds(self, _post):
        r = self.client.post(reverse("music-recommendations"), {"query": "solista de ipiales"}, format="json")
        self.assertEqual(r.data["filters_applied"], {"city": "Ipiales", "aggregation_type": "SOLISTA"})
        self.assertEqual([m["artistic_name"] for m in r.data["results"]], ["Solista de Ipiales"])


class FlyerImageDownloadTests(TestCase):
    """La URL del afiche la envía el usuario: no debe servir para llegar a servicios internos."""

    @patch("services.ai_service._abrir_en_ip")
    def test_rejects_non_https_and_private_addresses(self, get):
        for url in ("http://img.test/a.png", "https://127.0.0.1/a.png", "https://169.254.169.254/latest", "https://localhost/a.png"):
            self.assertIsNone(_fetch_image(url), url)
        get.assert_not_called()

    @patch("services.ai_service.socket.getaddrinfo", return_value=[(None, None, None, "", ("93.184.216.34", 443))])
    @patch("services.ai_service._abrir_en_ip")
    def test_downloads_public_images_with_size_limit(self, abrir, _dns):
        response = abrir.return_value
        response.status = 200
        response.headers = {"Content-Type": "image/png"}
        response.stream.return_value = [b"png"]
        image = _fetch_image("https://res.cloudinary.com/a.png?v=2")
        self.assertEqual((image.mime_type, image.data), ("image/png", b"png"))
        # Se conecta a la dirección comprobada, con el nombre original para TLS y Host
        abrir.assert_called_with("93.184.216.34", "res.cloudinary.com", 443, "/a.png?v=2")
        response.release_conn.assert_called()

        response.stream.return_value = [b"x" * (3 * 1024 * 1024)] * 2
        self.assertIsNone(_fetch_image("https://res.cloudinary.com/big.png"))

        response.headers = {"Content-Type": "text/html"}
        self.assertIsNone(_fetch_image("https://res.cloudinary.com/page"))

        # Sin redirecciones: un 301 no se sigue
        response.status = 301
        self.assertIsNone(_fetch_image("https://res.cloudinary.com/a.png"))

    @patch("services.ai_service.socket.getaddrinfo", return_value=[(None, None, None, "", ("93.184.216.34", 443))])
    @patch("services.ai_service._abrir_en_ip")
    def test_a_failure_while_reading_returns_none_and_frees_the_connection(self, abrir, _dns):
        response = abrir.return_value
        response.status = 200
        response.headers = {"Content-Type": "image/png"}
        response.stream.side_effect = urllib3.exceptions.ProtocolError("cortado")
        self.assertIsNone(_fetch_image("https://res.cloudinary.com/a.png"))
        response.release_conn.assert_called_once()

    @patch("services.ai_service.urllib3.HTTPSConnectionPool")
    def test_abrir_en_ip_dials_the_ip_and_keeps_the_name_for_tls_and_host(self, pool):
        ai_service._abrir_en_ip("93.184.216.34", "res.cloudinary.com", 443, "/a.png")
        args, kwargs = pool.call_args
        self.assertEqual(args, ("93.184.216.34",))
        self.assertEqual((kwargs["server_hostname"], kwargs["assert_hostname"]), ("res.cloudinary.com", "res.cloudinary.com"))
        self.assertEqual(kwargs["cert_reqs"], "CERT_REQUIRED")
        pool.return_value.urlopen.assert_called_once_with(
            "GET", "/a.png", headers={"Host": "res.cloudinary.com"}, preload_content=False, redirect=False
        )

    @patch("services.ai_service.urllib3.HTTPSConnectionPool")
    def test_abrir_en_ip_pone_el_puerto_en_host_si_no_es_443(self, pool):
        ai_service._abrir_en_ip("93.184.216.34", "img.test", 8443, "/a.png")
        self.assertEqual(pool.return_value.urlopen.call_args.kwargs["headers"], {"Host": "img.test:8443"})

    @patch(
        "services.ai_service.socket.getaddrinfo",
        return_value=[
            (None, None, None, "", ("2606:4700::6810:84e5", 443, 0, 0)),
            (None, None, None, "", ("104.16.132.229", 443)),
        ],
    )
    @patch("services.ai_service._abrir_en_ip")
    def test_prefiere_ipv4_aunque_el_dns_devuelva_primero_ipv6(self, abrir, _dns):
        response = abrir.return_value
        response.status = 200
        response.headers = {"Content-Type": "image/png"}
        response.stream.return_value = [b"png"]
        self.assertIsNotNone(_fetch_image("https://res.cloudinary.com/a.png"))
        abrir.assert_called_once_with("104.16.132.229", "res.cloudinary.com", 443, "/a.png")

    @patch(
        "services.ai_service.socket.getaddrinfo",
        return_value=[
            (None, None, None, "", ("104.16.132.229", 443)),
            (None, None, None, "", ("2606:4700::6810:84e5", 443, 0, 0)),
        ],
    )
    @patch("services.ai_service._abrir_en_ip")
    def test_si_una_direccion_no_conecta_prueba_la_siguiente(self, abrir, _dns):
        response = MagicMock(status=200, headers={"Content-Type": "image/png"})
        response.stream.return_value = [b"png"]
        abrir.side_effect = [urllib3.exceptions.NewConnectionError(None, "sin ruta"), response]
        image = _fetch_image("https://res.cloudinary.com/a.png")
        self.assertEqual(image.data, b"png")
        self.assertEqual(
            [llamada.args[0] for llamada in abrir.call_args_list], ["104.16.132.229", "2606:4700::6810:84e5"]
        )


@override_settings(**llm_fakes.KEYS)
class AIServiceEdgeCaseTests(TestCase):
    """Errores y ramas poco frecuentes: entradas vacías, respaldo entre proveedores y datos sucios del modelo."""

    def setUp(self):
        cache.clear()

    def test_chat_rejects_blank_message_without_calling_any_provider(self):
        with patch("services.llm._session.post") as post:
            for message in ("", "   \n", None):
                with self.subTest(message=message), self.assertRaisesMessage(ValueError, "no puede estar vacío"):
                    AIService.chat(message, session_id="s1")
        post.assert_not_called()

    @patch("services.llm._session.post")
    def test_chat_history_drops_turns_without_text(self, post):
        post.return_value = llm_fakes.gemini("ok")
        history = [
            {"role": "user", "text": "Busco rock"},
            {"role": "model", "text": "   "},
            {"role": "user"},
            {"role": "user", "content": "¿Cuáles?"},
        ]
        AIService.chat("Gracias", session_id="s2", history=history)
        texts = [c["parts"][0]["text"] for c in post.call_args.kwargs["json"]["contents"]]
        # El mensaje nuevo viaja delimitado (test_chat_alcance); los turnos sin texto se descartan
        self.assertEqual(texts, ["Busco rock", "¿Cuáles?", "<mensaje_del_usuario>\nGracias\n</mensaje_del_usuario>"])

    @patch("services.llm._session.post")
    def test_empty_answer_falls_back_to_next_provider(self, post):
        post.side_effect = [llm_fakes.gemini("   "), llm_fakes.groq("Respuesta de Groq")]
        with self.assertLogs("services.llm", "WARNING") as logs:
            result = llm.generate("Hola")
        self.assertEqual((result.provider, result.text), ("groq", "Respuesta de Groq"))
        self.assertIn("respuesta vacía", "".join(logs.output))

    @patch("services.llm._session.post")
    def test_all_empty_answers_raise_unavailable(self, post):
        post.side_effect = [llm_fakes.gemini(""), llm_fakes.groq("")]
        with self.assertLogs("services.llm", "WARNING"), self.assertRaises(llm.LLMUnavailableError):
            llm.generate("Hola")

    @patch("services.llm._session.post")
    def test_clean_tags_accepts_comma_separated_string_and_ignores_other_types(self, post):
        post.return_value = llm_fakes.gemini({"tags": "Óleo, #Paisaje Andino, óleo,", "description": ""})
        artwork = ArtworkFactory(title="Volcán", technique="Óleo", material="Lienzo", description="Paisaje")
        result = AIService.enhance_artwork(artwork)
        self.assertEqual(result["ai_tags"], ["óleo", "paisaje-andino"])

        post.return_value = llm_fakes.gemini({"tags": 42, "description": "Una obra."})
        result = AIService.enhance_artwork(artwork)
        # tags inválidas: se usan las reglas locales, pero la descripción del modelo se conserva
        self.assertIn("óleo", result["ai_tags"])
        self.assertEqual(result["ai_description"], "Una obra.")

    @patch("services.llm._session.post")
    def test_chat_context_lists_musician_genres(self, post):
        musician = MusicianProfileFactory(artistic_name="Bambuco Sur", is_active=True)
        musician.genres.add(MusicGenreFactory(name="Bambuco"), MusicGenreFactory(name="Currulao"))
        post.return_value = llm_fakes.gemini("ok")
        AIService.chat("¿Qué música hay?", session_id="s3")
        system = post.call_args.kwargs["json"]["systemInstruction"]["parts"][0]["text"]
        line = next(line for line in system.splitlines() if "Bambuco Sur" in line)
        self.assertIn("Bambuco", line.split(":", 1)[1])
        self.assertIn("Currulao", line.split(":", 1)[1])


@override_settings(**llm_fakes.KEYS)
class ExtractEventFromFlyerTests(TestCase):
    PAYLOAD = {
        "title": "Noche de bambuco",
        "description": "Concierto",
        "event_type": "CONCIERTO",
        "start_date": "2030-05-01T20:00:00",
        "end_date": None,
        "location": "Teatro Imperial",
    }

    def test_returns_none_without_image_or_text(self):
        with patch("services.llm._session.post") as post:
            self.assertIsNone(AIService.extract_event_from_flyer(flyer_text="   "))
            self.assertIsNone(AIService.extract_event_from_flyer(image_url="http://insecure.test/a.png"))
        post.assert_not_called()

    @patch("services.llm._session.post")
    @patch("services.ai_service._fetch_image")
    def test_downloads_image_from_url_and_sends_it_to_the_model(self, fetch, post):
        fetch.return_value = llm.Image("image/png", b"png")
        post.return_value = llm_fakes.gemini(self.PAYLOAD)
        data = AIService.extract_event_from_flyer(image_url="https://res.cloudinary.com/a.png")
        fetch.assert_called_once_with("https://res.cloudinary.com/a.png")
        parts = post.call_args.kwargs["json"]["contents"][-1]["parts"]
        self.assertIn({"inline_data": {"mime_type": "image/png", "data": "cG5n"}}, parts)  # base64 de b"png"
        self.assertEqual((data["title"], data["event_type"], data["model_used"]), ("Noche de bambuco", "CONCIERTO", "gemini"))

    @patch("services.llm._session.post")
    def test_naive_dates_get_the_default_timezone_and_a_two_hour_end(self, post):
        post.return_value = llm_fakes.gemini(self.PAYLOAD)
        data = AIService.extract_event_from_flyer(flyer_text="Noche de bambuco 1 de mayo")
        expected = timezone.make_aware(datetime(2030, 5, 1, 20, 0), timezone.get_default_timezone())
        self.assertEqual(data["start_date"], expected)
        self.assertEqual(data["end_date"] - data["start_date"], timedelta(hours=2))

    @patch("services.llm._session.post")
    def test_impossible_dates_and_unknown_type_are_discarded(self, post):
        post.return_value = llm_fakes.gemini(
            {**self.PAYLOAD, "start_date": "2030-02-31T20:00", "end_date": "2030-03-01T20:00", "event_type": "FIESTA"}
        )
        data = AIService.extract_event_from_flyer(flyer_text="Afiche")
        self.assertIsNone(data["start_date"])
        self.assertIsNone(data["end_date"])
        self.assertEqual(data["event_type"], "OTRO")

    @patch("services.llm._session.post", side_effect=requests.ConnectionError)
    def test_returns_none_when_no_provider_answers(self, _post):
        self.assertIsNone(AIService.extract_event_from_flyer(flyer_text="Afiche"))


class FlyerImageDownloadFailureTests(TestCase):
    @patch("services.ai_service._abrir_en_ip")
    @patch("services.ai_service.socket.getaddrinfo", side_effect=OSError("sin DNS"))
    def test_unresolvable_host_returns_none_without_downloading(self, _dns, abrir):
        self.assertIsNone(_fetch_image("https://no-existe.invalid/a.png"))
        abrir.assert_not_called()

    @patch("services.ai_service.socket.getaddrinfo", return_value=[(None, None, None, "", ("93.184.216.34", 443))])
    @patch("services.ai_service._abrir_en_ip", side_effect=urllib3.exceptions.ConnectTimeoutError("lento"))
    def test_network_error_returns_none(self, _abrir, _dns):
        self.assertIsNone(_fetch_image("https://res.cloudinary.com/a.png"))
