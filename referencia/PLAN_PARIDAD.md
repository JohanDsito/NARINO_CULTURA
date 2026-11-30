# Plan de igualación web ↔ app ↔ backend (versión aprobada, 29-nov-2026)

- **Fuente:** `COMPARACION_WEB_APP_BACKEND.md`, el inventario de Haiku con citas archivo:línea.
- **Revisión de Opus:** APROBADO CON CAMBIOS, ya incorporados. Haiku se equivocó en dos puntos:
  - D18: la app ya muestra "Pagada", no "completado";
  - consentimiento: la app solo envía `true` con la casilla marcada, así que no hay hallazgo.
- **Decisiones de la usuaria (29-nov):**
  1. **Todo completo, sin corte.**
  2. **Regla de clave NIST.**
  3. **Subastas completas en la web**, incluido el formulario para crear una.
  4. **Web y app en paralelo**, con un Sonnet para cada una.
- **Destino:** todo va a `develop` y sale en la **1.5.0 después del piloto**. `main` queda congelado en la 1.4.1.

**Principio: un solo producto.** El backend es el contrato. Web y app muestran lo mismo, con los mismos nombres,
reglas y colores. Solo cambia la forma: la navegación, o si algo es un widget o una pantalla.

## Contrato común (lo leen los tres Sonnet)

### Clave (NIST SP 800-63B)
- **Regla:** entre 8 y 128 caracteres, sin reglas de composición.
- **Validadores de Django:** rechazan las claves comunes, las solo numéricas y las parecidas a los datos de la persona.
- **Mensaje del servidor:** "La contraseña debe tener entre 8 y 128 caracteres."
- **En los clientes:** solo se replican el mínimo y el máximo, con el mismo texto. Todo lo demás lo dice el servidor;
  el cliente muestra el mensaje que llega en el campo.
- **En la web:** se quitan el máximo de 14 y la pista ". , &".

### Nombre y teléfono en el registro
- Nombre **y** apellido, los dos obligatorios y de 2 caracteres como mínimo, en los dos clientes.
- Teléfono opcional, que **se envía** como `phone`.

### Cambio de clave con sesión iniciada
- `PATCH /api/v1/users/me/password/` responde `{detail, access, refresh}`.
- El cliente guarda los tokens nuevos. Todas las demás sesiones quedan revocadas.

### Restablecer la clave
- El correo trae un enlace y un **código** (el token).
- La app tiene una pantalla "Tengo un código": pide el código y la clave nueva y hace
  `POST /api/v1/auth/password-reset/confirm/ {token, new_password}`.
- El backend agrega una página HTML de respaldo para restablecer la clave, igual que la de verificar el correo.

### Compartir
- URL pública: `<origen del backend>/compartir/obras/<id>/`.
- El origen sale de la URL base de la API sin `/api/v1`.
- Web y app comparten esa URL: se acaban `narinocultura.app` y `window.location.origin`.

### Precio
- Formato: **"$410.000"**, sin espacio y sin decimales, igual en el backend (`format_price`), la web y la app.
- "COP" va aparte, solo donde haga falta.
- En la web, el formato lo da una función propia, no `Intl`.

### Avisos nuevos en la bandeja
- `ARTWORK_APPROVED`, `ARTWORK_PRICE_DROP` y `ARTWORK_REJECTED` (este último lleva `reason`).
- Además, los avisos de subasta: aprobada para los seguidores y perdida para los pujadores.
- Todos llevan `url` en `data`, y también `artwork_id` y `auction_id`.

### `ticket_url` en Event
- Campo opcional, `URLField(500)`.
- Se envía al crear o editar y se muestra como "Comprar entradas" (en la web, con `rel="noopener noreferrer"`).

### Tema por defecto
- El del **sistema** en los dos clientes, respetando la preferencia ya guardada.

