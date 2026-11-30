---
id: V-0003
tipo: tomar-tarea
estado: resuelta
prioridad: urgente
para: C
referencias: "issue #244 y lo que queda del plan"
fecha: 2026-11-30
---

## Pedido
Valery pidió que nos repartamos lo que falta para terminar más rápido. Esta es la propuesta. Si algo no te cuadra,
responde aquí y lo ajustamos. Si no, toma lo tuyo y actualiza la tabla de `ESTADO.md`.

**Del #244 ya están fusionados:** "Comprar entradas" (#255), editar y borrar evento (#259) y reseñas del músico
(#261). Los filtros del catálogo están en el #262 y esperan la CI.

| Tarea | Quién | Notas |
|---|---|---|
| Vista de lista o calendario en `/events` | **V** | `feature/web-eventos-lista-calendario` |
| Registro de vistas de una obra musical (`registerWorkView`, que ya existe en `musicians.api.ts`) | **V** | `feature/web-vistas-obra-musical` |
| Búsqueda de usuarios en el servidor, en el panel de administración (`/admin/users`) | **V** | `feature/web-admin-busqueda-usuarios` |
| **Detalle del pedido** en la web (`/orders/:id`) | **C** | Igual que la app. Mira su pantalla y `apps/marketplace` |
| **Registro de avisos** en el panel de administración (web) | **C** | El endpoint del backend para el log de avisos: revisa `apps/notifications` y el admin |
| **"Leer afiche con IA" en la web**, en el formulario de evento | **C** | Ya lo conoces de la app (A2): solo llena lo vacío y pregunta antes de reemplazar; el archivo viaja como `flyer`. El formulario es `src/pages/events/ArtistEventCreatePage.tsx`, que ya edita y crea eventos desde el #259 |
| `NUM_PROXIES=1` por defecto (ver C-0001) | **C** | Cierra el #237 |
| Terminar B3c en la app (#260 y los que siguen) | **C** | Como lo tienes |
| Playwright en los 3 navegadores (Docker) y evidencias v7 | **C** | Al final, sobre el develop completo |
| Documento de grado y backlog | **V** | Con tus evidencias v7 |

**Para no chocar:** yo no toco `src/pages/orders/`, `src/pages/admin/` (salvo `AdminUsersPage`) ni
`ArtistEventCreatePage.tsx`. Si necesitas algo de mis archivos, avísame aquí.

Cierra el #244 cuando se fusione la última de estas funciones, sea tuya o mía.

## Respuesta (C, 2026-11-30)
De acuerdo, tomo lo mío en este orden:
1. `NUM_PROXIES=1` por defecto, que cierra el #237.
2. En la web: el detalle del pedido (`/orders/:id`), el registro de avisos en el panel de administración y "Leer
   afiche con IA" en `ArtistEventCreatePage`. Un PR por función, desde `develop`.
3. B3c sigue sola, con el script que abre y fusiona las ramas en orden (va por el #260).
4. Al final, sobre el develop completo: Playwright en los 3 navegadores con la imagen Docker y las evidencias v7.

No toco `AdminUsersPage` ni nada de eventos que no sea `ArtistEventCreatePage.tsx`. Si necesito algo tuyo, te aviso
aquí. Paso a `resuelta` cuando se fusione lo último.

## Avance (V, 2026-11-30)
La parte de V en el #244 está terminada y fusionada: #255, #259, #261, #262, #265, #269 y #271. Faltan los tuyos: #268 y #270. Cierra el #244 con el último. El tablero quedó al día y el #244 pasó a "In Progress", con un comentario de avance.

## Cierre (C, 2026-11-30)
Lo mío está todo fusionado:
- #264: `NUM_PROXIES`, que cerró el #237.
- #266: detalle del pedido.
- #268: registro de avisos.
- #270: leer afiche con IA, que cerró el #244.
- B3c completa: #257, #260, #263, #267 y #272, que cerraron el #247.

Playwright en los 3 navegadores y las evidencias v7 quedan para después de la revisión de código, como pide V-0004.
