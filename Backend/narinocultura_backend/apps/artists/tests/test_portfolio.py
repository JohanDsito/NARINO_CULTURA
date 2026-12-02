"""Portafolio multimedia del artista (#70): subir imágenes y videos, editarlos, reordenarlos, borrarlos y verlos."""
from dataclasses import replace
from unittest.mock import patch

from django.core.files.base import ContentFile
from django.core.files.uploadedfile import SimpleUploadedFile
from django.test import SimpleTestCase
from rest_framework.test import APITestCase

from apps.artists.models import PortfolioItem
from tests.factories import ArtistProfileFactory, UserFactory
from utils.media import MB, VIDEO_UPLOAD, sniff_video_type

MIS = "/api/v1/artists/me/portfolio/"
PNG = b"\x89PNG\r\n\x1a\n" + b"\x00" * 32
MP4 = b"\x00\x00\x00\x18ftypmp42" + b"\x00" * 32
MOV = b"\x00\x00\x00\x14ftypqt  " + b"\x00" * 32
WEBM = b"\x1a\x45\xdf\xa3" + b"\x00" * 32


def archivo(contenido=PNG, nombre="foto.png"):
    return SimpleUploadedFile(nombre, contenido, content_type="application/octet-stream")


def elemento(artista, titulo="Mural", posicion=0, kind=PortfolioItem.Kind.IMAGEN):
    item = PortfolioItem(artist=artista, title=titulo, position=posicion, kind=kind)
    campo = item.video if kind == PortfolioItem.Kind.VIDEO else item.image
    campo.save(f"{titulo}.bin", ContentFile(b"x"), save=False)
    item.save()
    return item


class SniffVideoTypeTests(SimpleTestCase):
    def test_reconoce_mp4_mov_y_webm_por_sus_bytes(self):
        self.assertEqual(sniff_video_type(MP4), "video/mp4")
        self.assertEqual(sniff_video_type(b"\x00\x00\x00\x18ftypisom"), "video/mp4")
        self.assertEqual(sniff_video_type(MOV), "video/quicktime")
        self.assertEqual(sniff_video_type(WEBM), "video/webm")

    def test_otra_marca_de_ftyp_o_bytes_cualquiera_no_son_video(self):
        # HEIC también empieza con ftyp: es una imagen, no un video
        self.assertIsNone(sniff_video_type(b"\x00\x00\x00\x18ftypheic"))
        self.assertIsNone(sniff_video_type(b"hola mundo, no soy un video"))


class PublicPortfolioTests(APITestCase):
    def setUp(self):
        self.artista = ArtistProfileFactory()
        self.url = f"/api/v1/artists/{self.artista.slug}/portfolio/"

    def test_sin_sesion_se_ve_en_su_orden_con_tipo_y_url(self):
        elemento(self.artista, "Segundo", posicion=1, kind=PortfolioItem.Kind.VIDEO)
        elemento(self.artista, "Primero", posicion=0)

        r = self.client.get(self.url)

        self.assertEqual(r.status_code, 200)
        self.assertEqual([i["title"] for i in r.data], ["Primero", "Segundo"])
        self.assertEqual([i["kind"] for i in r.data], ["IMAGEN", "VIDEO"])
        self.assertTrue(all(i["media_url"].startswith("http") for i in r.data))
        self.assertNotIn("file", r.data[0])

    def test_un_perfil_privado_solo_lo_ve_su_dueño(self):
        self.artista.is_public = False
        self.artista.save()
        elemento(self.artista)

        self.assertEqual(self.client.get(self.url).status_code, 404)
        self.client.force_authenticate(UserFactory())
        self.assertEqual(self.client.get(self.url).status_code, 404)
        self.client.force_authenticate(self.artista.user)
        r = self.client.get(self.url)
        self.assertEqual(r.status_code, 200)
        self.assertEqual(len(r.data), 1)

    def test_un_elemento_sin_archivo_no_tiene_url(self):
        PortfolioItem.objects.create(artist=self.artista, title="Vacío", kind=PortfolioItem.Kind.IMAGEN)
        self.assertEqual(self.client.get(self.url).data[0]["media_url"], "")


