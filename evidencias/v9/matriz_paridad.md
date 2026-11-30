# Matriz de paridad v9: web, app y backend por función

Hecha por C el 2026-11-30 y verificada sobre la etiqueta **`evidencias-v9`** (`98728083`), la misma de las cifras de las
suites. Parte de la matriz v8 (`evidencias-v8`, `9e04c476`) y suma el backlog final (V-0007):
- **RF31, recomendaciones:** backend en el #297; web y app en el #300.
- **RF34, crear cuentas desde el panel:** #302.
- **«Fotos y videos», el portafolio multimedia (#70):** #298.
- **Rendimiento (#152):** caché de los listados públicos en el #299 y `/admin/users/` paginado en el #303.
- **RF25:** la prueba del marcador del mapa de la app, en el #301.
- **El documento técnico:** #292.

**Método:**
- Se partió de la tabla B de `referencia/COMPARACION_WEB_APP_BACKEND.md`, tomada antes de la paridad.
- Cada celda que no estaba "completo" se volvió a buscar en el código de `develop`: la llamada real en la pantalla, el
  componente o el hook, sin contar `api/` ni las pruebas.
- No se marcó nada como completo solo porque un PR lo dijera.

**Estados:**
- **completo:** pantalla y llamada al backend;
- **por decisión:** existe solo en un cliente porque así se decidió (ESTADO.md §3);
- **falta:** existe en un cliente y no en el otro, sin decisión que lo explique;
- **solo API:** el endpoint existe pero ningún cliente lo usa.

## Matriz

| Área | Función | Backend | Web | App | Cómo se cerró / nota |
|---|---|---|---|---|---|
| Cuenta | Registro (nombre, apellido, teléfono, clave NIST de 8 a 128) | POST auth/register/ | completo | completo | #250 (web), #251 (app) |
| Cuenta | Consentimiento de la política | `accept_privacy_policy` | completo | completo | La app no envía sin la casilla (`register_screen.dart:120`, con prueba) |
| Cuenta | Verificación de correo | POST auth/verify-email/ | completo `/verify-email` | por decisión | El enlace del correo abre la web |
| Cuenta | Reenviar verificación | POST auth/resend-verification/ | completo | completo | Web: #250 (`resend-verification-button.tsx`) |
| Cuenta | Login, refresco y cierre de sesión | auth/login, token/refresh, logout | completo | completo | |
| Cuenta | Recuperar clave (solicitud) | POST auth/password-reset/ | completo | completo | |
| Cuenta | Restablecer clave (confirmar) | POST auth/password-reset/confirm/ | completo (enlace) | completo (código) | App: pantalla "Tengo un código", #251. Por decisión: enlace en la web, código en la app |
| Cuenta | Cambio de clave con tokens nuevos | PATCH users/me/password/ | completo | completo | #250 y #251; los tokens nuevos se guardan una vez (#248 + #250) |
| Cuenta | Borrar cuenta | DELETE auth/delete-account/ | completo | completo | |
| Perfil | Ver y editar perfil propio | users/me/ | completo | completo | |
| Perfil | Perfil de artista y de músico | artists/, musicians/ | completo | completo | |
| Perfil | «Fotos y videos»: subir, editar, ordenar y borrar; verlo en el perfil público (#70) | artists/me/portfolio/, artists/{slug}/portfolio/ | completo | completo | #298 |
| Catálogo | Catálogo y búsqueda | GET artworks/ | completo | completo | |
| Catálogo | Filtros (técnica, precio y orden) | GET artworks/?technique&price_min&ordering | completo | completo | Web: #262 (`catalog-filters.tsx`) |
| Catálogo | Detalle de obra | GET artworks/{id}/ | completo | completo | |
| Catálogo | Compartir obra | página `/compartir/obras/{id}/` | completo | completo | Misma URL del backend: #252 (web), #256 (app) |
| Catálogo | Mis obras; crear, editar y borrar | artworks/ | completo | completo | |
| Catálogo | Mejorar descripción con IA | POST artworks/{id}/ai-enhance/ | completo | completo | |
| Catálogo | Recomendaciones de obras y eventos (RF31) | GET artworks/recommendations/ | completo | completo | Backend: #297; web y app: #300 (inicio) |
| Favoritos | Favoritos | marketplace/favorites/ | completo | completo | |
| Seguir | Seguir artistas | artists/{slug}/follow/ | completo | completo | |
| Seguir | Seguir músicos (estado real) | musicians/{slug}/follow/, `is_following` | completo | completo | Web: #250 (antes siempre "no sigue") |
| Directorios | Directorio de artistas | GET artists/ | completo | completo | App: #257 |
| Directorios | Directorio de músicos | GET musicians/ | completo | completo | |
| Carrito y pago | Carrito, checkout y pago Wompi | marketplace/cart, checkout, payments/initiate | completo | completo | |
| Carrito y pago | Comprobante de pago | `payment.receipt_url` de la orden | completo | completo | Ambos lo leen de la orden. El endpoint `payments/transactions/{id}/receipt/` queda solo API |
| Pedidos | Mis compras | GET marketplace/orders/ | completo | completo | |
| Pedidos | Detalle de pedido | GET marketplace/orders/{id}/ | completo `/orders/:id` | completo | Web: #266 |
| Pedidos | Ventas del artista | GET marketplace/sales/ | completo | completo | |
| Precio | Formato "$410.000", redondeo al par | `format_price` | completo | completo | #252 (web); #256 y #276 (app) |
| Subastas | Lista y sala en vivo (WebSocket) | auctions/, ws/auctions/{id}/ | completo | completo | |
| Subastas | Pujar | POST auctions/{id}/bid/ | completo | completo | |
| Subastas | Historial de pujas | GET auctions/{id}/bids/ | completo | completo | Web: #254 |
| Subastas | Mis subastas y mis pujas | auctions/?mine, ?participating | completo | completo | Web: #254 (`AuctionHistoryPage.tsx`) |
| Subastas | Crear subasta | POST auctions/ | completo | completo | Web: #254 |
| Subastas | Editar o cancelar subasta en revisión | PATCH/DELETE auctions/{id}/ | completo | completo | Web: #254; app: #267 |
| Subastas | Aprobar o rechazar subasta | approve/reject | completo `/admin/auctions` | por decisión | Administración solo en la web |
| Eventos | Agenda en lista y en calendario | GET events/ | completo | completo | Web: #265 |
| Eventos | Detalle e inscripción | events/{id}/, register/ | completo | completo | |
| Eventos | Comprar entradas (`ticket_url`, solo http(s)) | `ticket_url` | completo | completo | Web: #255; app: #263 |
| Eventos | Crear evento con afiche (archivo) | POST events/ multipart `flyer` | completo | completo | App: #272 |
| Eventos | Leer afiche con IA | POST events/extract-from-flyer/ | completo | completo | Web: #270; app: #272. Los dos llenan lo vacío y preguntan antes de reemplazar |
| Eventos | Editar y borrar evento en revisión | PATCH/DELETE events/{id}/ | completo | completo | Web: #259; app: #293 (`event_detail_view.dart`, `publish_event_screen.dart`) |
| Eventos | Aprobar o rechazar evento | approve/reject | completo `/admin/events` | por decisión | Administración solo en la web |
| Músicos | Perfil, obras, géneros y descubrir música | musicians/… | completo | completo | |
| Músicos | Editar y borrar obra musical | PATCH/DELETE musicians/works/{id}/ | completo | completo | App: #260 |
| Músicos | Registrar vista de obra musical | POST musicians/works/{id}/view/ | completo | completo | Web: #269 (`useWorkViewCounter`); app: #294 (`contadorVistasObraProvider`) |
| Músicos | Reseñas | musicians/{slug}/reviews/ | completo | completo | Web: #261 |
| Avisos | Bandeja con todos los tipos y respaldo | GET notifications/ | completo | completo | #252 (web), #256 (app); sin `ARTWORK_SOLD` (por decisión: solo correo) |
| Avisos | Contador sin leer (60 s y al volver) | notifications/unread-count/ | completo | completo | App: #256 (vuelve a consultar al volver a primer plano) |
| Asistente | Chat | POST chat/ | completo | completo | |
| Administración | Métricas, usuarios (búsqueda en el servidor), moderación y transacciones | admin/… | completo | por decisión | Búsqueda en el servidor: #271; usuarios paginados: #303 |
| Administración | Crear cuentas de cualquier rol (RF34) | POST admin/users/ | completo | por decisión | Web: #302 |
| Administración | Registro de avisos | GET admin/notifications/log/ | completo | por decisión | Web: #268 |
| Seguridad | Límites de intentos por IP real | `NUM_PROXIES` | n/a | n/a | Backend: #253 y #264. Cerró el #237 |

## Lo que queda

**Falta (sin decisión que lo explique): nada.** Las dos que quedaban en v7 (editar y borrar un evento en la app, y
registrar la vista de una obra musical en la app) se cerraron con el #293 y el #294.

**Solo API, sin uso en ningún cliente:**
- `payments/transactions/` y `payments/transactions/{id}/receipt/`: el comprobante llega en la orden;
- `auctions/{id}/close/`: las subastas se cierran solas al vencer;
- `/health/`: es para el despliegue.

**Por decisión** (ESTADO.md §3):
- administración solo en la web;
- verificación de correo por el enlace, que abre la web;
- restablecer la clave: con el enlace en la web y con el código en la app;
- `ARTWORK_SOLD` solo por correo;
- `GESTOR_CULTURAL` sin interfaz;
- WebSocket de solo lectura.
