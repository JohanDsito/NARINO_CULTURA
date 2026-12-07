"""Redis real (S8 de la revisión del 7-dic): lo que en `test apps` corre en memoria, aquí pasa por Redis como en
producción. Una tarea viaja por el broker y la corre un worker de Celery; las tareas de Beat existen, y una puja llega a
quien mira la subasta por la capa de canales de channels-redis."""

import time
from datetime import timedelta

from asgiref.sync import async_to_sync
from celery.contrib.testing.worker import start_worker
from channels.layers import get_channel_layer
from django.conf import settings
from django.test import TransactionTestCase
from django.utils import timezone

from apps.events.models import EventRegistration
from apps.events.tasks import send_event_reminders
from config.celery import app
from services.auction_service import AuctionService
from tests.factories import EventFactory, UserFactory


class CeleryConRedisTests(TransactionTestCase):
    def test_una_tarea_viaja_por_el_broker_y_la_corre_un_worker(self):
        self.assertTrue(settings.CELERY_BROKER_URL.startswith("redis://"))
        self.assertFalse(app.conf.task_always_eager)
        evento = EventFactory(start_date=timezone.now() + timedelta(hours=3))
        inscripcion = EventRegistration.objects.create(event=evento, user=UserFactory())
        with start_worker(app, perform_ping_check=False, shutdown_timeout=30):
            send_event_reminders.delay()
            limite = time.monotonic() + 30
            while inscripcion.reminder_sent_at is None and time.monotonic() < limite:
                time.sleep(0.3)
                inscripcion.refresh_from_db()
        # La corrió el worker, no la llamada: el recordatorio quedó enviado en la base
        self.assertIsNotNone(inscripcion.reminder_sent_at)

    def test_cada_tarea_de_beat_existe_en_el_worker(self):
        app.loader.import_default_modules()
        programadas = {entrada["task"] for entrada in settings.CELERY_BEAT_SCHEDULE.values()}
        self.assertTrue(programadas)
        self.assertEqual(programadas - set(app.tasks), set())


class CanalesConRedisTests(TransactionTestCase):
    def test_una_puja_llega_a_quien_mira_la_subasta(self):
        capa = get_channel_layer()
        self.assertEqual(type(capa).__name__, "RedisChannelLayer")

        async def mirar_y_recibir():
            canal = await capa.new_channel()
            await capa.group_add("auction_prueba", canal)
            # El mismo envío que hace el servicio después de guardar una puja
            await capa.group_send("auction_prueba", {"type": "auction_event", "payload": {"amount": "1"}})
            return await capa.receive(canal)

        self.assertEqual(async_to_sync(mirar_y_recibir)()["payload"], {"amount": "1"})
        # Y por el camino del servicio, que es síncrono
        async def suscribir():
            canal = await capa.new_channel()
            await capa.group_add("auction_servicio", canal)
            return canal

        canal = async_to_sync(suscribir)()
        AuctionService._broadcast(auction_id="servicio", payload={"type": "bid_placed", "amount": "120000"})
        mensaje = async_to_sync(capa.receive)(canal)
        self.assertEqual(mensaje, {"type": "auction_event", "payload": {"type": "bid_placed", "amount": "120000"}})
