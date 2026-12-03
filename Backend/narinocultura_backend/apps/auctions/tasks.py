import logging

from celery import shared_task
from django.utils import timezone

logger = logging.getLogger("apps.auctions")


@shared_task(bind=True, max_retries=3, default_retry_delay=30, ignore_result=True)
def close_expired_auctions(self):
    """Scans for auctions past their end time and closes them. Runs every 60s via Celery Beat."""
    from apps.auctions.models import Auction
    from services.auction_service import AuctionService

    expired_ids = list(
        Auction.objects.filter(
            status=Auction.Status.ACTIVA,
            ends_at__lte=timezone.now(),
        ).values_list("id", flat=True)
    )

    if not expired_ids:
        return

    logger.info("Closing %d expired auction(s): %s", len(expired_ids), expired_ids)

    for auction_id in expired_ids:
        try:
            AuctionService._close_if_ended(auction_id=auction_id)
        except Exception as exc:
            logger.error("Failed to close auction %s: %s", auction_id, exc)
            try:
                self.retry(exc=exc)
            except self.MaxRetriesExceededError:
                logger.error("Max retries exceeded for auction %s", auction_id)


@shared_task(ignore_result=True)
def expire_unpaid_auction_orders():
    """Cancela las órdenes de subasta no pagadas dentro del plazo. Se ejecuta cada 15 min vía Celery Beat."""
    from services.auction_service import AuctionService

    expired = AuctionService.expire_unpaid_orders()
    if expired:
        logger.info("Expired %d unpaid auction order(s)", expired)


@shared_task(ignore_result=True)
def send_auction_payment_reminders():
    """Recuerda pagar las órdenes de subasta 24 h y 2 h antes del plazo (#508). Se ejecuta cada 15 min vía Celery Beat."""
    from services.auction_service import AuctionService

    sent = AuctionService.send_payment_reminders()
    if sent:
        logger.info("Sent %d auction payment reminder(s)", sent)
