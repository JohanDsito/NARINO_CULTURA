"""Validación común de los archivos subidos (#478): cada campo reconoce el formato por los primeros bytes (no por la
extensión ni por el Content-Type) y tiene un tope con su mensaje."""
from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import SimpleTestCase
from rest_framework import serializers
from rest_framework.test import APITestCase

from apps.artworks.serializers import ArtworkImageSerializer
from apps.musicians.models import MusicalWork
from tests.envios import listo_para_vender
from tests.factories import ArtistProfileFactory, MusicianProfileFactory, UserFactory
from utils.media import (
    AUDIO_UPLOAD,
    FLYER_UPLOAD,
    IMAGE_UPLOAD,
    MB,
    PORTFOLIO_WRONG_TYPE,
    THUMBNAIL_UPLOAD,
    VIDEO_UPLOAD,
    check_upload,
    sniff_audio_type,
)

IMAGENES = {
    "foto.jpg": b"\xff\xd8\xff\xe0\x00\x10JFIF",
    "foto.png": b"\x89PNG\r\n\x1a\n\x00\x00\x00\x0dIHDR",
    "foto.webp": b"RIFF\x24\x00\x00\x00WEBPVP8 ",
    "foto.heic": b"\x00\x00\x00\x18ftypheic\x00\x00\x00\x00",
}
AUDIOS = {
    "tema.mp3": b"ID3\x04\x00\x00\x00\x00\x00\x00",
    "cuadro.mp3": b"\xff\xfb\x90\x64\x00\x00\x00\x00",
    "tema.m4a": b"\x00\x00\x00\x20ftypM4A \x00\x00\x00\x00",
    "tema.ogg": b"OggS\x00\x02\x00\x00\x00\x00",
    "tema.wav": b"RIFF\x24\x00\x00\x00WAVEfmt ",
}
# Un PDF con nombre y Content-Type de imagen o de audio
DISFRAZADO = b"%PDF-1.7 documento"
MENSAJE_IMAGEN = "La imagen debe ser JPEG, PNG, WebP o HEIC."
MENSAJE_AUDIO = "El audio debe ser MP3, M4A, OGG o WAV."


def archivo(nombre, contenido, relleno=0):
    return SimpleUploadedFile(nombre, contenido + b"\x00" * relleno, content_type="image/jpeg")


class SniffAudioTypeTests(SimpleTestCase):
    def test_reconoce_cada_formato_de_audio_por_sus_bytes(self):
        tipos = {nombre: sniff_audio_type(contenido) for nombre, contenido in AUDIOS.items()}
        self.assertEqual(
            tipos,
            {
                "tema.mp3": "audio/mpeg",
                "cuadro.mp3": "audio/mpeg",
                "tema.m4a": "audio/mp4",
                "tema.ogg": "audio/ogg",
                "tema.wav": "audio/wav",
            },
        )

    def test_un_cuadro_mpeg_solo_cuenta_si_es_de_capa_iii_y_con_valores_que_existen(self):
        no_mp3 = {
            "JPEG (0xFF seguido de D8)": b"\xff\xd8\xff\xe0",
            "AAC suelto (capa 00)": b"\xff\xf1\x50\x80",
            "capa II": b"\xff\xfd\x90\x64",
            "versión reservada": b"\xff\xeb\x90\x64",
            "tasa de bits inválida": b"\xff\xfb\xf0\x64",
            "frecuencia reservada": b"\xff\xfb\x9c\x64",
            "muy corto": b"\xff\xfb",
        }
        for caso, contenido in no_mp3.items():
            with self.subTest(caso):
                self.assertIsNone(sniff_audio_type(contenido))

    def test_no_confunde_otros_archivos_con_audio(self):
        for contenido in (DISFRAZADO, *IMAGENES.values(), b"\x00\x00\x00\x18ftypmp42", b"RIFF\x24\x00\x00\x00AVI "):
            with self.subTest(contenido=contenido[:12]):
                self.assertIsNone(sniff_audio_type(contenido))


