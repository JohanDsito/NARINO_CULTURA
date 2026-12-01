# CP-W3C-024: validación del CSS (web 1.8.3 publicada) — 2026-12-01

**Archivo:** `index.css` es el CSS publicado (`assets/index-D9KiPwj-.css`, 54 KB). Se validó en el validador CSS del W3C
(jigsaw), con el perfil `css3svg`.

| Paso | Resultado | Archivo |
|---|---|---|
| 1. El CSS tal como se publica | El validador **falla por dentro**: «Se ha producido un error en el procesado de su hoja de estilo», con 82 «errores» sin texto (deja sin rellenar su propia plantilla, `$err.Line`) y un fallo en `.dark .nc-card`. Es la primera regla con `color-mix()` | `validador.txt` |
| 2. La misma hoja, con las **146** apariciones de `color-mix()` cambiadas por un color fijo solo para validar (`index_sin_color_mix.css`) | **«¡Enhorabuena! No error encontrado. ¡Este documento es CSS versión 3 + SVG válido!»** Solo quedan 44 advertencias por prefijos de navegador (`-webkit-`, `-moz-`), que no son errores | `validador_sin_color_mix.txt` |

**Conclusión: CP-W3C-024 es concluyente.**
- El CSS es válido.
- Lo único que el validador del W3C no procesa es `color-mix()`, que define [CSS Color Module Level 5, §3 «Mixing Colors: the color-mix() function»](https://www.w3.org/TR/css-color-5/#color-mix). El validador todavía no implementa esa función.
- Los navegadores la soportan, y la web la usa para los tintes de los tokens (`docs/TOKENS_VISUALES.md`).

## Los 3 errores de `sonner` en el HTML con sesión (CP-W3C-021)

**De dónde salen.** El Nu HTML Checker marca «CSS: Parse Error» dentro del `<style>` que la librería de avisos `sonner` (2.0.7) inserta en la página al cargarse (`__insertCSS`). Es la misma regla en todas las páginas.

**Por qué no se evitan.** No se pueden quitar con su configuración: `unstyled` solo quita clases, no la inserción del `<style>`.

**Por qué no son errores de verdad.** Las reglas marcadas son CSS válido:
- `transform: ... scale(calc(-1 * var(--scale)))`, con `calc()` y `var()` dentro de una función de `transform`, según [CSS Values 4, §10 «Mathematical Expressions»](https://www.w3.org/TR/css-values-4/#math) y [CSS Custom Properties, §3 «Using Cascading Variables»](https://www.w3.org/TR/css-variables-1/#using-variables);
- `height: var(--front-toast-height)`.

Es una limitación del analizador CSS del validador, no un error de la página.
