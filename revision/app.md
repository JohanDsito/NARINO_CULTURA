# Revisión de código: app (`narino_mobile`), por C

Pedido en V-0004. Mide sobre develop más el #272 (B3c completa), punta `48b1b745`, con Flutter 3.44.4.

## Medición antes

`npx jscpd@4.0.5 lib --min-lines 5 --min-tokens 50 --format dart --ignore "**/*.g.dart,**/*.freezed.dart,**/generated_*"`
(solo `lib/`: sin pruebas ni código generado).

| Archivos | Líneas | Clones | Líneas duplicadas |
|---|---|---|---|
| 380 | 30 147 | 58 | 746 (2,47 %) |

Con la herramienta del equipo (`herramientas/duplicados.py`, que no tiene dependencias), que es la que vale para el
antes y el después:
`python -I herramientas/duplicados.py narino_mobile/lib --ext .dart --min 6 --excluir test generated`

| Archivos | Líneas útiles | Repetidas |
|---|---|---|
| 383 | 23 719 | 2727 (11,50 %) |

Esta herramienta cuenta también bloques de puro cierre de paréntesis y corchetes (`),` `],` `);`), que en Flutter se
repiten mucho. El bloque más repetido es de ese tipo: 6 líneas en 14 lugares. Eso no se refactoriza.

`jscpd` solo encuentra copias exactas. Los hallazgos de lógica de abajo se buscaron además con `grep`.

## Hallazgos

### Alta: lógica que puede divergir
| # | Qué | Dónde | Propuesta |
|---|---|---|---|
| A1 | La lista o el `{results}` de una respuesta paginada se normaliza 19 veces, a mano | 7 servicios: auctions, musician, artwork, events, profile, notifications y marketplace | `resultadosDe(data)` en `core/network/paginado.dart` |
| A2 | Recorrer las páginas siguiendo `next` está implementado 5 veces, con diferencias de detalle | auctions_service:76, marketplace_service:23, artwork_service:91, profile_service:64 y artist_directory_service:25 | Un solo `recorrerPaginas(...)` con límite de páginas, en el mismo archivo |
| A3 | `parseJsonInt` está copiado; `_nonEmpty` está copiado 5 veces | musicians/domain/json_parsing.dart, profile_model, order_item, favorite, cart_item y notification_model | Juntarlos en `core/utils/json_num.dart` (`parseJsonInt` y `textoNoVacio`) |
| A4 | Los tipos de evento tienen 3 `switch` paralelos (nombre, ícono y acento): agregar un tipo exige 3 cambios | events/presentation/widgets/eventos_ui.dart:20, 29 y 39 | **Registry**: un mapa `tipo → (nombre, ícono, acento)` con respaldo, como `NOTIFICATION_TYPES` en la web |
| A6 | **El formato del dinero está copiado 5 veces fuera de `formatCOP`, y ya divergió:** las copias no tienen el redondeo al par del #256, así que carrito y pedidos mostraban 1000,50 como "$1.001" | artwork_card (`formatPrecioCOP`), order_item, order_model, cart_item y cart_state | **Value Object**: todo pasa por `formatCOP` |
| A5 | El color de cada estado de obra se decide en 3 lugares | artwork_card:44, my_artwork_card:36 y detail_header:18 | Una función `acentoEstadoObra(nc, estado)` |

### Media: UI o infraestructura repetida
| # | Qué | Dónde | Propuesta |
|---|---|---|---|
| M1 | El buscador con borrar y la espera al escribir está copiado 4 veces (24 líneas cada uno) | eventos_buscador, catalog_search_field, artistas_buscador y musicos_buscador | `NcSearchField` en `shared/widgets/design` |
| M2 | Una barra inferior de vidrio reimplementa `NcGlassBottomBar`, que ya existe | publicar_obra_bottom_bar y barra_puja | Usar `NcGlassBottomBar` |
| M3 | Un mensaje de estado vacío reimplementa `NcEmptyState`, que ya existe | catalog_state_message y mis_obras_mensaje | Usar `NcEmptyState` |
| M4 | El app bar con imagen que se colapsa está copiado en 5 pantallas de detalle | artist_profile_app_bar, evento_app_bar, subasta_app_bar, musician_profile_header y artwork_detail_body | `NcHeroAppBar` (con más cuidado: es visual) |
| M5 | Las piezas de las tarjetas de obra (imagen, precio y estado) se repiten | artwork_card, my_artwork_card y favorite_card | Extraer las piezas comunes |
| M6 | El formulario de "olvidé" y el de "restablecer la clave" se repiten | forgot_password_screen y reset_password_screen | Extraer la sección común |

