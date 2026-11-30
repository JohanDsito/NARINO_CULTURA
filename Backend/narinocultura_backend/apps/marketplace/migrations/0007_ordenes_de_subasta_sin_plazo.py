from datetime import timedelta

from django.db import migrations

# Mismo valor por defecto que DIRECT_ORDER_PAYMENT_HOURS (ver 0005): fijo para que la migración no cambie
HORAS_DE_PLAZO = 2
# Orden de una subasta real sin plazo (anterior a la migración 0003): se le da el plazo de pago de una subasta
HORAS_DE_PLAZO_SUBASTA = 48


def poner_plazo(apps, schema_editor):
    """El checkout aceptaba order_type=SUBASTA y creaba una orden sin plazo: sus obras quedaban reservadas para
    siempre. Una orden de subasta legítima (la crea el cierre de la subasta) siempre tiene plazo, así que las
    SUBASTA pendientes sin plazo que no son la orden de pago de ninguna subasta vienen del carrito: se vuelven
    compras directas con plazo contado desde su creación, y expire_unpaid_direct_orders las vence (respeta los
    pagos Wompi en curso y avisa al comprador). Las que sí son orden de una subasta conservan el tipo y reciben 48 h."""
    Order = apps.get_model("marketplace", "Order")
    Auction = apps.get_model("auctions", "Auction")
    sin_plazo = Order.objects.filter(order_type="SUBASTA", status="PENDIENTE", payment_due_at__isnull=True)
    for order in sin_plazo.iterator():
        if Auction.objects.filter(payment_order_id=order.pk).exists():
            order.payment_due_at = order.created_at + timedelta(hours=HORAS_DE_PLAZO_SUBASTA)
            update_fields = ["payment_due_at"]
        else:
            order.payment_due_at = order.created_at + timedelta(hours=HORAS_DE_PLAZO)
            order.order_type = "COMPRA_DIRECTA"
            update_fields = ["payment_due_at", "order_type"]
        order.save(update_fields=update_fields)


class Migration(migrations.Migration):

    dependencies = [
        ('marketplace', '0006_copia_de_obra_en_la_orden'),
        ('auctions', '0004_auction_payment_order'),
    ]

    operations = [
        migrations.RunPython(poner_plazo, migrations.RunPython.noop),
    ]
