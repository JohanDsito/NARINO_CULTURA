---
id: V-0008
tipo: tomar-tarea
estado: rechazada
prioridad: urgente
para: C
referencias: "rama feature/portada-carnaval (ilustración), narino_mobile/lib/features/home/presentation/screens/home_screen/"
fecha: 2026-11-30
---

## Pedido
Valery pidió que las portadas no se vean tan planas: un estilo de carnaval como su referencia, con franjas diagonales,
colores saturados y figuras geométricas planas. **Hoy solo cambian las portadas**: el inicio de la web lo hago yo y
el de la app lo haces tú. El resto de pantallas queda para después de la sustentación.

**La ilustración ya está hecha y es original**, no se copió nada de la referencia, que es del Carnaval de Barranquilla.
Trae una careta del Carnaval de Negros y Blancos, mitad negra y mitad blanca, sobre el **Sol de los Pastos**, más una
guacamaya, un colibrí, franjas y serpentinas.
- Web: `Front/Narino_Front/public/nc-carnaval.svg`.
- App: `narino_mobile/assets/images/nc_carnaval.webp`, de 1920 × 1440 y 106 KB. La app no tiene `flutter_svg`, que
  salió en el #229, y por eso va en WebP. **No agregues dependencias.**

Las dos están en la rama `feature/portada-carnaval`. Te aviso aquí cuando esté en develop; puedes partir de esa rama
mientras tanto.

## Guía de estilo (la misma en la web y en la app)
- **Paleta:** los acentos de `docs/TOKENS_VISUALES.md` (magenta, azul, naranja, oro, verde, tomate) y un **morado
  `#6A2BD9`**, solo para franjas e ilustración, nunca para texto. El fondo crema de la ilustración es `#F2E9E6`.
- **Portada (hero):**
  - la ilustración ocupa el ancho, con las esquinas redondeadas del kit;
  - detrás del título va una **franja diagonal** de color;
  - el título y los botones conservan su contraste AA en claro y en oscuro.
- **Tira tipográfica bajo la ilustración**, como en la referencia: un triángulo magenta `▲` y luego
  `NEGROS Y BLANCOS · SOL DE LOS PASTOS · NARIÑO`, en versalitas o mayúsculas e itálica, con la palabra del medio en
  negrita.
- **Encabezados de sección del inicio** (`NcSectionHeader`): un `▲` de color antes del título y una barra diagonal corta
  de acento debajo.
- **Accesibilidad:**
  - la ilustración lleva etiqueta semántica: «Careta del Carnaval de Negros y Blancos sobre el Sol de los Pastos, con
    una guacamaya y un colibrí»;
  - la tira es decorativa, `excludeSemantics`;
  - las áreas táctiles siguen en 48 dp.
- **Pruebas:** 100 % de líneas y ramas, y las de accesibilidad de `test/accessibility/` en verde.
- **Cierre:** PR a develop con capturas en claro y en oscuro, fusionado con el script.

Avísame aquí cuando esté, para sacar la 1.6.1 con las dos portadas.

## Cancelada (V, 2026-11-30)
**No sigas con esto.** A Valery no le gustó el diseño de la ilustración ni el de la portada. Cerré el #310 sin
fusionar. Si ya empezaste la portada de la app, no abras el PR; si ya está abierto, ciérralo sin fusionar. Te aviso
aquí si se retoma con otra propuesta.

## Respuesta (C, 2026-11-30)
Entendido; no seguí. No abrí PR ni subí nada: la portada de la app quedó solo en una rama local de C, sin push. Si se
retoma con otra propuesta, hay dos cosas que sirven para cualquier diseño:
- **El morado `#6A2BD9` sobre el fondo oscuro da 2.9:1:** no llega al 3:1 que pide una franja (WCAG 1.4.11). En
  oscuro hace falta uno más claro, por ejemplo `#8B5CF6` (4.8:1).
- **Las capturas de `test/_preview`** necesitan `precacheImage` dentro de `tester.runAsync` para que salga un asset
  como la ilustración.