class MyPortfolioUploadTests(APITestCase):
    def setUp(self):
        self.artista = ArtistProfileFactory()
        self.client.force_authenticate(self.artista.user)

    def test_sin_sesion_responde_401(self):
        self.client.force_authenticate(None)
        self.assertEqual(self.client.post(MIS, {"title": "x", "file": archivo()}).status_code, 401)

    def test_sin_perfil_de_artista_no_puede_subir_y_su_lista_está_vacía(self):
        self.client.force_authenticate(UserFactory())
        r = self.client.post(MIS, {"title": "x", "file": archivo()})
        self.assertEqual(r.status_code, 404)
        self.assertEqual(r.data["detail"], "No tienes perfil de artista.")
        self.assertEqual(self.client.get(MIS).data, [])

    def test_sube_una_imagen_y_un_video_al_final_del_portafolio(self):
        r1 = self.client.post(MIS, {"title": "Mural del Carnaval", "description": "Pasto, 2025", "file": archivo()})
        r2 = self.client.post(MIS, {"title": "Taller en vivo", "file": archivo(MP4, "taller.mp4")})

        self.assertEqual(r1.status_code, 201)
        self.assertEqual((r1.data["kind"], r1.data["position"]), ("IMAGEN", 0))
        self.assertEqual(r1.data["description"], "Pasto, 2025")
        self.assertEqual((r2.data["kind"], r2.data["position"]), ("VIDEO", 1))
        imagen, video = PortfolioItem.objects.order_by("position")
        self.assertTrue(imagen.image and not imagen.video)
        self.assertTrue(video.video and not video.image)
        self.assertEqual(imagen.file, imagen.image)
        self.assertEqual(video.file, video.video)
        self.assertEqual(str(imagen), "Mural del Carnaval")

    def test_mov_y_webm_también_son_videos(self):
        for contenido, nombre in ((MOV, "a.mov"), (WEBM, "b.webm")):
            r = self.client.post(MIS, {"title": nombre, "file": archivo(contenido, nombre)})
            self.assertEqual(r.data["kind"], "VIDEO")

    def test_un_formato_que_no_es_imagen_ni_video_se_rechaza(self):
        r = self.client.post(MIS, {"title": "x", "file": archivo(b"%PDF-1.7 documento", "cv.pdf")})
        self.assertEqual(r.status_code, 400)
        self.assertEqual(
            r.data["file"][0],
            "El archivo debe ser una imagen (JPEG, PNG, WebP o HEIC) o un video (MP4, MOV o WebM).",
        )

    def test_una_imagen_de_más_de_10_mb_se_rechaza(self):
        grande = PNG + b"\x00" * (10 * MB)
        r = self.client.post(MIS, {"title": "x", "file": archivo(grande)})
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["file"][0], "La imagen no puede pesar más de 10 MB.")

    def test_un_video_más_pesado_que_el_límite_se_rechaza(self):
        with patch("apps.artists.serializers.VIDEO_UPLOAD", replace(VIDEO_UPLOAD, max_mb=2)):
            r = self.client.post(MIS, {"title": "x", "file": archivo(MP4 + b"\x00" * (2 * MB), "v.mp4")})
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["file"][0], "El video no puede pesar más de 2 MB.")

    def test_sin_archivo_o_sin_título_se_rechaza(self):
        r = self.client.post(MIS, {"title": "Sin archivo"})
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["file"][0], "Sube una imagen o un video.")
        r = self.client.post(MIS, {"title": "", "file": archivo()})
        self.assertEqual(r.status_code, 400)
        self.assertIn("title", r.data)

    def test_el_portafolio_admite_hasta_30_elementos(self):
        for i in range(30):
            elemento(self.artista, f"e{i}", posicion=i)
        r = self.client.post(MIS, {"title": "uno más", "file": archivo()})
        self.assertEqual(r.status_code, 400)
        self.assertEqual(r.data["detail"], "Tu portafolio admite hasta 30 elementos.")

    def test_put_no_está_permitido(self):
        item = elemento(self.artista)
        self.assertEqual(self.client.put(f"{MIS}{item.id}/", {"title": "x"}).status_code, 405)