class CheckUploadTests(SimpleTestCase):
    def test_devuelve_la_regla_y_el_tipo_real_y_deja_el_archivo_al_principio(self):
        subida = archivo("foto.webp", IMAGENES["foto.webp"], relleno=100)
        self.assertEqual(check_upload(subida, IMAGE_UPLOAD), (IMAGE_UPLOAD, "image/webp"))
        self.assertEqual(subida.read(4), b"RIFF")

    def test_con_una_sola_regla_lo_que_pasa_el_tope_se_rechaza_por_el_peso_sin_mirar_el_tipo(self):
        with self.assertRaisesMessage(serializers.ValidationError, "El afiche no puede pesar más de 5 MB."):
            check_upload(archivo("x.png", DISFRAZADO, relleno=5 * MB), FLYER_UPLOAD)

    def test_con_varias_reglas_primero_el_tipo_y_luego_su_tope(self):
        # Un video de 20 MB pasa (su tope es 50), aunque pese más que el de las imágenes
        video = archivo("v.mp4", b"\x00\x00\x00\x18ftypmp42", relleno=20 * MB)
        self.assertEqual(check_upload(video, IMAGE_UPLOAD, VIDEO_UPLOAD), (VIDEO_UPLOAD, "video/mp4"))
        # Algo que no es ni imagen ni video se rechaza por el tipo, aunque pese más que cualquier tope
        pdf = archivo("x.pdf", DISFRAZADO, relleno=60 * MB)
        with self.assertRaisesMessage(serializers.ValidationError, PORTFOLIO_WRONG_TYPE):
            check_upload(pdf, IMAGE_UPLOAD, VIDEO_UPLOAD, wrong_type=PORTFOLIO_WRONG_TYPE)

    def test_los_mensajes_de_cada_regla(self):
        self.assertEqual(IMAGE_UPLOAD.wrong_type_message, MENSAJE_IMAGEN)
        self.assertEqual(AUDIO_UPLOAD.wrong_type_message, MENSAJE_AUDIO)
        self.assertEqual(FLYER_UPLOAD.wrong_type_message, "El afiche debe ser una imagen JPEG, PNG, WebP o HEIC.")
        self.assertEqual(
            [regla.too_big_message for regla in (IMAGE_UPLOAD, THUMBNAIL_UPLOAD, AUDIO_UPLOAD)],
            [
                "La imagen no puede pesar más de 10 MB.",
                "La imagen no puede pesar más de 5 MB.",
                "El audio no puede pesar más de 20 MB.",
            ],
        )


class CampoDeSubida:
    """Pruebas comunes a cada campo: acepta cada formato válido, rechaza un archivo disfrazado con extensión de imagen
    (o de audio) y rechaza el que pasa el tope. Cada subclase dice cómo se sube el archivo (`subir`) y cómo se ve
    guardado (`guardado`)."""

    campo = ""
    formatos = IMAGENES
    tope_mb = 10
    mensaje_tipo = MENSAJE_IMAGEN
    mensaje_tope = "La imagen no puede pesar más de 10 MB."

    def errores_de(self, subida):
        """Errores de la respuesta, o {} si el archivo se aceptó."""
        r = self.subir(subida)
        if r.status_code in (200, 201):
            return {}
        self.assertEqual(r.status_code, 400, r.data)
        return r.data

    def test_acepta_cada_formato_valido(self):
        for nombre, contenido in self.formatos.items():
            with self.subTest(nombre):
                self.assertEqual(self.errores_de(archivo(nombre, contenido)), {})
                self.assertTrue(self.guardado())

    def test_rechaza_un_archivo_con_extension_valida_y_otro_contenido(self):
        nombre = next(iter(self.formatos))
        self.assertEqual(self.errores_de(archivo(nombre, DISFRAZADO))[self.campo], [self.mensaje_tipo])

    def test_rechaza_el_que_pasa_el_tope(self):
        nombre, contenido = next(iter(self.formatos.items()))
        justo = archivo(nombre, contenido, relleno=self.tope_mb * MB - len(contenido))
        self.assertEqual(self.errores_de(justo), {})
        pesado = archivo(nombre, contenido, relleno=self.tope_mb * MB - len(contenido) + 1)
        self.assertEqual(self.errores_de(pesado)[self.campo], [self.mensaje_tope])