### Tokens visuales
- **Fuente de verdad: la app.** Sus valores tienen mejor contraste (cifras de Opus en la tabla de abajo).
- **Claro:**
  - subtle #EBEBED;
  - texto secundario #626267;
  - texto tenue #6A6A6F;
  - borde rgba(0,0,0,.06).
- **Oscuro:**
  - texto secundario #9A9AA0;
  - texto tenue #84848A;
  - tinta tomate #FF4D26;
  - tinta magenta #FF3377.
- El relleno magenta #E50050 nunca va como texto sobre fondo oscuro (3,96:1).
- Sombra de tarjeta y letter-spacing de los títulos: los de la app.
- La tabla de tokens va en `docs/TOKENS_VISUALES.md`, con una prueba de valores en cada cliente.

| Uso | Valor de la web | Contraste | Valor de la app | Contraste |
|---|---|---|---|---|
| Texto tenue claro sobre #F5F5F7 | #74747A | 4,27:1 (no llega a AA) | #6A6A6F | 4,94:1 |
| Texto tenue claro sobre subtle | — | 3,91:1 | — | 4,52:1 |
| Texto tenue oscuro sobre #1C1C1F | #7C7C82 | 4,10:1 | #84848A | 4,57:1 |
| Secundario oscuro sobre #121214 | #86868B | 5,16:1 | #9A9AA0 | 6,69:1 |
| Magenta como texto en oscuro | #FF0055 | 4,80:1 | #FF3377 | 5,34:1 |

### Marca
- El mismo signo "N" de la app en la navbar, el favicon y el pie de la web.
- Una sola descripción del producto: "Plataforma cultural de Nariño: obras, subastas, eventos y música de artistas
  nariñenses."

### Glosario de estados
- Una sola etiqueta por valor, la misma en web y app.
- Va en `docs/GLOSARIO.md` (lo crea la rama web; la app lo copia tal cual). Cada cliente tiene una prueba que lo
  verifica.

| Objeto | Valor | Etiqueta | Plural, para pestañas |
|---|---|---|---|
| Obra | DISPONIBLE | Disponible | Disponibles |
| Obra | EN_SUBASTA | En subasta | En subasta |
| Obra | VENDIDA | Vendida | Vendidas |
| Obra | INACTIVA | Inactiva | Inactivas |
| Subasta | PENDIENTE | En revisión | En revisión |
| Subasta | ACTIVA | En curso | En curso |
| Subasta | CERRADA | Finalizada | Finalizadas |
| Subasta | CANCELADA | Cancelada | Canceladas |
| Pedido | PENDIENTE | Pendiente | Pendientes |
| Pedido | PAGADO | Pagado | Pagados |
| Pedido | CANCELADO | Cancelado | Cancelados |
| Pedido | REEMBOLSADO | Reembolsado | Reembolsados |
| Rol | ARTISTA | Artista | — |
| Rol | COMPRADOR | Comprador | — |
| Rol | GESTOR_CULTURAL | Gestor cultural | — |
| Rol | ADMINISTRADOR | Administrador | — |

- En la web se quita el estado de obra PENDIENTE, que el backend no tiene.
- La pastilla "EN VIVO" de la app es decorativa y se conserva.

### Navegación y textos
- **Nombres de sección:**
  - Inicio, Catálogo (no "Obras"), Tienda (no "Marketplace"), Subastas, Eventos, Músicos, Artistas y Perfil;
  - la app suma Artistas y Músicos donde faltan.
- **Inicio de sesión:**
  - el título y el botón dicen "Iniciar sesión";
  - el campo se llama "Correo electrónico".
- **Encabezados:**
  - eventos: eyebrow "AGENDA CULTURAL", título "Eventos";
  - subastas: eyebrow "SUBASTAS EN VIVO".
- **CTA de la portada:** "Ver catálogo", "Ver tienda", "Ver subastas" y "Ver eventos", en los dos clientes.

## Excepciones por diseño (se declaran en el documento)

### Administración solo en la web
- Es trabajo de escritorio, con tablas largas, y la usa una sola persona.
- Los permisos los aplica la API (`IsAdmin`), no el cliente.
- En producción, mientras la web no esté publicada, se modera desde el admin de Django.

