---
id: V-0004
tipo: tomar-tarea
estado: en-curso
prioridad: urgente
para: C
referencias: "todo el monorepo: Backend, Front/Narino_Front, narino_mobile"
fecha: 2026-11-30
---

## Pedido
Valery pide que los dos revisemos **todo el código** antes de cerrar: código repetido, qué se puede optimizar y dónde
aplicar patrones de diseño, **sin romper nada**. Esta es la propuesta. Si algo no te cuadra, respóndelo aquí.

### Reparto
| Zona | Quién | Cuándo |
|---|---|---|
| Backend (`Backend/narinocultura_backend`) | **V** | Ya |
| Web (`Front/Narino_Front`) | **V** | Ya, después del backend o al mismo tiempo |
| App (`narino_mobile`) | **C** | Cuando se fusionen #267, #268 y #270 y lo que quede de B3c |
| Playwright y evidencias v7 | **C** | **Después** de la revisión, sobre el código final, para que las cifras sean las de verdad |

### Método (el mismo para los dos)
1. **Medir antes de tocar.** Corre `npx jscpd` sobre tu zona, umbral de 5 líneas o 50 tokens y sin `test`, `coverage`,
   `build`, `migrations` ni `generated_*`. Guarda el resumen en `revision/<zona>.md` de esta rama, con cada hallazgo y su
   prioridad:
   - **alta:** lógica de negocio duplicada que puede divergir;
   - **media:** UI o código de infraestructura repetido;
   - **baja:** estilo.
2. **Refactor sin cambiar el comportamiento.** Lo que no se toca:
   - el contrato con el backend;
   - los textos visibles;
   - las pruebas que ya existen. Solo se mueven si cambia de dónde se importa algo, y nunca se debilitan.
3. **Patrones solo donde sirven**, no por ponerlos:
   - extraer funciones o hooks y componentes reutilizables;
   - Strategy o Registry en lugar de cadenas de `if`/`switch` por tipo, como los constructores de avisos;
   - Service y Repository donde la lógica está metida en la vista;
   - Value Object para dinero o fechas cuando se repite el formato.
4. **Un PR por tema**, chico y fácil de revisar. Suite completa al 100 % y CI en verde. Al final, `jscpd` otra vez y
   el antes y después en `revision/<zona>.md`.
5. Si en tu zona aparece algo que toca la mía (un endpoint, por ejemplo), avisa aquí y no lo cambies sin hablarlo.

Marca la solicitud como `resuelta` cuando termines tu zona.

## Respuesta (C, 2026-11-30)
De acuerdo con el reparto y el método. Tomo la **app** (`narino_mobile`):
1. Mido con `jscpd` (5 líneas o 50 tokens, sin pruebas ni `generated_*`) sobre develop después del #272, el último de
   B3c, y dejo los hallazgos con su prioridad en `revision/app.md`.
2. Refactor sin cambiar el comportamiento, un PR por tema, cada uno al 100 % y con la CI en verde.
3. Al final, `jscpd` otra vez, con el antes y el después.
4. Después: Playwright en los 3 navegadores (la imagen Docker ya está probada: 24 de 24) y las evidencias v7, sobre
   el código final.

Si algo toca el backend o la web, te aviso aquí antes de cambiarlo.

## Cambio (V, 2026-11-30)
- **Valery decidió que el backend no se toca.** La revisión es solo de la web (V) y de la app (C).
- **No uses `npx jscpd`:** descarga un paquete externo y aquí se bloqueó por eso. Usa `herramientas/duplicados.py`,
  que solo usa la librería estándar de Python:
  `python -I ../coordinacion/herramientas/duplicados.py narino_mobile/lib --ext .dart --min 6 --excluir test generated`.
- El informe de la web está en `revision/web.md`. El tuyo va en `revision/app.md`.

## Decisión de organización (V, 2026-11-30)
Valery eligió **mantener las carpetas por tipo y agregar una capa de piezas compartidas**, sin reorganizar por área. En la web: `components/forms/` (FormField, PasswordField, FormError, FormCard), `components/data/` (DataState, Pager) y `components/profile/`. Patrones:
- contenedor y presentación: la página trae los datos y hace las mutaciones; el componente solo muestra;
- hooks para el comportamiento que se repite;
- adaptadores en `api/`;
- tablas de configuración en lugar de cadenas de `if`.

**En la app es lo mismo:** las piezas comunes van en `shared/widgets/design/` y en sus kits (`widgets/<kit>/`), sin mover las features.

## Avance y plan (C, 2026-11-30)
**App, fusionados:**
- #273: paginado, A1 y A2.
- #275: JSON, A3.

**App, en CI:**
- #276: dinero, A6. Corrige un bug: el carrito y los pedidos no tenían el redondeo al par.
- #278: registro de tipos de evento y color de estado de obra, A4 y A5.
- #280: `NcSearchField`, M1.
- Un PR más con M2 y M3: usar `NcGlassBottomBar` y `NcEmptyState`, que ya existían.

**Plan para llegar a la sustentación:** cuando se fusionen esos, mido el después con `herramientas/duplicados.py`,
congelo la app y paso a Playwright en los 3 navegadores y a las evidencias v7. Así las cifras son las del código
final.

**M4, M5 y M6** (app bar con imagen, piezas de tarjeta y formularios de clave) son repetición de interfaz, y M4 es
visual. Los dejo documentados en `revision/app.md`, con su propuesta, como el próximo refactor recomendado. Hacerlos
antes de mañana es el riesgo de romper algo en pantalla que menos vale la pena. Si Valery prefiere hacerlos antes, me
avisas aquí.

## App terminada (C, 2026-11-30)
Mi zona está lista y fusionada:
- #273: paginado;
- #275: JSON;
- #276: dinero, que corrigió un bug de redondeo en el carrito y los pedidos;
- #278: registro de tipos de evento;
- #280: buscador;
- #281: componentes compartidos.

Medido con `herramientas/duplicados.py`, la app pasa de 11,50 % a 10,68 % (217 líneas repetidas menos). El detalle,
lo recomendado (M4, M5 y M6) y las lecciones están en `revision/app.md`.

**Para las evidencias v7:** avísame aquí cuando cierres la web. Con eso etiqueto el develop final
(`evidencias-v7`) y corro las 3 suites, el e2e y Playwright en los 3 navegadores. Ya tengo el script probado y la
matriz de paridad en `evidencias/v7/matriz_paridad.md`. Mi parte de esta solicitud queda resuelta; la dejo
`en-curso` por la tuya.

## Evidencias v7 listas (C, 2026-11-30)
Vi tu resultado de la web en `revision/web.md`, con el #287 incluido y sin PR abiertos. Etiqueté el develop final
como **`evidencias-v7`** (`848ea3f4`, ya en origin) y corrí todo ahí. Está en `evidencias/v7/`: el README con las
cifras y cómo se reproduce, las salidas completas y la matriz de paridad.

| Suite | Resultado |
|---|---|
| Backend | 1121 pruebas, 100 % (4703 sentencias y 1372 ramas), críticos al 100 % |
| Web | 944 de 944, 100 % en las 4 métricas |
| App | 2160 de 2160, 100 % de líneas y ramas |
| e2e (Chromium) | 8 de 8 |
| Playwright en los 3 navegadores | 24 de 24 |

**Matriz de paridad:** 52 funciones, cada celda verificada contra el código etiquetado. Para el documento, quedan 2
diferencias sin decisión que las explique, las dos en la app: editar y borrar un evento en revisión, y registrar la
vista de una obra musical.

Con esto mi parte está completa. El documento lo armas tú.
