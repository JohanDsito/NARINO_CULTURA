"""V-0037 (parte E): desde la 1.15.0, para vender hay que tener datos de pago y envíos. A cada artista que ya tiene
obras a la venta o en subasta y le falta algo le llega un aviso en la bandeja, una sola vez, con lo que le falta. El
administrador los ve en `GET /admin/sellers/missing-data/`. Las obras de prueba del piloto no piden datos de pago,
pero sí envíos (como `services.datos_para_vender.vendedores_sin_datos`)."""

from django.db import migrations

TITULO = "Completa tus datos para vender"
FALTA = {
    (True, True): "tus datos de pago y tus envíos",
    (True, False): "tus datos de pago",
    (False, True): "tus envíos",
}


def avisar(apps, schema_editor):
    ArtistProfile = apps.get_model("artists", "ArtistProfile")
    PayoutAccount = apps.get_model("artists", "PayoutAccount")
    ShippingSettings = apps.get_model("shipping", "ShippingSettings")
    Notification = apps.get_model("notifications", "Notification")

    con_pago = set(PayoutAccount.objects.values_list("artist_id", flat=True))
    con_envios = set(ShippingSettings.objects.values_list("artist_id", flat=True))
    a_la_venta = ArtistProfile.objects.filter(artworks__status__in=("DISPONIBLE", "EN_SUBASTA"))
    con_obras_reales = set(a_la_venta.filter(artworks__is_pilot_test=False).values_list("pk", flat=True))
    for perfil in a_la_venta.distinct().order_by("pk"):
        clave = (perfil.pk in con_obras_reales and perfil.pk not in con_pago, perfil.pk not in con_envios)
        if clave in FALTA:
            Notification.objects.create(
                recipient_id=perfil.user_id,
                notification_type="DATOS_PARA_VENDER",
                title=TITULO,
                body=(
                    f"Desde ahora, para vender hay que tener datos de pago y envíos. Completa {FALTA[clave]} en tu "
                    "perfil: mientras tanto, nadie puede pagar tus obras."
                ),
                data={"url": "/dashboard/profile"},
            )


class Migration(migrations.Migration):

    dependencies = [
        ("artists", "0007_datos_de_pago"),
        ("artworks", "0006_medidas_para_el_envio"),
        ("notifications", "0005_dispositivos_push"),
        ("shipping", "0002_pasos_del_envio"),
    ]

    operations = [
        migrations.RunPython(avisar, migrations.RunPython.noop),
    ]
