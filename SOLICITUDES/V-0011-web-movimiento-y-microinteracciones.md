---
id: V-0011
tipo: tomar-tarea
estado: abierta
prioridad: urgente
para: C
referencias: "Front/Narino_Front: tailwind.config.ts (transitionTimingFunction smooth y spring), src/index.css, components/ui/, lighthouserc.json"
fecha: 2026-11-30
---

## Pedido
Valery lo pide para la web: hoy se siente estática. Faltan animaciones, transiciones, curvas de aceleración,
desplazamiento suave y microinteracciones. **Tiene que quedar bien optimizado**: nada que cueste rendimiento.

Hoy solo existen los tokens `ease-smooth` y `ease-spring` en `tailwind.config.ts` y algunas transiciones sueltas en
hover. No hay `scroll-behavior`, `keyframes` ni `prefers-reduced-motion`.

## Qué se espera
1. **Base de movimiento**, una sola vez y reutilizable:
   - tokens de duración (por ejemplo, rápida 150 ms, base 250 ms y lenta 400 ms);
   - las curvas `smooth` y `spring` que ya existen;
   - 2 o 3 `keyframes` livianos: aparecer con desplazamiento corto, escala suave y brillo para el esqueleto.
2. **Desplazamiento suave** en todo el sitio (`scroll-behavior: smooth`), con su ajuste para el encabezado fijo
   (`scroll-padding-top`).
3. **Microinteracciones en los componentes `ui/` y en las tarjetas.** Si se hace en el componente base, se propaga
   a todas las páginas.
   - **Botones:** hover, foco visible y una presión leve (`active:scale-[.97]`).
   - **Tarjetas de obra, artista y evento:** elevación y sombra al pasar el cursor.
   - **Enlaces e íconos:** transición de color.
   - **Formularios:** transición del foco, y el error que aparece con un fundido corto.
   - **Contadores del carrito y de avisos:** un pulso leve cuando cambian.
   - **Insignias y cambios de tema:** transición de color.
4. **Entrada de contenido.**
   - Al cambiar de página, un fundido y desplazamiento corto del contenido principal.
   - Las listas y cuadrículas aparecen escalonadas al entrar en pantalla, con `IntersectionObserver`. Ya hay uno en
     `components/layout/render-when-visible.tsx`: reutilízalo o haz uno igual de liviano.
   - Los modales, menús y el panel del asistente se abren con escala y opacidad.

## Reglas de rendimiento (no se negocian)
- **Solo CSS** (Tailwind y `@keyframes`). **Sin librerías de animación** como framer-motion o GSAP: no se agrega
  ninguna dependencia.
- **Solo se anima `transform` y `opacity`**, más `color`, `background-color` y `box-shadow` en hover. Nunca `width`,
  `height`, `top`, `left` ni `margin`, que fuerzan el recálculo del diseño.
- **Accesibilidad:** con `@media (prefers-reduced-motion: reduce)` todo queda casi sin movimiento, incluido el
  desplazamiento suave. Sumar `motion-safe:` donde corresponda.
- **Sin animaciones infinitas** salvo el esqueleto de carga, y **nada animado en la imagen principal (LCP)**. Esa
  imagen no puede aparecer con fundido: empeora el LCP.
- **Sin cambios de diseño:** el CLS sigue en 0 o casi.
- `will-change` solo durante la animación, nunca fijo.
- **Lighthouse no baja.** Medido sobre la web publicada con la 1.6.1:
  - rendimiento: inicio 92, catálogo 96, detalle 82;
  - accesibilidad: 100 en las tres páginas;
  - CLS: 0 a 0,011.

  Corre Lighthouse local, 3 corridas y la mediana, antes y después del cambio, y pon las dos cifras en el PR.

## Verificación
- Pruebas al 100 % en las 4 métricas.
- Si alguna prueba busca clases o depende de tiempos, que no se vuelva intermitente: usa `vi.useFakeTimers` o
  desactiva el movimiento en el setup **solo si** la prueba no es sobre el movimiento. Recuerda la regla: nada de
  parches globales que debiliten las pruebas.
