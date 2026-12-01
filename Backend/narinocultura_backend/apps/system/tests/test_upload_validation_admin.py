"""Las subidas desde /admin/ pasan por la misma regla que la API (#478): formato por los primeros bytes y tope."""
from django.contrib import admin
from django.core.exceptions import ValidationError
from django.core.files.uploadedfile import SimpleUploadedFile
from django.db import models
from django.test import RequestFactory, TestCase

from apps.artworks.models import Artwork
from tests.factories import AdminUserFactory
from utils.media import MB

PNG = b"\x89PNG\r\n\x1a\n" + b"\x00" * 16
MP3 = b"ID3\x04\x00\x00\x00\x00\x00\x00"
MP4 = b"\x00\x00\x00\x18ftypmp42" + b"\x00" * 8
PDF = b"%PDF-1.7 documento"


def admins_con_archivos():
    """(admin, campo) de cada campo de archivo editable en /admin/, incluidas las líneas en línea (inlines)."""
    request = RequestFactory().get("/admin/")
    request.user = AdminUserFactory.build(is_superuser=True, is_staff=True)
    for model, model_admin in admin.site._registry.items():
        for un_admin in [model_admin, *model_admin.get_inline_instances(request)]:
            for campo in un_admin.model._meta.get_fields():
                if isinstance(campo, models.FileField):
                    yield un_admin, campo


class AdminUploadRulesTests(TestCase):
    def test_cada_campo_de_archivo_del_admin_tiene_su_regla(self):
        sin_regla = [
            f"{type(un_admin).__name__}.{campo.name}"
            for un_admin, campo in admins_con_archivos()
            if campo.name not in getattr(un_admin, "upload_rules", {})
        ]
        self.assertEqual(sin_regla, [])
        campos = sorted(f"{campo.model.__name__}.{campo.name}" for _, campo in admins_con_archivos())
        self.assertEqual(
            campos,
            [
                "ArtistProfile.profile_image",
                "Artwork.main_image",
                "ArtworkImage.image",
                "Event.flyer",
                "MusicalWork.audio_file",
                "MusicalWork.thumbnail",
                "MusicianProfile.profile_image",
                "PortfolioItem.image",
                "PortfolioItem.video",
                "User.avatar",
            ],
        )

    def test_cada_regla_rechaza_un_archivo_disfrazado_y_acepta_uno_valido(self):
        request = RequestFactory().get("/admin/")
        contenido_valido = {"IMAGE": PNG, "AUDIO": MP3, "VIDEO": MP4}
        for un_admin, campo in admins_con_archivos():
            regla = un_admin.upload_rules[campo.name]
            formfield = un_admin.formfield_for_dbfield(campo, request)
            nombre = f"{type(un_admin).__name__}.{campo.name}"
            with self.subTest(nombre):
                with self.assertRaisesMessage(ValidationError, regla.wrong_type_message):
                    formfield.clean(SimpleUploadedFile("foto.jpg", PDF), None)
                tipo = {"MP3, M4A, OGG o WAV": "AUDIO", "MP4, MOV o WebM": "VIDEO"}.get(regla.kind.formats, "IMAGE")
                formfield.clean(SimpleUploadedFile("ok", contenido_valido[tipo]), None)
                pesado = SimpleUploadedFile("pesado", contenido_valido[tipo] + b"\x00" * (regla.max_mb * MB))
                with self.assertRaisesMessage(ValidationError, regla.too_big_message):
                    formfield.clean(pesado, None)

    def test_el_formulario_del_admin_muestra_el_error_y_un_archivo_que_no_cambia_no_se_revisa(self):
        request = RequestFactory().get("/admin/")
        request.user = AdminUserFactory(is_superuser=True, is_staff=True)
        formulario = admin.site._registry[Artwork].get_form(request)
        form = formulario(data={}, files={"main_image": SimpleUploadedFile("obra.jpg", PDF)})
        form.is_valid()
        self.assertEqual(form.errors["main_image"], ["La imagen debe ser JPEG, PNG, WebP o HEIC."])
        # Sin archivo nuevo, el campo conserva el que había y no hay error en él
        sin_archivo = formulario(data={}, files={})
        sin_archivo.is_valid()
        self.assertNotIn("main_image", sin_archivo.errors)
