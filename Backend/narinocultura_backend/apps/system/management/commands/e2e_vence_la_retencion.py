"""
Escenario de las pruebas end-to-end de las liquidaciones (V-0037): termina la retención del pago de una orden ya
entregada, sin esperar los días hábiles.

Hace lo que en producción hace el tiempo: la fecha en que se libera el pago de cada liquidación RETENIDA de la orden
(la que se fijó al entregar) pasa a ser hoy, y corre la misma tarea programada que la libera
(`close_shipments_and_release_payouts`). Una liquidación sin entrega no tiene fecha y no cambia.

Como seed_demo, solo corre con config.settings.e2e o config.settings.development, nunca en Railway. Imprime un JSON
con cuántas liquidaciones de la orden quedaron por pagar.

Uso: DJANGO_SETTINGS_MODULE=config.settings.e2e python manage.py e2e_vence_la_retencion --orden <id>
"""
import json

from django.core.management.base import BaseCommand
from django.utils import timezone

from apps.payments.models import Payout
from apps.shipping.tasks import close_shipments_and_release_payouts
from apps.system.management.commands.seed_demo import exigir_ambiente_de_pruebas


class Command(BaseCommand):
    help = "Pruebas e2e: termina la retención del pago de una orden entregada (V-0037)."

    def add_arguments(self, parser):
        parser.add_argument("--orden", required=True, help="Id de la orden entregada.")

    def handle(self, *args, **options):
        exigir_ambiente_de_pruebas("e2e_vence_la_retencion")
        retenidas = Payout.objects.filter(order_id=options["orden"], status=Payout.Status.RETENIDA)
        retenidas.exclude(release_at=None).update(release_at=timezone.localdate())
        close_shipments_and_release_payouts.apply()
        por_pagar = Payout.objects.filter(order_id=options["orden"], status=Payout.Status.PENDIENTE).count()
        self.stdout.write(json.dumps({"por_pagar": por_pagar}))
