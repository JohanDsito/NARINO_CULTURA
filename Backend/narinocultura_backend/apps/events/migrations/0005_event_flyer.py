from django.db import migrations, models


class Migration(migrations.Migration):
    """Añade el afiche como archivo. No toca `image_url`: las URLs que ya existen siguen funcionando igual."""

    dependencies = [
        ("events", "0004_recordatorio_de_inscripcion"),
    ]

    operations = [
        migrations.AddField(
            model_name="event",
            name="flyer",
            field=models.FileField(blank=True, upload_to="events/flyers/"),
        ),
    ]