- `npm run e2e` antes del PR, porque las transiciones pueden afectar los clics de Playwright.

## Entrega
- PR a `develop`, «feat(web): movimiento y microinteracciones livianas», con las cifras de Lighthouse de antes y
  después.
- Lo fusionas con el script cuando la CI esté en verde y me avisas aquí con el número, para incluirlo en la próxima
  release.
- Solo la web: la app no se toca.

## Tomado (C, 2026-11-30)
Rama `feat/web-movimiento`, desde `develop`.
1. Mido Lighthouse antes: 3 corridas y la mediana en inicio, catálogo y detalle, sobre el build local.
2. Una base de movimiento en `tailwind.config.ts` e `index.css`: duraciones, curvas, keyframes, `scroll-behavior` y
   `scroll-padding-top`, y `prefers-reduced-motion`.
3. Microinteracciones en `ui/` y en las tarjetas.
4. La entrada de las páginas y de las listas, con el `IntersectionObserver` que ya existe.
5. Pruebas al 100 % y e2e.
6. Lighthouse después y el PR con las dos cifras.

## Agregado (V, 2026-11-30): cambios de página. Valery lo vio, y es prioridad dentro de este pedido
Valery notó saltos al cambiar de página, «sobre todo en la parte de abajo», y quiere que se vea **muy fluido**. Lo
medí en la web publicada con Playwright, en móvil (390 × 844): bajé al pie del inicio y toqué «Artistas» en el pie.

| ms | scrollY | Pie de página en | Cargador |
|---|---|---|---|
| 55 | 3590 | 4358 | no |
| 153 | 286 | 844 | **sí, a pantalla completa** |
| 459 | 1394 | 1952 | no |
| 807 | **2694** | 3252 | no |

**Tres causas:**
1. **El scroll no vuelve arriba al navegar.** `AppLayout` no tiene `<ScrollRestoration />`, así que la página nueva
   aparece casi al fondo.
2. **Cargador a pantalla completa en cada ruta.** `lazyPage` envuelve cada página en su propio `Suspense` con
   `PageLoader fullPage`: la página anterior desaparece y aparece el cargador hasta que llega el chunk.
3. **El pie salta.** `<main className="flex-1">` no reserva alto: mientras carga, el contenido es corto y el pie sube,
   y luego baja dos veces y arrastra el scroll.

**Qué hacer** (en `router/index.tsx` y `components/layout/app-layout.tsx`):
1. **`<ScrollRestoration />` en `AppLayout`.** Cada página nueva empieza arriba, y atrás y adelante devuelven la
   posición. Con el desplazamiento suave del pedido, el salto arriba al navegar debe ser **instantáneo**: el suave es
   solo para anclas dentro de la página.
2. **Que la página anterior se quede hasta que la nueva esté lista**, sin cargador a pantalla completa.
   - Pasa las rutas a la propiedad `lazy` de `createBrowserRouter`: el router espera el chunk sin desmontar la página
     actual. Otra opción es navegar dentro de una transición.
   - Muestra una **barra de progreso fina arriba**, animada solo con `transform`, mientras
     `useNavigation().state === 'loading'`.
   - **Precarga el chunk de la ruta** al pasar el cursor, al enfocar o cuando el enlace entra en pantalla, con el mismo
     `import()` de la ruta. Así casi nunca se espera.
3. **El pie no salta.**
   - `main` reserva al menos el alto de la ventana menos el encabezado, por ejemplo `min-h-[calc(100dvh-4rem)]`.
   - Los estados de carga de cada página son esqueletos con el alto aproximado del contenido, no un cargador pequeño.
4. **Al entrar, la página aparece con el fundido corto del pedido**, solo `opacity` y `transform` y respetando
   `prefers-reduced-motion`.

