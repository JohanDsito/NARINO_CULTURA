"""Genera el material de ejemplo del piloto (V-0036): un afiche para la T7 y dos imágenes de obra para la T3.

Todo es inventado y hecho aquí, sin fotos ni marcas de nadie: el evento, el grupo y las obras no existen. El afiche
lleva el nombre, la fecha, la hora y el lugar en letra grande, para que la aplicación los lea al subirlo.

Uso, desde la raíz del repo (necesita Pillow, que ya está en el venv del backend):

    python docs/piloto/generar_material.py

Escribe en `Front/Narino_Front/public/material-piloto/`, que la web sirve en `/material-piloto/`. No va en `/piloto/`:
esas direcciones son el enlace del QR y en el celular abren la app (App Link), no el navegador.
"""

import math
import random
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

DESTINO = Path(__file__).resolve().parents[2] / "Front" / "Narino_Front" / "public" / "material-piloto"
FUENTES = Path("/usr/share/fonts/truetype/dejavu")

# La paleta de la marca (`docs/TOKENS_VISUALES.md`)
AZUL = (0, 85, 255)
TOMATE = (255, 51, 0)
NARANJA = (255, 102, 0)
ORO = (212, 175, 55)
MAGENTA = (229, 0, 80)
NOCHE = (20, 20, 40)
CREMA = (250, 246, 236)


def fuente(nombre: str, tamano: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(FUENTES / nombre), tamano)


def centrado(dibujo: ImageDraw.ImageDraw, y: int, texto: str, letra, color, ancho: int) -> int:
    caja = dibujo.textbbox((0, 0), texto, font=letra)
    dibujo.text(((ancho - (caja[2] - caja[0])) // 2, y), texto, font=letra, fill=color)
    return y + (caja[3] - caja[1])


def afiche() -> Image.Image:
    """Un concierto inventado, con los datos que la aplicación llena sola: nombre, fecha, hora y lugar."""
    ancho, alto = 1080, 1350
    img = Image.new("RGB", (ancho, alto), NOCHE)
    d = ImageDraw.Draw(img)
    # Franjas de colores arriba y abajo, como un tejido
    colores = (TOMATE, NARANJA, ORO, MAGENTA, AZUL)
    for i in range(0, ancho, 60):
        d.rectangle((i, 0, i + 60, 70), fill=colores[(i // 60) % len(colores)])
        d.rectangle((i, alto - 70, i + 60, alto), fill=colores[(i // 60 + 2) % len(colores)])
    # Un sol de líneas
    cx, cy = ancho // 2, 380
    for k in range(36):
        a = k * math.pi / 18
        d.line((cx, cy, cx + 230 * math.cos(a), cy + 230 * math.sin(a)), fill=ORO, width=6)
    d.ellipse((cx - 120, cy - 120, cx + 120, cy + 120), fill=NARANJA)

    y = centrado(d, 660, "CONCIERTO", fuente("DejaVuSans-Bold.ttf", 64), ORO, ancho) + 30
    y = centrado(d, y, "Noche de cuerdas andinas", fuente("DejaVuSans-Bold.ttf", 62), CREMA, ancho) + 20
    y = centrado(d, y, "con el Ensamble Volcán de Papel", fuente("DejaVuSans.ttf", 44), CREMA, ancho) + 70
    datos = fuente("DejaVuSans-Bold.ttf", 52)
    y = centrado(d, y, "Sábado 30 de enero de 2027", datos, CREMA, ancho) + 28
    y = centrado(d, y, "7:00 p. m.", datos, CREMA, ancho) + 28
    y = centrado(d, y, "Auditorio del Volcán, Pasto", datos, CREMA, ancho) + 40
    centrado(d, y, "Entrada libre", fuente("DejaVuSans.ttf", 44), ORO, ancho)
    return img


def obra(semilla: int, fondo, colores) -> Image.Image:
    """Una composición geométrica inventada, como una pintura en barniz."""
    azar = random.Random(semilla)
    ancho, alto = 1200, 900
    img = Image.new("RGB", (ancho, alto), fondo)
    d = ImageDraw.Draw(img)
    for _ in range(26):
        x, y = azar.randrange(-100, ancho), azar.randrange(-100, alto)
        r = azar.randrange(40, 220)
        color = azar.choice(colores)
        if azar.random() < 0.5:
            d.ellipse((x, y, x + r, y + r), fill=color)
        else:
            d.polygon([(x, y + r), (x + r // 2, y), (x + r, y + r)], fill=color)
    for i in range(0, ancho, 40):
        d.line((i, alto - 60, i + 20, alto - 30), fill=CREMA, width=5)
    return img


def main() -> None:
    DESTINO.mkdir(parents=True, exist_ok=True)
    afiche().save(DESTINO / "afiche-ejemplo.png", optimize=True)
    obra(1, AZUL, (ORO, TOMATE, CREMA, MAGENTA)).save(DESTINO / "obra-ejemplo-1.jpg", quality=88)
    obra(2, CREMA, (AZUL, NARANJA, MAGENTA, NOCHE)).save(DESTINO / "obra-ejemplo-2.jpg", quality=88)
    print(f"Material del piloto en {DESTINO}")


if __name__ == "__main__":
    main()
