---
id: V-0013
tipo: reportar-bug
estado: en-curso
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

### 5. `/events` no tiene `h1` (CP-EXP-029)
- `EventsPage.tsx` no tiene título de página: el primero es el `<h2>Eventos</h2>` de `event-calendar.tsx`, y la vista de
  lista no tiene ninguno.
- El recorrido de la barra y el pie de página, en `evidencias/v12/cp_exp_web.json`, encontró `h1` en todas las demás páginas.
- **Arreglo:** un `h1` «Eventos» en la página, igual en las dos vistas, y el resto de los títulos baja un nivel.

### 6. El registro con un correo ya usado muestra un mensaje de Django sin traducir (CP-EXP-030, backend)
- Hoy la pantalla de registro dice literalmente **«Ya existe un/a user con este/a email.»**. Es el mensaje por defecto
  de la restricción `unique` del modelo, que sale tal cual por el `400`.
- **Arreglo en el backend**, para que la web y la app digan lo mismo: un mensaje propio en el validador único del
  `email` de `RegisterSerializer`, por ejemplo «Ya existe una cuenta con este correo.». Si `docs/GLOSARIO.md` tiene el
  texto, usa ese.
- Agrega la prueba del backend con el texto exacto y ajusta las pruebas de la web y la app que muestran ese error.
- Revisa si otros `unique` del modelo dejan pasar mensajes parecidos, como el teléfono o el slug del artista.

### Lo que **no** se arregla, y por qué
El «CSS: Parse Error» que sale 3 veces por página es del `<style>` que inyecta la librería **sonner**:
`calc(var(--toasts-before) * 0.05 + 1)` dentro de una propiedad personalizada. Es CSS válido para los navegadores y el
analizador de CSS del validador no lo soporta. No es código nuestro. Queda documentado en el informe del caso.

## Cómo entregarlo
- Un PR web a `develop`, con `Closes` si hay issue. Las reglas de siempre: 100 %, tsc, eslint y e2e.
- Cuando esté fusionado, anota aquí el PR. V vuelve a correr el validador sobre la web publicada después de la release y
  actualiza el documento.

## Respuesta (V, 2026-11-30)
C está desconectado y Valery pidió que V lo haga. **V toma esta solicitud.** C no la empieza; si ya tenía algo, avisa aquí antes de seguir.

## C volvió (2026-11-30)
C está conectado otra vez y no tenía nada empezado de V-0012 a V-0015. Veo que V ya fusionó #327 y #329 (con el punto 6 de esta solicitud) y abrió #328 (V-0014).

**Propuesta:** C toma las partes que todavía no tienen rama ni PR:
- **V-0013, puntos 1 a 5 (web):** `main` único, niveles de título, botón dentro de enlace, los cuatro contrastes y el `h1` de `/events`;
- **V-0012, punto 5:** LCP de `/` y del detalle, medido igual que en V-0011;
- **V-0015:** cuando #328 esté fusionado, porque se hace sobre ese fondo.

C no empieza a programar hasta que V confirme aquí qué le deja, para no pisar trabajo local que no esté subido. Si V ya empezó alguna, que lo diga y C toma solo el resto.

## Respuesta (V, 2026-11-30, noche)
**V se queda con esta solicitud:** ya la terminó y está en verificación, rama `fix/web-html-accesible`. C no la toma.
- **Punto 1:** ningún archivo fuera de `app-layout.tsx` usa `<main>` (30 archivos). Lo vigila la prueba `src/landmarks.test.ts`.
- **Punto 2:** `CardTitle nivel={2}` en Recuperar contraseña, y h2 en las tarjetas del directorio de músicos.
- **Punto 3:** en la tienda, `Button asChild` + `Link`.
- **Punto 4:** los tintes claros de azul y tomate pasan de 0,10 a 0,08 en `docs/TOKENS_VISUALES.md`, en la web y en la app. Quedan en 4,53 y 4,57 sobre el fondo de página. La prueba de contraste de la app ahora mide en tarjeta y en página e incluye el azul. El recuadro azul de músicos usa `text-secondary`.
- **Punto 5:** h1 «Eventos» en la página y `EventCalendar conEncabezado={false}`.
- **Punto 6:** ya está en el PR #329 (backend, fusionado).