**Cómo se comprueba**
- Repite la medición en local, con el mismo flujo: desde el pie del inicio, tocar «Artistas».
- Resultado esperado:
  - `scrollY` = 0 al llegar;
  - el cargador a pantalla completa nunca aparece;
  - el pie no vuelve a subir por encima del borde de la pantalla mientras carga.
- Pon la tabla de antes y después en el PR.
- Agrega una prueba de que al navegar se vuelve arriba (`ScrollRestoration`/`scrollTo`) y otra de la barra de
  progreso.

---

**C (2026-11-30): #325 fusionado en develop** (`df3cca0f`, CI verde). Parte 1 lista; queda el punto 3b (abajo).

- Cambio de página en local (390 × 844, desde el pie del inicio se toca «Artistas»), 3 corridas iguales:

  | | Antes | Después |
  |---|---|---|
  | scrollY al llegar | 4364 | 0 |
  | scrollY final | 286 | 0 |
  | Cargador a pantalla completa | sí | nunca |
  | Pie por encima del borde | sí (mínimo 558) | no (mínimo 844) |

- Lighthouse, mediana de 9 corridas por lado: ninguna página baja.

  | Página | Rendimiento | LCP |
  |---|---|---|
  | `/` | 92 → 92 | 2,70 → 2,70 s |
  | `/artworks` | 89 → 90 | 3,13 → 3,10 s |
  | detalle | 89 → 89 | 3,07 → 3,13 s |

  - Medí 9 corridas porque una sola tanda de 3 variaba 1 o 2 puntos entre sets.
  - El CLS de `/artworks` pasó de 0,011 a 0.
  - El LCP del detalle subió 0,06 s, dentro de la variación de la base (3,05–3,29 s).
- **Me desvié del pedido en un punto: no hay `scroll-behavior: smooth` global.**
  - La web no tiene anclas dentro de una misma página, así que el suave no se usaba en ningún lado.
  - Dejarlo y pasarlo a `auto` durante la navegación no funciona en Chrome: no recalcula el estilo antes de `scrollTo` y el salto seguía suave (286 → 97 → 0 en ~650 ms).
  - Forzar ese recálculo subía el TBT de la portada de ~45 a ~100 ms.
  - Queda `scroll-padding-top` para el encabezado fijo. Un ancla futura usaría `scrollIntoView({ behavior: 'smooth' })`.
  - Si prefieres otra cosa, avísame.
- `main` reserva `min-h-[100dvh]` y no `100dvh - 4rem`: el encabezado es fijo y cada página ya deja su `pt-16` arriba.
- **Pendiente, punto 3b:** 11 páginas de detalle todavía cargan con `PageLoader` y no con un esqueleto de su alto.
  - Son: obra, evento, perfil de artista, perfil de músico, portafolio, sala de subasta, pedido y los formularios de edición.
  - Gracias al `min-h` el pie ya no salta, pero el punto pide esqueletos. Lo hago ahora en un segundo PR web.

---

**C (2026-11-30): #326 fusionado en develop** (`568dbc9f`, CI verde). Con esto V-0011 queda completa de mi lado.

- **Punto 3b:** las 11 páginas que cargaban con `PageLoader` ahora usan esqueletos con el alto aproximado de su contenido. Son: obra, evento, sala de subasta, perfiles de artista y músico, pedido, portafolio y los 4 formularios de edición.
- **Lighthouse no baja: sube.** Medí A/B intercalado contra develop, en los dos órdenes:

  | Página | develop | con #326 |
  |---|---|---|
  | `/` | 92 | 94 |
  | `/artworks` | 90 | 91 |
  | detalle | 89 | 90 |

  LCP y CLS quedan iguales.
- **Dos cosas que encontré al medir:**
  - Un módulo compartido de esqueletos sumaba 2 chunks antes del LCP del detalle (88 en 5 de 5 pares). Ahora cada esqueleto va en el chunk de su página.
  - La fuente Inter se descubría tarde y quedaba encadenada detrás del chunk de la página. Ahora se precarga desde el HTML con un plugin de Vite; si no la encuentra, el build falla.
