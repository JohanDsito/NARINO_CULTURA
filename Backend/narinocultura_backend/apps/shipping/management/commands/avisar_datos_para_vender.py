"""V-0037: el correo «Completa tus datos para vender», para correrlo una vez después de desplegar la 1.15.0.

La migración `shipping.0003` dejó el aviso en la bandeja, pero muchos artistas no abren la app. Este comando se lo
manda también por correo a cada artista con obras a la venta al que todavía le falta algo, una sola vez: quien ya lo
recibió (queda en el registro de notificaciones) no lo vuelve a recibir aunque se corra otra vez. Si el correo falló,
la siguiente corrida lo intenta de nuevo."""
from django.core.management.base import BaseCommand

from apps.notifications.models import NotificationLog
from services import datos_para_vender
from services.notification_service import NotificationService

TIPO = "DATOS_PARA_VENDER"


class Command(BaseCommand):
    help = "Manda una sola vez el correo «Completa tus datos para vender» a quien vende sin datos de pago o envíos."

    def add_arguments(self, parser):
        parser.add_argument("--dry-run", action="store_true", help="Solo dice a cuántos les llegaría; no envía nada.")

    def handle(self, *args, dry_run=False, **options):
        # Un correo FALLIDO se vuelve a intentar; uno SIN_CORREO no (reintentarlo no serviría)
        ya = set(
            NotificationLog.objects.filter(notification_type=TIPO, user__isnull=False)
            .exclude(status=NotificationLog.Status.FALLIDO)
            .values_list("user_id", flat=True)
        )
        perfiles = list(datos_para_vender.vendedores_sin_datos())
        pendientes = [p for p in perfiles if p.user_id not in ya]
        repetidos = len(perfiles) - len(pendientes)
        if dry_run:
            self.stdout.write(
                f"Le llegaría a {len(pendientes)} artistas. Ya lo recibieron antes: {repetidos}. No se envió nada."
            )
            return
        for perfil in pendientes:
            NotificationService.send(
                TIPO,
                {
                    "artist_email": perfil.user.email,
                    "artist_name": perfil.artistic_name,
                    "missing": list(perfil.faltan),
                    "for_sale_count": perfil.for_sale,
                },
                user=perfil.user,
            )
        self.stdout.write(f"Correo enviado a {len(pendientes)} artistas. Ya lo habían recibido: {repetidos}.")