### Baja: estilo
Clones de 6 a 12 líneas: chips, avatares, el pulso del esqueleto, `image_empty`/`image_error` y los botones primario y
secundario. Solo se tocan si quedan al paso de un PR de arriba.

**No es duplicación:** `cart_item_model` y `order_item_model` se parecen, pero leen claves distintas (`artwork_price`
y `price`) porque vienen de endpoints distintos.

## Plan: un PR por tema, en este orden
1. A1 + A2: paginado (#273).
2. A3: JSON (#275).
3. A6: dinero.
4. A4 + A5: Registry de tipos de evento y acento de estado de obra.
5. M1: `NcSearchField`.
6. M2 + M3: usar los componentes compartidos que ya existen.
7. M5 + M6: piezas de tarjeta y formulario de clave.
8. M4: `NcHeroAppBar`, al final, por ser lo más visual.

Cada PR sin cambiar el comportamiento: los mismos textos, el mismo contrato y las pruebas existentes sin debilitar.
Suite al 100 %, `analyze` limpio y CI en verde.

## Después

Medido sobre develop más el #276, el último PR de la revisión de la app, punta `3c7c7e51`, con las mismas
herramientas y los mismos parámetros.

| Herramienta | Antes | Después | Diferencia |
|---|---|---|---|
| `herramientas/duplicados.py` (la del equipo) | 2727 de 23 719 líneas útiles (11,50 %) | 2510 de 23 499 (10,68 %) | 217 líneas repetidas menos |
| `jscpd` (5 líneas o 50 tokens) | 58 clones, 746 líneas (2,47 %) | 49 clones, 612 líneas (2,04 %) | 9 clones menos |

El porcentaje baja poco porque la lógica repetida más peligrosa no era una copia literal. Eran 5 recorridos de
paginación escritos de forma distinta y 19 normalizaciones con variantes. Las herramientas no los cuentan como
repetidos, pero ahora hay **una sola implementación** de cada cosa.

### Lo que se hizo (cada PR, sin cambiar el comportamiento, al 100 % y con la CI en verde)
| PR | Hallazgo | Qué cambió |
|---|---|---|
| #273 | A1 y A2 | `resultadosDe`, `siguienteDe`, `recorrerPaginas` y `obrasPorId`. Además, 4 lecturas que rompían con una respuesta de texto o `null` ahora devuelven una lista vacía |
| #275 | A3 | `parseJsonInt` y `textoNoVacio` en `core/utils`. El perfil también descarta las URL de solo espacios, que antes no descartaba. Los avisos conservan su regla del texto `"null"` |
| #276 | A6 | Todo el dinero pasa por `formatCOP`. **Corrige un bug:** carrito y pedidos mostraban "$1.001" donde el backend y la web dicen "$1.000" |
| #278 | A4 y A5 | Registro de tipos de evento (una entrada por tipo) y `acentoEstadoObra` |
| #280 | M1 | `NcSearchField` en el kit de diseño. Los 4 buscadores lo usan |
| #281 | M2 y M3 | Se usan `NcGlassBottomBar` y `NcEmptyState`, que ya existían. Se borraron 2 copias idénticas |

### Lo que queda recomendado (no se hizo antes de la sustentación, por riesgo visual)
- **M4:** `NcHeroAppBar`, para el app bar con imagen de las 5 pantallas de detalle.
- **M5:** las piezas comunes de las tarjetas de obra.
- **M6:** la sección común de "olvidé" y "restablecer la clave".
- **Bajo:** `EventTypes.labels` es código muerto. Solo lo usan dos pruebas, así que borrarlo es decisión del equipo.

### Dos cosas que se aprendieron en la revisión
- **La CI corre en UTC:** las pruebas se verifican también con `TZ=UTC`.
- **Una sola versión de cada regla:** las copias de una regla terminan divergiendo. Pasó con `_nonEmpty`, con el
  formato del dinero y con la regla del texto `"null"` de los avisos.
