"""
Escenario de las pruebas end-to-end del pago de subastas (#508): el ganador no paga y la obra se le ofrece a
quien hizo la segunda mejor puja.

Hace lo que en producción hace el tiempo, por los mismos caminos del código: crea una subasta con las pujas de
dos cuentas nuevas (`place_bid`), la deja terminar y la cierra con la tarea programada, y vence el plazo de
pago del ganador con la tarea `expire_unpaid_auction_orders`. Las cuentas son nuevas en cada corrida, para que
repetir la prueba no bloquee las pujas de nadie.

Con `--sin-vencer` se detiene después del cierre: el ganador tiene su orden pendiente y dentro del plazo (la
prueba del pago rechazado que se reintenta, revisión de #511).

Como seed_demo, solo corre con config.settings.e2e o config.settings.development, nunca en Railway. Imprime
un JSON con los correos, la obra y la orden por pagar: la ofrecida al segundo o, con `--sin-vencer`, la del ganador.

Uso: DJANGO_SETTINGS_MODULE=config.settings.e2e python manage.py e2e_subasta_sin_pagar --clave <clave> [--sin-vencer]
"""
import json
from datetime import timedelta
from decimal import Decimal
from uuid import uuid4

from django.core.management.base import BaseCommand
from django.utils import timezone

from apps.artists.models import ArtistProfile
from apps.artworks.models import Artwork, Category
from apps.auctions.models import Auction
from apps.auctions.tasks import close_expired_auctions, expire_unpaid_auction_orders
from apps.marketplace.models import Order
from apps.shipping.models import ShippingSettings
from apps.system.management.commands.seed_demo import exigir_ambiente_de_pruebas
from apps.users.models import User
from services import aceptacion_legal
from services.auction_service import AuctionService

PUJA_SEGUNDA = Decimal("150000")
PUJA_GANADORA = Decimal("200000")


class Command(BaseCommand):
    help = "Pruebas e2e: subasta cuyo ganador no paga, con la obra ofrecida al segundo postor (#508)."

    def add_arguments(self, parser):
        parser.add_argument("--clave", required=True, help="Contraseña de las cuentas nuevas.")
        parser.add_argument(
            "--sin-vencer", action="store_true", help="Detenerse tras el cierre, con la orden del ganador pendiente."
        )

    def handle(self, *args, **options):
        exigir_ambiente_de_pruebas("e2e_subasta_sin_pagar")
        sufijo = uuid4().hex[:8]
        clave = options["clave"]
        artista = self._usuario(f"e2e-artista-{sufijo}@e2e.test", "Artista", User.Role.ARTISTA, clave)
        ganador = self._usuario(f"e2e-ganador-{sufijo}@e2e.test", "Ganador", User.Role.COMPRADOR, clave)
        segundo = self._usuario(f"e2e-segundo-{sufijo}@e2e.test", "Segundo", User.Role.COMPRADOR, clave)

        perfil = ArtistProfile.objects.create(
            user=artista,
            slug=f"e2e-subasta-{sufijo}",
            artistic_name=f"Artista {sufijo}",
            discipline="Pintor",
            city="Pasto",
            is_public=True,
        )
        # V-0037: el comprador elige la entrega antes de pagar; la artista deja recogerla en su taller
        ShippingSettings.objects.create(
            artist=perfil,
            origin_municipality="52001",
            pickup=True,
            pickup_address="Taller de la prueba, Pasto",
        )
        categoria, _ = Category.objects.get_or_create(slug="pintura", defaults={"name": "Pintura"})
        obra = Artwork.objects.create(
            artist=perfil,
            title=f"Obra sin pagar {sufijo}",
            price=PUJA_GANADORA,
            status=Artwork.Status.EN_SUBASTA,
            category=categoria,
            description="Obra de las pruebas e2e del pago de subastas.",
        )
        ahora = timezone.now()
        subasta = Auction.objects.create(
            artwork=obra,
            seller=artista,
            base_price=Decimal("100000"),
            current_price=Decimal("100000"),
            status=Auction.Status.ACTIVA,
            starts_at=ahora - timedelta(hours=1),
            ends_at=ahora + timedelta(hours=1),
        )
        AuctionService.place_bid(auction=subasta, bidder=segundo, amount=PUJA_SEGUNDA)
        AuctionService.place_bid(auction=subasta, bidder=ganador, amount=PUJA_GANADORA)

        # Termina la subasta y la cierra la tarea programada: el ganador recibe su orden con 48 horas para pagar
        Auction.objects.filter(id=subasta.id).update(ends_at=timezone.now() - timedelta(seconds=1))
        close_expired_auctions.apply()
        subasta.refresh_from_db()
        orden = subasta.payment_order_id
        if not options["sin_vencer"]:
            # Pasan las 48 horas sin pagar: la tarea le ofrece la obra al segundo postor
            Order.objects.filter(id=orden).update(payment_due_at=timezone.now() - timedelta(seconds=1))
            expire_unpaid_auction_orders.apply()
            subasta.refresh_from_db()
            orden = subasta.second_offer_order_id

        self.stdout.write(json.dumps({
            "artista": artista.email,
            "ganador": ganador.email,
            "segundo": segundo.email,
            "obra": obra.title,
            "orden": str(orden),
        }))

    @staticmethod
    def _usuario(email, nombre, rol, clave):
        usuario = User(
            email=email, first_name=nombre, last_name="E2E", role=rol, is_verified=True,
            **aceptacion_legal.campos(privacidad=True, terminos=True),
        )
        usuario.set_password(clave)
        usuario.save()
        return usuario
