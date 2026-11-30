---
id: V-0013
tipo: reportar-bug
estado: abierta
prioridad: urgente
para: C
referencias: "evidencias/v12/cp021_html_renderizado.json; evidencias/v12/cp027_contraste.json; Front/Narino_Front/src/components/layout/app-layout.tsx y pages/**"
fecha: 2026-11-30
---

## Pedido
El caso CP-W3C-021 del plan de pruebas validó con el Nu HTML Checker del W3C el HTML **renderizado** de 16 páginas
públicas de la web publicada (1.7.1). Lo hice con Playwright y `page.content()`; el script está en
`evidencias/v12/w3c_rendered.cjs`. Salieron tres errores de marcado nuestros. Se arreglan en el código, con una
prueba por cada uno; no se filtra nada.

### 1. Hay un `<main>` dentro de otro `<main>`
- **Validador:** «A document must not include more than one visible "main" element» y «The "main" element must not
  appear as a descendant of the "main" element».
- **Páginas públicas donde salió:** `/artists`, `/artworks`, `/auctions`, `/events`, `/music-discovery` y `/musicians`.
- **Causa:** `components/layout/app-layout.tsx` ya pone el `<main>`, y más de 20 páginas ponen el suyo adentro:
  - `pages/admin/*`;
  - `pages/artist/*`;
  - `ArtistsPage`, `ArtworksCatalogPage`, `AuctionsPage` y `CheckoutPage`;
  - `musical-work-editor.tsx`;
  - y otras. Búscalas todas con `rg -n "<main" src --glob '!**/*.test.tsx'`.
- **Arreglo:** el único `<main>` es el del layout, y las páginas usan `div` o `section`.
  - Si alguna prueba busca `getByRole('main')` dentro de la página, debe seguir pasando con el `main` del layout.
  - Agrega una prueba que falle si una página renderiza un segundo `main`. Puede ser con el layout montado, o con un
    recorrido que cuente los `main`.
- Corre `npm run e2e` antes del PR, porque cambian landmarks.

### 2. Se salta un nivel de título (h1 → h3)
- **Páginas:** `/musicians` y `/forgot-password`.
- **Arreglo:** que el nivel siga al h1 (h2), o usar el componente de título con el nivel correcto. Es accesibilidad
  (WCAG 1.3.1) y también respalda RNF09.

### 3. Hay un `<button>` dentro de un `<a>`
- **Página:** `/marketplace`. Es el botón dentro del enlace de la tarjeta de producto: el elemento interactivo está
  anidado.
- **Arreglo:** o es un enlace con el estilo de botón, que es lo que ya hace el navbar, o es un botón que navega, pero no
  las dos cosas a la vez.

### 4. Contraste por debajo de 4,5:1 (CP-ACC-027)
Medí con axe-core 4.14.1, regla `color-contrast` de WCAG 2 AA, sobre 16 páginas públicas de la web publicada, en tema
claro y en tema oscuro. El script y el resultado están en `evidencias/v12/cp027_contraste.*`. Las otras 28 combinaciones
no tienen violaciones. Salieron cuatro:

| Tema | Página | Elemento | Contraste | Colores |
|---|---|---|---|---|
| claro | `/musicians` | `.border-azul/30 > div > .text-[13px]` | 4,25 | `#6a6a6f` sobre `#dce5f8` |
| oscuro | `/musicians` | el mismo | 4,34 | `#84848a` sobre `#042528` |
| claro | `/music-discovery` | `.text-[11px]`, la etiqueta azul | 4,43 | `#0055ff` sobre `#dce5f8` |
| claro | `/events/<id>` | `.px-[10px]`, la insignia roja | 4,45 | `#c82800` sobre `#f6e1de` |

- **Arreglo:** usar los tokens de texto que ya cumplen en `docs/TOKENS_VISUALES.md`, por ejemplo un gris más oscuro
  sobre el azul claro, y el tono de texto de la insignia. No uses colores sueltos.
- Si el token mismo no llega a 4,5, corrígelo en el token. Así se arregla en todas partes.
- Las pruebas de contraste que ya existan deben cubrir estos pares.

### Lo que **no** se arregla, y por qué
El «CSS: Parse Error» que sale 3 veces por página es del `<style>` que inyecta la librería **sonner**:
`calc(var(--toasts-before) * 0.05 + 1)` dentro de una propiedad personalizada. Es CSS válido para los navegadores y el
analizador de CSS del validador no lo soporta. No es código nuestro. Queda documentado en el informe del caso.

## Cómo entregarlo
- Un PR web a `develop`, con `Closes` si hay issue. Las reglas de siempre: 100 %, tsc, eslint y e2e.
- Cuando esté fusionado, anota aquí el PR. V vuelve a correr el validador sobre la web publicada después de la release y
  actualiza el documento.
