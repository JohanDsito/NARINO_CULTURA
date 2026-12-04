"""V-0037 (G): el aviso del cambio de los Términos y de la Política de privacidad a las cuentas que ya existían, para
correrlo una vez en el despliegue de la 1.15.0 (Decreto 1377 de 2013, art. 5: los cambios sustanciales de la política
se comunican, a más tardar, al aplicarlos).

Le llega a cada cuenta activa que no tiene aceptadas las versiones vigentes: un correo y un aviso en la bandeja. Una
sola vez: quien ya lo recibió (queda en el registro de notificaciones) no lo vuelve a recibir aunque se corra otra vez.
Si el correo falló, la siguiente corrida reintenta ese mismo correo, sin repetir el aviso de la bandeja."""
from django.conf import settings
from django.core.management.base import BaseCommand

from apps.notifications.models import NotificationLog
from apps.notifications.tasks import deliver_notification
from apps.users.models import User
from services.notification_service import NotificationService

TIPO = "TERMINOS_NUEVOS"


class Command(BaseCommand):
    help = "Avisa una sola vez, por correo y en la bandeja, que cambiaron los Términos y la Política de privacidad."

    def add_arguments(self, parser):
        parser.add_argument("--dry-run", action="store_true", help="Solo dice a cuántos les llegaría; no envía nada.")

    def handle(self, *args, dry_run=False, **options):
        cuentas = list(
            User.objects.filter(is_active=True)
            .exclude(privacy_policy_version=settings.PRIVACY_POLICY_VERSION, terms_version=settings.TERMS_VERSION)
            .order_by("pk")
        )
        # El último registro de cada cuenta: uno FALLIDO se reintenta; los demás ya cuentan como avisados
        ultimos = {}
        for log in NotificationLog.objects.filter(notification_type=TIPO, user__in=cuentas).order_by("created_at"):
            ultimos[log.user_id] = log
        nuevas = [c for c in cuentas if c.pk not in ultimos]
        fallidos = [log for log in ultimos.values() if log.status == NotificationLog.Status.FALLIDO]
        avisadas = len(ultimos) - len(fallidos)
        if dry_run:
            self.stdout.write(
                f"Le llegaría a {len(nuevas)} cuentas y se reintentarían {len(fallidos)} correos fallidos. "
                f"Ya avisadas: {avisadas}. No se envió nada."
            )
            return
        for cuenta in nuevas:
            NotificationService.send(
                TIPO,
                {"user_id": str(cuenta.pk), "user_email": cuenta.email, "user_name": cuenta.first_name},
                user=cuenta,
            )
        for log in fallidos:
            log.status = NotificationLog.Status.PENDIENTE
            log.save(update_fields=["status"])
            NotificationService._enqueue(deliver_notification, str(log.id))
        self.stdout.write(
            f"Aviso enviado a {len(nuevas)} cuentas y {len(fallidos)} correos fallidos reintentados. "
            f"Ya avisadas: {avisadas}."
        )
