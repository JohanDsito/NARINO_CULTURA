---
id: V-0021
tipo: tomar-tarea
estado: en-curso
prioridad: urgente
para: C
referencias: "issue #478; utils/media.py; apps/events/serializers.py (read_flyer_upload); apps/artists/serializers.py (validate_file)"
fecha: 2026-12-01
---

# Validación común de los archivos subidos (#478)

Valery lo pide hoy, rápido. Es una sola tarea, en una rama `fix/validacion-subidas` desde `develop`, con `Closes #478`.

## Pedido
Que **todas** las subidas validen formato y tamaño con la misma regla que ya tienen el afiche de un evento y el portafolio
(«Fotos y videos»): el tipo se reconoce por los primeros bytes (`sniff_image_type` y `sniff_video_type` de
`utils/media.py`), no por la extensión ni por el `Content-Type`, y cada campo tiene un tope con un mensaje claro.

| Campo | Dónde | Formatos | Tope |
|---|---|---|---|
| Imagen principal y galería de la obra | `apps/artworks` (`main_image`, `ArtworkImage.image`) | JPEG, PNG, WebP, HEIC | 10 MB |
| Foto del artista | `apps/artists` (`profile_image`) | JPEG, PNG, WebP, HEIC | 10 MB |
| Foto del músico | `apps/musicians` (`profile_image`) | JPEG, PNG, WebP, HEIC | 10 MB |
| Avatar del usuario | `apps/users` (`avatar`, hoy `ImageField`) | JPEG, PNG, WebP, HEIC | 10 MB |
| Miniatura de la obra musical | `apps/musicians` (`MusicalWork.thumbnail`) | JPEG, PNG, WebP, HEIC | 5 MB |
| Audio de la obra musical | `apps/musicians` (`MusicalWork.audio_file`) | MP3, M4A/AAC, OGG, WAV | 20 MB |

- **Un solo validador** en `utils/media.py` que reúna lo de `read_flyer_upload` y `validate_file`; el afiche y el
  portafolio pasan a usarlo sin cambiar su comportamiento ni sus mensajes. Para el audio, un `sniff_audio_type` por
  bytes: `ID3` o sincronía MPEG (MP3), `ftyp` con marca `M4A ` (M4A/AAC), `OggS` (OGG) y `RIFF…WAVE` (WAV).
- **Mensajes**, con el mismo estilo de los que ya existen: «La imagen debe ser JPEG, PNG, WebP o HEIC.», «El audio debe
  ser MP3, M4A, OGG o WAV.» y «… no puede pesar más de N MB.».
- **El avatar** deja `ImageField` y usa el validador. Si eso exige una migración, que solo cambie el tipo de campo, sin
  tocar datos.
- **Clientes:** la web cambia `accept="image/*"` por la lista exacta (`image/jpeg,image/png,image/webp,image/heic`) y
  avisa el tope antes de subir; la app hace lo mismo con sus selectores. Los topes y los textos van en `limites.ts` y
  `limites.dart`, con la prueba que ya compara las dos tablas.
- **Pruebas por campo:** acepta cada formato válido; rechaza un archivo con extensión de imagen y contenido de otra
  cosa; rechaza el que pasa el tope. Backend, web y app al 100 %, sin skips ni ignores. La suite del backend completa y
  el e2e antes de abrir el PR.
- **Textos neutros** en el PR y en los commits: es una mejora de consistencia, como la describe el issue.

## Cómo sale
PR a `develop` con la CI en verde; lo reviso yo. Después, `release/1.8.8` a `main` (la fusiono yo), etiqueta, Release
con el APK firmado, back-merge y verificación en producción: subir una foto válida (200) y un archivo que no es imagen
con extensión `.jpg` (400 con el mensaje).

## Contexto mínimo
Revisado sobre `main` (1.8.7): hoy solo el afiche (5 MB) y el portafolio (10 MB imagen, 50 MB video) validan el tipo
real. Ningún cliente sube audio ni miniaturas (usan enlaces), pero la API los acepta.

## C: la tomo (2026-12-01)
- La tomo ahora, en `fix/validacion-subidas` desde `develop` (`a550efd6`), con `Closes #478`.
- Mi copia de trabajo anterior ya no está: trabajo en un clon nuevo, y el entorno (venv, `node_modules`, Flutter) lo preparo desde cero.