### Verificar el correo y restablecer la clave
- Se abren desde el correo, en la web o en la página HTML del backend.
- En la app, el restablecimiento se hace con el código del correo.

### Diferencias de forma, no de función
- El chat es un widget en la web y una pantalla en la app.
- Los retornos del pago usan rutas distintas.

### Otras excepciones declaradas
- El WebSocket de subastas es un canal de solo lectura: difunde lo que ya es público.
- El rol GESTOR_CULTURAL no tiene interfaz propia.
- La lectura de afiches con IA (`extract-from-flyer`) está solo en el backend; ver si se conecta en B2 o B3.

## Bloques y ramas (un tema por PR; Opus revisa cada uno)

### Backend (el mismo Sonnet del backend)
- **PR A** `feature/avisos-seguidores`: #38, #39, #23 y la seguridad de sesiones, con las rondas de Opus.
  Se fusiona primero.
- **B1a** `feature/backend-contrato-cuenta`, con estos cambios:
  - tildes en todos los mensajes visibles;
  - borrar la cuenta responde 204 sin cuerpo;
  - la regla de clave NIST ya entra en el PR A;
  - nombre y apellido de 2 caracteres como mínimo;
  - `format_price` → "$410.000";
  - página HTML de respaldo para restablecer la clave;
  - el código va visible en el correo.
- **B1b** `feature/backend-compartir`:
  - `/compartir/obras/<id>/` es una plantilla Django escapada, con etiquetas Open Graph, `og:image` absoluta,
    `Cache-Control` y sin JavaScript;
  - responde 404 si la obra no es pública;
  - el botón a la web aparece solo si `FRONTEND_URL` es https y no localhost;
  - `APK_DOWNLOAD_URL` es nueva;
  - pruebas de XSS, OG y 404.
- **B1c** `feature/backend-ticket-url`: migración más serializer.

### Web (Sonnet web; un worktree por rama)
- **B2a contrato y cuenta:**
  - el músico lee `is_following` y `following`;
  - tipos corregidos: `organizer.id` es string; `latitude`, `longitude` y `revenue_last_30_days` son string;
    `moderateArtwork` devuelve `{detail}`; se quita `Transaction.updated_at`; `MusicianReview` lleva
    `reviewer_name`;
  - teléfono enviado;
  - reglas de clave y de nombre;
  - tokens nuevos al cambiar la clave.
- **B2b bandeja, compartir y precio:** los tipos nuevos, la URL `/compartir/` y `formatCurrency` propia.
- **B2c tokens, marca, textos y glosario:**
  - `docs/TOKENS_VISUALES.md` y `docs/GLOSARIO.md`;
  - tema del sistema, que ya es el comportamiento de la web.
- **B2d funciones:**
  1. filtros del catálogo: técnica, rango de precio y orden;
  2. editar y borrar evento;
  3. reseñas de músicos: ver y escribir;
  4. subastas: crear (artista), "Mis subastas" con los 4 estados y "Mis pujas" (comprador);
  5. alternar entre lista y calendario en eventos;
  6. `registerWorkView` al reproducir;
  7. `ticket_url`;
  8. búsqueda de usuarios del administrador en el servidor (`?search=`).
- Mapa de eventos: se queda el enlace externo, sin mapa embebido. Es una decisión de Opus: evita una dependencia nueva
  y el CSP.

### App (Sonnet app; un worktree por rama)
- **B3a contrato y cuenta:**
  - registro con nombre, apellido y teléfono;
  - reglas de clave;
  - tokens nuevos al cambiar la clave;
  - pantalla "Tengo un código";
  - se quita la consulta repetida de favoritos (`marketplace_service.dart:108-125`);
  - las constantes se llaman `{slug}`;
  - las etiquetas siguen el glosario.
