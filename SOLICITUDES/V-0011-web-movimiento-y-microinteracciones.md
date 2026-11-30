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
