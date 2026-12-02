"""Ningún mensaje que ve la persona dice «token» (#483): para ella, lo que llega por correo es un enlace o un código.
El mensaje de enlace vencido es el de docs/GLOSARIO.md («Textos de la cuenta»), el mismo que muestran la web y la app."""
from pathlib import Path

from django.conf import settings
from django.test import SimpleTestCase

from apps.users.password_reset import INVALID_RESET_TOKEN_MESSAGE

GLOSARIO = Path(settings.BASE_DIR).parent.parent / "docs" / "GLOSARIO.md"


class TextosSinTokenTests(SimpleTestCase):
    def test_el_mensaje_de_enlace_vencido_es_el_del_glosario(self):
        self.assertIn(f"- `enlaceInvalido`: «{INVALID_RESET_TOKEN_MESSAGE}»", GLOSARIO.read_text(encoding="utf-8"))
        self.assertNotIn("token", INVALID_RESET_TOKEN_MESSAGE.lower())