class MyPortfolioEditTests(APITestCase):
    def setUp(self):
        self.artista = ArtistProfileFactory()
        self.item = elemento(self.artista, "Mural")
        self.url = f"{MIS}{self.item.id}/"
        self.client.force_authenticate(self.artista.user)

    def test_edita_título_y_descripción_sin_tocar_el_archivo(self):
        antes = self.item.image.name
        r = self.client.patch(self.url, {"title": "Mural restaurado", "description": "Nueva"}, format="json")
        self.assertEqual(r.status_code, 200)
        self.item.refresh_from_db()
        self.assertEqual((self.item.title, self.item.description), ("Mural restaurado", "Nueva"))
        self.assertEqual(self.item.image.name, antes)

    def test_reemplazar_la_imagen_por_un_video_borra_la_imagen_al_confirmar(self):
        anterior = self.item.image.name
        storage = self.item.image.storage
        with self.captureOnCommitCallbacks(execute=True):
            r = self.client.patch(self.url, {"file": archivo(MP4, "nuevo.mp4")})
        self.assertEqual(r.status_code, 200)
        self.assertEqual(r.data["kind"], "VIDEO")
        self.item.refresh_from_db()
        self.assertFalse(self.item.image)
        self.assertTrue(self.item.video)
        self.assertFalse(storage.exists(anterior))

    def test_borrar_quita_el_elemento_y_su_archivo_al_confirmar(self):
        nombre = self.item.image.name
        storage = self.item.image.storage
        with self.captureOnCommitCallbacks(execute=True):
            r = self.client.delete(self.url)
        self.assertEqual(r.status_code, 204)
        self.assertFalse(PortfolioItem.objects.exists())
        self.assertFalse(storage.exists(nombre))

    def test_los_elementos_de_otro_artista_no_se_ven_ni_se_cambian(self):
        ajeno = elemento(ArtistProfileFactory(), "Ajeno")
        self.assertEqual([i["title"] for i in self.client.get(MIS).data], ["Mural"])
        self.assertEqual(self.client.patch(f"{MIS}{ajeno.id}/", {"title": "x"}, format="json").status_code, 404)
        self.assertEqual(self.client.delete(f"{MIS}{ajeno.id}/").status_code, 404)


class MyPortfolioReorderTests(APITestCase):
    def setUp(self):
        self.artista = ArtistProfileFactory()
        self.a = elemento(self.artista, "A", 0)
        self.b = elemento(self.artista, "B", 1)
        self.c = elemento(self.artista, "C", 2)
        self.client.force_authenticate(self.artista.user)

    def reordenar(self, ids):
        return self.client.post(f"{MIS}reorder/", {"ids": ids}, format="json")

    def test_guarda_el_orden_nuevo_y_lo_devuelve(self):
        r = self.reordenar([str(self.c.id), str(self.a.id), str(self.b.id)])
        self.assertEqual(r.status_code, 200)
        self.assertEqual([i["title"] for i in r.data], ["C", "A", "B"])
        self.assertEqual([i["position"] for i in r.data], [0, 1, 2])
        self.assertEqual([i.title for i in PortfolioItem.objects.all()], ["C", "A", "B"])

    def test_rechaza_listas_incompletas_repetidas_ajenas_o_que_no_son_lista(self):
        ajeno = elemento(ArtistProfileFactory(), "Ajeno")
        a, b, c = str(self.a.id), str(self.b.id), str(self.c.id)
        for ids in ([a, b], [a, b, c, c], [a, b, str(ajeno.id)], a, None):
            r = self.reordenar(ids)
            self.assertEqual(r.status_code, 400, ids)
            self.assertEqual(r.data["ids"][0], "Envía todos los elementos de tu portafolio, cada uno una vez.")
        self.assertEqual([i.title for i in PortfolioItem.objects.filter(artist=self.artista)], ["A", "B", "C"])

    def test_sin_perfil_de_artista_responde_404(self):
        self.client.force_authenticate(UserFactory())
        self.assertEqual(self.reordenar([]).status_code, 404)
