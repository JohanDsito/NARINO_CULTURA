"""Genera los íconos y la pantalla de inicio de la app con el signo de la marca: la «N» blanca sobre el degradado
naranja → magenta. Es el mismo trazo que `Front/Narino_Front/public/favicon.svg`, para que la app y la web coincidan.

Uso (desde narino_mobile): python tool/generar_iconos.py assets/branding   (requiere Pillow)
Después: dart run flutter_launcher_icons && dart run flutter_native_splash:create
"""
import sys
from pathlib import Path

from PIL import Image, ImageDraw

DESTINO = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parents[1] / "assets" / "branding"

NARANJA = (0xFF, 0x66, 0x00)
MAGENTA = (0xE5, 0x00, 0x50)
BLANCO = (255, 255, 255, 255)

# Trazo de la «N» en la caja de 34 × 34 del favicon: M10 24V10h4.2l5.8 8.6V10h4v14h-4.2L14 15.4V24z
N_34 = [(10, 24), (10, 10), (14.2, 10), (20, 18.6), (20, 10), (24, 10), (24, 24), (19.8, 24), (14, 15.4), (14, 24)]
# Proporción de la «N» respecto al signo en el favicon: 14 de 34 de ancho y alto
N_PROPORCION = 14 / 34
# Dibuja a 4× y reduce: bordes suaves sin depender de una fuente
ESCALA = 4


def _degradado(lado: int) -> Image.Image:
    """Degradado diagonal de arriba a la izquierda (naranja) a abajo a la derecha (magenta), como el del favicon."""
    pequeno = Image.new("RGB", (256, 256))
    pixeles = pequeno.load()
    for y in range(256):
        for x in range(256):
            t = (x + y) / 510
            pixeles[x, y] = tuple(round(a + (b - a) * t) for a, b in zip(NARANJA, MAGENTA))
    return pequeno.resize((lado, lado), Image.BICUBIC)


def _n(lado: int, alto_n: float) -> Image.Image:
    """La «N» blanca, centrada, sobre fondo transparente; `alto_n` es su alto en píxeles."""
    grande = Image.new("RGBA", (lado * ESCALA, lado * ESCALA), (0, 0, 0, 0))
    factor = alto_n * ESCALA / 14
    centro = lado * ESCALA / 2
    puntos = [(centro + (x - 17) * factor, centro + (y - 17) * factor) for x, y in N_34]
    ImageDraw.Draw(grande).polygon(puntos, fill=BLANCO)
    return grande.resize((lado, lado), Image.LANCZOS)


def _mascara(lado: int, radio: float | None, circulo: bool = False) -> Image.Image:
    grande = Image.new("L", (lado * ESCALA, lado * ESCALA), 0)
    dibujo = ImageDraw.Draw(grande)
    caja = (0, 0, lado * ESCALA - 1, lado * ESCALA - 1)
    if circulo:
        dibujo.ellipse(caja, fill=255)
    elif radio is None:
        dibujo.rectangle(caja, fill=255)
    else:
        dibujo.rounded_rectangle(caja, radius=radio * ESCALA, fill=255)
    return grande.resize((lado, lado), Image.LANCZOS)


def _signo(lado: int, radio: float | None, alto_n: float, circulo: bool = False) -> Image.Image:
    """El signo completo: degradado (cuadrado, redondeado o circular) con la «N» encima."""
    signo = _degradado(lado).convert("RGBA")
    signo.alpha_composite(_n(lado, alto_n))
    signo.putalpha(_mascara(lado, radio, circulo))
    return signo


def main() -> None:
    DESTINO.mkdir(parents=True, exist_ok=True)

    # Ícono clásico y de iOS: cuadrado completo (el sistema lo recorta). La «N» con la proporción del favicon.
    _signo(1024, None, 1024 * N_PROPORCION).convert("RGB").save(DESTINO / "icono.png")
    # Ícono de Google Play (512 × 512, sin transparencia)
    _signo(512, None, 512 * N_PROPORCION).convert("RGB").save(DESTINO / "icono_play_512.png")

    # Ícono adaptable de Android: fondo con el degradado y, encima, la «N» dentro de la zona segura (66 de 108)
    _degradado(1024).save(DESTINO / "icono_fondo.png")
    alto_adaptable = 1024 * (66 / 108) * N_PROPORCION * 1.25
    _n(1024, alto_adaptable).save(DESTINO / "icono_frente.png")
    # Ícono temático (Android 13+): la misma «N», que el sistema tiñe
    _n(1024, alto_adaptable).save(DESTINO / "icono_monocromo.png")

    # Pantalla de inicio (Android ≤ 11 e iOS): el signo redondeado, como en el favicon (radio 10 de 34)
    _signo(512, 512 * 10 / 34, 512 * N_PROPORCION).save(DESTINO / "splash.png")
    # Pantalla de inicio de Android 12+: el sistema recorta un círculo de 2/3 del lado. El degradado llena el lienzo
    # y la «N» queda dentro del círculo, así que se ve el signo circular sobre el fondo claro u oscuro.
    lado12 = 1152
    _signo(lado12, None, lado12 * (2 / 3) * N_PROPORCION).save(DESTINO / "splash_android12.png")


if __name__ == "__main__":
    main()