class ImagenPrincipalDeLaObraTests(CampoDeSubida, APITestCase):
    campo = "main_image"

    def setUp(self):
        self.perfil = listo_para_vender(ArtistProfileFactory())
        self.client.force_authenticate(user=self.perfil.user)

    def subir(self, subida):
        datos = {"title": "Obra", "price": "1000", "main_image": subida}
        return self.client.post("/api/v1/artworks/", datos, format="multipart")

    def guardado(self):
        return self.perfil.artworks.latest("created_at").main_image.name.startswith("artworks/")


class ImagenDeLaGaleriaTests(CampoDeSubida, SimpleTestCase):
    """La galería llega anidada en la obra: se valida con su serializer."""

    campo = "image"

    def errores_de(self, subida):
        self.serializer = ArtworkImageSerializer(data={"image": subida, "order": 1})
        return {} if self.serializer.is_valid() else self.serializer.errors

    def guardado(self):
        return self.serializer.validated_data["image"].name.startswith("foto.")


class FotoDelArtistaTests(CampoDeSubida, APITestCase):
    campo = "profile_image"

    def setUp(self):
        self.perfil = ArtistProfileFactory()
        self.client.force_authenticate(user=self.perfil.user)

    def subir(self, subida):
        return self.client.patch(f"/api/v1/artists/{self.perfil.slug}/", {"profile_image": subida}, format="multipart")

    def guardado(self):
        self.perfil.refresh_from_db()
        return self.perfil.profile_image.name.startswith("artists/profiles/")


class FotoDelMusicoTests(CampoDeSubida, APITestCase):
    campo = "profile_image"

    def setUp(self):
        self.perfil = MusicianProfileFactory()
        self.client.force_authenticate(user=self.perfil.user)

    def subir(self, subida):
        return self.client.patch(f"/api/v1/musicians/{self.perfil.slug}/", {"profile_image": subida}, format="multipart")

    def guardado(self):
        self.perfil.refresh_from_db()
        return self.perfil.profile_image.name.startswith("musicians/profiles/")


class AvatarDelUsuarioTests(CampoDeSubida, APITestCase):
    campo = "avatar"

    def setUp(self):
        self.usuario = UserFactory()
        self.client.force_authenticate(user=self.usuario)

    def subir(self, subida):
        return self.client.patch("/api/v1/users/me/", {"avatar": subida}, format="multipart")

    def guardado(self):
        self.usuario.refresh_from_db()
        return self.usuario.avatar.name.startswith("avatars/")


class ObraMusical(CampoDeSubida):
    def setUp(self):
        self.perfil = MusicianProfileFactory()
        self.client.force_authenticate(user=self.perfil.user)

    def subir(self, subida):
        datos = {"title": "Tema", "work_type": MusicalWork.WorkType.STUDIO, self.campo: subida}
        return self.client.post("/api/v1/musicians/works/", datos, format="multipart")

    def guardado(self):
        return getattr(self.perfil.works.latest("created_at"), self.campo).name.startswith("musicians/")


class MiniaturaDeLaObraMusicalTests(ObraMusical, APITestCase):
    campo = "thumbnail"
    tope_mb = 5
    mensaje_tope = "La imagen no puede pesar más de 5 MB."


class AudioDeLaObraMusicalTests(ObraMusical, APITestCase):
    campo = "audio_file"
    formatos = AUDIOS
    tope_mb = 20
    mensaje_tipo = MENSAJE_AUDIO
    mensaje_tope = "El audio no puede pesar más de 20 MB."

    def test_una_imagen_no_pasa_por_audio(self):
        r = self.subir(archivo("tema.mp3", IMAGENES["foto.jpg"]))
        self.assertEqual(r.data["audio_file"], [MENSAJE_AUDIO])