- **B3b bandeja, compartir, tema y textos:**
  - íconos para los tipos nuevos;
  - URL `/compartir/`;
  - `ThemeMode.system`;
  - textos y nombres de sección;
  - tokens con prueba.
- **B3c funciones:**
  - directorio de artistas, paginado y con búsqueda;
  - el músico edita y borra sus obras musicales;
  - `ticket_url`: mostrarlo y enviarlo.

## Calidad (todas las ramas)

### Cobertura
- 100 % de líneas y ramas en el backend, la web y la app.
- La línea base v6 ya está en 100 %:
  - backend: 952 pruebas;
  - web: 714 pruebas;
  - app: 1895 pruebas, con 11296 de 11296 líneas.
- Sin ignores ni skips. Todo bug que aparezca se arregla en el código.

### Comprobaciones por cliente
- **Web:** typecheck, lint, Vitest con cobertura y build. Playwright en 3 navegadores una vez por bloque, antes del
  último PR.
- **App:** `flutter analyze` sin avisos y `flutter test --coverage` al 100 %.

### Reglas de las ramas
- Ningún Sonnet de cliente toca el backend. Si necesita algo del backend, lo pide a la líder.
- Las ramas que dependen de B1 se rebasan sobre `develop` cuando B1 esté fusionado.

## Después del código
- **Evidencias v7:** sacadas de un commit con etiqueta. Incluyen las cifras de las 3 suites, la tabla de RF y RNF, las
  capturas nuevas en claro y oscuro y la **matriz de paridad** (Web, App y Backend por función).
- **Documento final:** v6 o la siguiente, con la matriz de paridad, las excepciones declaradas y las cifras de
  contraste.
- **Backlog:**
  - se cierran #38, #39 y #23 con su evidencia;
  - cada bloque tiene su issue, que se cierra con su PR;
  - el tablero queda igual al documento.

## Anexo: cambios de Opus a la versión final (ya decididos por la líder)

- **Apellido obligatorio (opción a).** El backend exige `last_name` (mínimo 2). Si falta, responde un mensaje
  específico: "Actualiza la app para registrarte", con el mismo recurso de `PRIVACY_REQUIRED_MESSAGE`. El piloto usa
  la 1.4.1 contra producción 1.4.1, así que no le afecta.
- **Funciones que faltaban, porque "todo completo" las incluye:**
  - **Web:**
    - detalle de pedido (`GET marketplace/orders/{id}/`);
    - historial de pujas en la sala (`GET auctions/{id}/bids/`);
    - reenviar la verificación (`auth/resend-verification/`, en B2a);
    - registro de notificaciones del admin (`admin/notifications/log/`, en `/admin`).
  - **App:** el contador de no leídas se refresca al volver a la app y cada 60 s (B3b).
  - **Web y app:**
    - editar y cancelar una subasta PENDIENTE (`PUT/PATCH/DELETE auctions/{id}/`), en el PR de subastas de la web y
      en B3c;
    - "Leer afiche con IA" (`POST events/extract-from-flyer/`) en el formulario de evento, que rellena los campos
      (B2d y B3c).
- **Un PR por función** en B2d y B3c. Subastas web va en su propio PR: crear, editar o cancelar si está pendiente,
  "Mis subastas", "Mis pujas" e historial.
- **`docs/`:** solo lo edita la rama web (`GLOSARIO.md`, `TOKENS_VISUALES.md`). La app usa las tablas de este plan
  y no toca `docs/`.
- **B1a (backend), agregar:**
  - revisar en los dos clientes las comparaciones con textos del backend antes de poner tildes (hoy solo
    `change_password_screen.dart:55-57`);
  - `reason` de rechazo con `max_length=500`;
  - quitar la validación duplicada en `PasswordResetConfirmSerializer`;
  - unificar `format_price` con `share_price`.
- **Notas de la 1.5.0:**
  - cierre de sesión único para los refresh rotados antes del despliegue;
  - la 1.4.1 cierra sesión 30 minutos después de un cambio de clave;
  - prueba de humo en PostgreSQL antes de liberar.
