# Nariño Cultura — Documento Técnico para Exposición de Grado

**Proyecto de Grado:** Ingeniería de Software  
**Institución:** Universidad Cooperativa de Colombia (UCC)  
**Proyecto:** Ecosistema digital de marketplace y cultura artística para el departamento de Nariño, Colombia  
**Colaboración:** Corpocarnaval  

---

## 1. Descripción General del Proyecto

**Nariño Cultura** es una plataforma, con una aplicación web y una app móvil para Android, que conecta a artistas plásticos, músicos y gestores culturales de la región con compradores, patrocinadores y el público general. Su propósito es digitalizar y democratizar el acceso al arte y la cultura nariñense mediante un ecosistema que integra:

- Exhibición y venta de obras de arte originales
- Subastas en tiempo real para piezas de alto valor
- Descubrimiento musical mediante lenguaje natural e inteligencia artificial
- Organización y registro de eventos culturales
- Panel administrativo para moderación y auditoría

El proyecto tiene una arquitectura **cliente-servidor completamente desacoplada**, donde el backend expone una API REST que consumen la web y la app móvil, y múltiples servicios externos se integran como componentes especializados.

---

## 2. Arquitectura General del Sistema

### 2.1 Modelo de Capas

La plataforma sigue una arquitectura **multicapa** con responsabilidades bien definidas:

```
┌─────────────────────────────────────────────┐
│         Capa de Presentación (clientes)      │
│   Web: React 19 + TypeScript + Tailwind CSS  │
│   App móvil: Flutter (Android)               │
└────────────────────┬────────────────────────┘
                     │ HTTP REST + WebSockets
┌────────────────────▼────────────────────────┐
│         Capa de Aplicación (Backend)         │
│   Django 5.1.7 + Django REST Framework      │
│   Toda la lógica de negocio y seguridad      │
└────┬──────────┬──────────┬──────────────────┘
     │          │          │
┌────▼──┐  ┌───▼───┐  ┌───▼──────────────────┐
│ Post- │  │ Redis │  │ Servicios externos    │
│ greSQL│  │ Cache │  │ (Cloudinary, Wompi,  │
│       │  │ +Colas│  │ Resend, Groq, Gemini)│
└───────┘  └───────┘  └──────────────────────┘
```

**Capa de Presentación:** La web (React) corre en el navegador y la app (Flutter) en el teléfono. Ninguna tiene acceso directo a la base de datos ni a los servicios externos: toda interacción pasa por el backend. La única excepción es la página de pago de Wompi, que se abre con los datos que el backend firma.

**Capa de Aplicación:** Django concentra toda la lógica de negocio, validaciones, reglas de autorización y orquestación de servicios. Es el único punto de entrada para operaciones sobre datos.

**Capa de Infraestructura:** Servicios de soporte como la base de datos relacional, caché en memoria, almacenamiento de archivos en la nube, sistema de colas y servicios externos especializados.

### 2.2 Principios Arquitectónicos

El diseño sigue el principio de **separación de responsabilidades (SoC)**: cada componente tiene una única razón para cambiar. Esto se traduce en:

- Los clientes (web y app) solo presentan datos y capturan las acciones del usuario
- El backend valida, persiste y coordina
- Los servicios externos manejan dominios específicos que no son competencia central del sistema (pagos, email, CDN, IA)

Adicionalmente se aplican los principios del **12-Factor App**: configuración por variables de entorno, logs a stdout, procesos sin estado (stateless), respaldo de servicios como recursos adjuntos.

---

## 3. Backend — Django REST Framework

### 3.1 Estructura Modular por Dominio

El backend organiza el código en **aplicaciones Django**, donde cada una encapsula un dominio de negocio completo con sus propios modelos, serializers, vistas, URLs y tests. Esta es la lista de módulos y su responsabilidad:

| Módulo | Responsabilidad |
|--------|----------------|
| `users` | Autenticación, registro, verificación de email, JWT, roles de usuario |
| `artists` | Perfiles de artistas plásticos, seguidores, disciplinas artísticas |
| `artworks` | Catálogo de obras, categorías, galería de imágenes, moderación |
| `marketplace` | Carrito de compras, favoritos, órdenes, proceso de checkout |
| `auctions` | Subastas en tiempo real, pujas, cierre automático |
| `payments` | Integración Wompi, transacciones, webhooks de pago |
| `events` | Eventos culturales, registro de asistentes, extracción IA de afiches |
| `notifications` | Bandeja de avisos de cada usuario, contador sin leer y registro de cada envío |
| `administration` | Panel admin: usuarios, moderación de obras, subastas y eventos, transacciones y métricas |
| `system` | Health check, middleware de auditoría de actividad y limpieza periódica de datos vencidos |
| `musicians` | Perfiles de músicos y bandas, géneros, obras musicales |
| `music_discovery` | Descubrimiento musical por lenguaje natural, chat con IA |

Esta modularidad tiene varias ventajas: cada dominio evoluciona de forma independiente, los tests se escriben por módulo de forma aislada, y el código es fácil de ubicar y mantener. En una escala mayor, cada módulo podría extraerse como un microservicio independiente.

### 3.2 Patrones de Diseño Aplicados

#### ViewSet Pattern
DRF organiza los endpoints en **ViewSets** que agrupan las operaciones CRUD (Create, Read, Update, Delete) sobre un mismo recurso bajo una sola clase. Esto reduce la duplicación y estandariza el comportamiento. Por ejemplo, `ArtworkViewSet` maneja `GET /artworks/`, `POST /artworks/`, `GET /artworks/{id}/`, `PATCH /artworks/{id}/` y `DELETE /artworks/{id}/` con una sola clase.

#### Serializer Pattern
Los **serializers** son la capa de transformación entre los modelos de base de datos y las representaciones JSON de la API. Tienen dos responsabilidades:

1. **Serialización (salida):** convertir objetos Python a JSON, componer campos anidados (por ejemplo, incluir el nombre de la categoría junto a su ID).
2. **Deserialización y validación (entrada):** convertir JSON entrante a objetos Python validados, lanzar errores descriptivos si los datos no cumplen las reglas.

Se separa el serializer de lectura del de escritura cuando la representación difiere. Por ejemplo, la imagen de una obra se sube como archivo binario (`multipart/form-data`) pero se devuelve como URL pública.

#### Service Layer Pattern
La lógica compleja que involucra múltiples modelos se extrae a **clases de servicio** independientes del framework HTTP, en el paquete `services/`:

- `AuctionService`: crear subasta, aprobarla o rechazarla, registrar puja con locking, cerrar subasta, declarar ganador y vencer las órdenes de subasta sin pagar
- `MarketplaceService`: carrito, checkout con transacciones atómicas y vencimiento de las compras directas sin pagar
- `PaymentService`: iniciar el pago con la firma de integridad de Wompi, verificar el webhook y aplicar su resultado a la orden
- `EmailService`: enviar emails con cadena de prioridad (Resend → SMTP de respaldo)
- `NotificationService`: registrar cada aviso (`NotificationLog`), escribirlo en la bandeja de sus destinatarios dentro de la misma transacción y encolar su correo en Celery solo cuando la transacción se confirma
- `AIService`: usar los modelos de lenguaje (Groq y Gemini, en `services/llm.py`) y, si ninguno responde, reglas locales (`services/ai_rules.py`)
- `EventService`: crear eventos y leer los datos de un afiche con IA
- `RetentionService`: borrar los registros que ya cumplieron su plazo de retención

Las vistas solo orquestan: reciben la petición, llaman al servicio, devuelven la respuesta. Las reglas de negocio viven en los servicios, no en las vistas.

#### Permission Layer
Los permisos se definen como clases reutilizables y se aplican declarativamente a cada vista:

- `HasRole` y sus variantes por rol: `IsAdmin` (ADMINISTRADOR), `IsArtist` (ARTISTA), `IsBuyer` (COMPRADOR) e `IsCulturalManager` (GESTOR_CULTURAL)
- `IsArtworkOwnerOrReadOnly`: el artista dueño de la obra puede editarla; cualquiera puede leerla
- `IsAuctionSellerOrAdmin`: solo quien vende o un administrador modifica una subasta
- `IsEventManagerOrReadOnly`: crean eventos los artistas, los gestores culturales y los administradores; los demás solo leen

Esto desacopla la lógica de autorización de la lógica de negocio. Cambiar quién puede acceder a un endpoint no requiere tocar las vistas.

#### Strategy Pattern (Inteligencia Artificial)
El servicio de IA implementa una **cadena de estrategias con fallback**:

1. Probar los proveedores de lenguaje en el orden de `AI_PROVIDERS`: por defecto **Groq**, que responde en cerca de 1 s, y luego **Gemini** (Google). Las imágenes (afiches) van solo a Gemini, el único con visión.
2. Si ninguno responde (sin llave, cuota agotada, caída o respuesta inválida) → reglas locales basadas en palabras clave.

La IA vive dentro de Django: `services/llm.py` llama a las API por HTTPS con `requests`, sin SDK ni un servicio aparte. El componente que llama al servicio no necesita saber cuál estrategia se usó; el chat, por ejemplo, solo informa en `model_used` cuál respondió (`gemini`, `groq` o `rule-based`). Así el chat, la mejora de obras, el descubrimiento musical y la lectura de afiches siguen respondiendo aunque los servicios externos fallen. En los afiches, el respaldo es una heurística sobre el texto del afiche (`EventService`), y lo que la IA encuentra reemplaza lo que propuso la heurística.

#### Patrones en los clientes web y móvil
La web (React) y la app (Flutter) siguen una organización por tipo de archivo (páginas, componentes, servicios y hooks), con una capa de piezas compartidas: en la web, `components/forms`, `components/data`, `components/profile`, `hooks/` y `api/`; en la app, `shared/widgets/design`, `core/network` y `core/utils`.

- **Adapter:** el backend responde unas veces con una lista y otras con una página de resultados. `api/paginated.ts` en la web y `core/network/paginado.dart` en la app convierten las dos formas en una sola, también ante una respuesta vacía.
- **Contenedor y presentación:** la pantalla obtiene los datos y ejecuta los cambios, y la pieza solo los muestra. En la web, el editor de obras musicales, los perfiles públicos y las tarjetas de los paneles; en la app, la pantalla lee el provider y piezas como `EventoCard` y `NotificationTile` solo muestran lo que reciben.
- **Estado reutilizable:** un comportamiento con estado que se repetía en varias pantallas vive en un solo lugar. En la web, los hooks `useProfileImageUpload` y `useWorkViewCounter`; en la app, los providers de Riverpod (la foto de perfil vive en `profile_provider`).
- **Composición de componentes:** una pieza común define la estructura y cada pantalla aporta su contenido. En la web, `FormField`, `AuthPageLayout` y `TableHeaderCells`; en la app, `NcSearchField`, `NcGlassBottomBar` y `NcEmptyState`.
- **Tabla de configuración:** cada tipo tiene su nombre, su color y, donde se usa, su ícono en una sola entrada, con un valor de respaldo, así que un tipo desconocido no rompe la pantalla. Las dos aplicaciones lo usan para los tipos de evento y los tipos de aviso: en la web, `EVENT_TYPES` y `NOTIFICATION_TYPES`; en la app, `TipoEventoUi` y `TipoAvisoUi`.
- **Fuente única:** el formato del dinero (`formatCOP`), el estilo de los encabezados de tabla y las constantes de rutas (`ROUTES`) existen una sola vez, para que las copias de una regla no terminen comportándose distinto.

### 3.3 Autenticación y Seguridad

#### JSON Web Tokens (JWT)
El sistema usa autenticación **stateless** mediante JWT con `django-rest-framework-simplejwt`:

- **Token de acceso (access token):** vida útil de 30 minutos. Se envía en el header `Authorization: Bearer <token>` en cada petición protegida.
- **Token de refresco (refresh token):** vida útil de 7 días. Se usa únicamente para obtener nuevos tokens de acceso. Al usarse, se rota automáticamente (se invalida el anterior y se emite uno nuevo).
- **Blacklist:** al hacer logout, el refresh token se agrega a una lista negra en base de datos, imposibilitando su uso futuro aunque no haya expirado.

Este diseño balancea seguridad (tokens de corta duración) y usabilidad (el usuario no se desconecta cada 30 minutos).

#### Control de Acceso por Roles (RBAC)
Cuatro roles definen qué puede hacer cada tipo de usuario:

| Rol | Capacidades principales |
|-----|------------------------|
| `COMPRADOR` | Ver obras, comprar, pujar, registrarse en eventos, guardar favoritos, seguir artistas y músicos |
| `ARTISTA` | Todo lo anterior + crear y editar sus obras, crear subastas y eventos (los aprueba un administrador), y su perfil de músico con sus obras musicales |
| `GESTOR_CULTURAL` | Crear y gestionar eventos culturales desde la API. No tiene pantallas propias en los clientes, por decisión del equipo |
| `ADMINISTRADOR` | Acceso total: moderar obras, subastas y eventos, gestionar usuarios, ver transacciones, métricas y el registro de avisos. Sus pantallas están solo en la web |

En el registro solo se pueden elegir `COMPRADOR` y `ARTISTA`. `GESTOR_CULTURAL` y `ADMINISTRADOR` **no pueden autoasignarse**: solo un administrador los asigna, desde un endpoint protegido, lo que evita la escalada de privilegios.

#### Hashing de Contraseñas
Se usa **Argon2**, ganador del Password Hashing Competition 2015, considerado el algoritmo de hashing de contraseñas más seguro actualmente disponible. Es resistente a ataques de hardware especializado (GPUs/ASICs). Las claves deben tener entre 8 y 128 caracteres, como recomienda el NIST, y no pueden parecerse a los datos de la persona.

#### Rate Limiting (Limitación de Peticiones)
Protección contra abuso mediante throttling por tipo de usuario y por endpoint:

- Usuarios anónimos: 200 peticiones/hora
- Usuarios autenticados: 2000 peticiones/hora
- Registro e inicio de sesión: 20 intentos/minuto por IP
- Solicitar el restablecimiento de la clave: 3/hora; confirmarlo: 10/minuto
- Reenviar el correo de verificación: 3/hora
- Chat con el asistente: 10/minuto; demás funciones de IA: 20/minuto

Detrás del proxy de Railway, los límites se cuentan por la IP real de quien llama: `NUM_PROXIES` dice cuántos proxies hay delante de Daphne, y producción no arranca si el valor no es un entero mayor o igual a 1.

#### Verificación Criptográfica de Webhooks
La integración con Wompi (pagos) verifica cada notificación entrante con su **checksum SHA-256**: el servidor arma la cadena con los campos que Wompi indica en `signature.properties`, la fecha (`timestamp`) y el secreto de eventos, calcula su SHA-256 y lo compara en tiempo constante (`hmac.compare_digest`) con el que envía Wompi. Si no coinciden, se rechaza la notificación: un atacante no puede forjar una confirmación de pago. Producción no arranca sin `WOMPI_EVENTS_SECRET`.

### 3.4 Comunicación en Tiempo Real (WebSockets)

Las subastas requieren que múltiples usuarios vean las pujas al instante sin recargar la página. Esto se implementa con **Django Channels** que extiende Django del protocolo HTTP síncrono al protocolo ASGI (Asynchronous Server Gateway Interface).

**Flujo técnico:**
1. La web o la app abre una conexión WebSocket a `/ws/auctions/{id}/`
2. El servidor envía el estado actual de la subasta: precio actual, mejor postor, estado y hora de cierre
3. La puja entra por la API REST (`POST /api/v1/auctions/{id}/bid/`), con autenticación JWT, límites y validación de DRF, y el servidor la guarda en PostgreSQL
4. Cuando la transacción se confirma, el servidor transmite (broadcast) la nueva puja a **todos** los usuarios conectados a esa sala
5. Los clientes actualizan el precio en pantalla en tiempo real

El WebSocket es **de solo lectura**: el servidor ignora lo que le envíe el cliente, así que nadie puede pujar por ese canal saltándose la autenticación y las validaciones de la API.

**Canal de Redis como bus de mensajes:** Cuando hay múltiples instancias del servidor (escalado horizontal), Redis actúa como intermediario. El servidor A puede enviar un mensaje que todos los clientes conectados al servidor B también reciban — Redis garantiza que el broadcast es global, no solo local a un proceso. Sin `REDIS_URL` (en desarrollo), se usa una capa en memoria que solo sirve para un proceso.

**Locking pesimista para integridad:** Cuando dos usuarios pujan simultáneamente, el servidor usa `SELECT FOR UPDATE` en PostgreSQL. Solo un proceso puede "bloquear" la fila de la subasta a la vez — el segundo espera hasta que el primero libere el lock. Cada puja se compara con el precio leído bajo el bloqueo y debe superarlo, así que nunca habrá dos pujas aceptadas por el mismo monto.

### 3.5 Procesamiento Asíncrono (Celery)

Algunas operaciones no deben ejecutarse durante el ciclo petición-respuesta HTTP porque son lentas o pueden fallar sin afectar al usuario:

| Tarea | Mecanismo | Frecuencia |
|-------|-----------|-----------|
| Cerrar subastas vencidas | Celery Beat (cron) | Cada 60 segundos |
| Cancelar órdenes de subasta sin pagar (plazo de 48 h) | Celery Beat (cron) | Cada 15 minutos |
| Liberar las obras de compras directas sin pagar (plazo de 2 h) | Celery Beat (cron) | Cada 5 minutos |
| Recordar eventos a los inscritos 24 h antes (RF33) | Celery Beat (cron) | Cada 15 minutos |
| Limpiar los refresh tokens vencidos de la lista negra | Celery Beat (cron) | Cada día, 4:00 |
| Borrar los datos que cumplieron su plazo de retención | Celery Beat (cron) | Cada día, 3:30 |
| Correos de los avisos (subastas, pagos, eventos y ventas) | Cola Celery, con reintentos | En demanda |

Los correos de cuenta (verificación y restablecimiento de la clave) se envían dentro de la misma petición, sin pasar por la cola.

**Redis como broker:** Django encola una tarea escribiéndola en Redis. Los **workers de Celery** (procesos separados) leen la cola y ejecutan las tareas de forma independiente. El servidor principal responde al usuario inmediatamente sin esperar que la tarea termine.

**Celery Beat** es el planificador: ejecuta tareas periódicas según una agenda (similar a cron en Unix). El cierre de subastas se verifica cada minuto; el vencimiento de órdenes de subasta y los recordatorios de eventos, cada 15 minutos. Cada recordatorio se envía una sola vez: la inscripción guarda `reminder_sent_at` y se reclama con una actualización condicional antes de enviar. Las tareas diarias tienen hora fija y no "cada 24 h", porque Beat guarda su calendario en un archivo que se pierde en cada despliegue. En producción, Beat corre dentro del mismo proceso del worker (`celery worker --beat`). Sin Redis (en desarrollo), las tareas se ejecutan en el mismo proceso que las encola.

### 3.6 Caché con Redis

Redis se usa también como caché para reducir queries innecesarios a PostgreSQL:

- **Categorías de obras:** se cachean por 1 hora. En lugar de consultar PostgreSQL en cada petición de catálogo, se sirven desde la memoria de Redis.
- **Contexto del asistente:** el resumen de la plataforma que recibe el chat y el historial corto de cada conversación se guardan en caché con su TTL (Time To Live).

Si no hay Redis configurado (sin `REDIS_URL`, por ejemplo en desarrollo), el sistema usa un caché en memoria local del proceso: no se comparte entre instancias, pero el sistema funciona igual.

### 3.7 Almacenamiento de Archivos en la Nube

El proveedor de hosting (Railway) tiene un filesystem **efímero**: los archivos subidos se pierden al redeployar o reiniciar el servidor. Para solucionar esto se integra **Cloudinary**:

- Cuando un artista sube la foto de su obra, Django transfiere el archivo directamente a Cloudinary vía su SDK
- Cloudinary devuelve una URL permanente y optimizada que se almacena en PostgreSQL
- Las imágenes se sirven desde el CDN de Cloudinary al usuario más cercano geográficamente
- La configuración es **condicional**: si las credenciales de Cloudinary están en las variables de entorno, Django usa ese backend; de lo contrario usa el filesystem local (útil en desarrollo)

---

## 4. Frontend — React + TypeScript

### 4.1 Single-Page Application (SPA)

La aplicación frontend es un **SPA**: el servidor entrega una sola página HTML con el bundle JavaScript al primer acceso. Toda la navegación posterior ocurre en el cliente sin recargar la página — React Router intercepta los cambios de URL y renderiza los componentes correspondientes.

Este diseño tiene ventajas de experiencia de usuario (transiciones instantáneas, sin parpadeo) y arquitectónicas (el backend solo necesita ser una API, no generar HTML).

**Vite** es el bundler: compila TypeScript a JavaScript, maneja imports de módulos, genera bundles optimizados para producción con tree-shaking (elimina código no usado) y code-splitting (carga de componentes bajo demanda).

### 4.2 Gestión de Estado

El estado se divide en dos categorías con herramientas distintas según su naturaleza:

#### Estado del Servidor — TanStack Query
Datos que vienen de la API (obras, perfiles, eventos) son gestionados por **TanStack Query** (antes React Query). Esta librería maneja automáticamente:

- **Caché de respuestas:** una query ejecutada no se repite hasta que los datos expiren o se invaliden
- **Invalidación inteligente:** cuando el usuario crea una obra, el cache de la lista de obras se invalida automáticamente
- **Estados de carga y error:** cada query expone `isLoading`, `isError`, `data` sin código manual
- **Deduplicación:** si dos componentes piden los mismos datos simultáneamente, solo se hace una petición HTTP
- **Refetch automático:** al volver a la pestaña o reconectar la red, los datos se actualizan

#### Estado del Cliente — Zustand
Estado local de la sesión que no viene del servidor, gestionado por **Zustand** (store minimalista):

| Store | Contenido | Persistencia |
|-------|-----------|-------------|
| `authStore` | Usuario autenticado, tokens JWT | `localStorage` (persiste entre recargas) |
| `cartStore` | Carrito de quien navega sin sesión; al iniciar sesión pasa al carrito del servidor | `localStorage` (persiste entre recargas) |
| `themeStore` | Tema claro/oscuro | `localStorage` (persiste entre recargas) |

### 4.3 Comunicación con el Backend

Toda comunicación HTTP usa **Axios** a través de una instancia centralizada con interceptores que automatizan tareas repetitivas:

**Interceptor de petición:**
- Agrega automáticamente el header `Authorization: Bearer <access_token>` a cada petición protegida
- El componente no necesita saber nada sobre tokens

**Interceptor de respuesta:**
- Detecta errores `401 Unauthorized` (token de acceso expirado)
- Ejecuta automáticamente el refresh del token en segundo plano
- Reintenta la petición original con el nuevo token
- El usuario nunca nota que su sesión se refrescó

Esta arquitectura centralizada significa que si en el futuro cambia el mecanismo de autenticación, solo se modifica el interceptor, no cientos de llamadas en toda la aplicación.

### 4.4 Validación de Formularios

Los formularios combinan dos librerías:

- **React Hook Form:** gestiona el estado del formulario minimizando re-renders. Solo se re-renderiza el campo que cambia, no todo el formulario.
- **Zod:** define esquemas de validación con tipos TypeScript derivados automáticamente. Las mismas reglas del esquema generan tanto la validación en runtime como los tipos estáticos del compilador.

Las validaciones corren en el cliente para dar feedback inmediato, pero el servidor **siempre revalida** los datos por seguridad — nunca se confía ciegamente en el cliente.

### 4.5 Sistema de Diseño con Tokens Semánticos

El sistema de diseño usa **variables CSS semánticas** definidas en `:root` para modo claro y `.dark` para modo oscuro. En lugar de usar colores directos (`#2D1B00`), los componentes usan tokens semánticos:

| Token | Propósito |
|-------|-----------|
| `bg-card` | Fondo de tarjetas y paneles |
| `text-foreground` | Texto principal de contenido |
| `text-muted` | Texto secundario y etiquetas |
| `border` | Bordes de contenedores |
| `bg-muted` | Superficies de menor énfasis |

La paleta de marca (`oro`, `tierra`, `selva`, `volcán`) refleja la identidad visual del departamento de Nariño. Al cambiar entre modo claro y oscuro, **todos los componentes se adaptan automáticamente** porque los tokens apuntan a diferentes valores CSS — sin lógica condicional en los componentes.

**Tailwind CSS** consume estas variables como utilidades (`bg-card`, `text-foreground`), combinando la ergonomía de clases utilitarias con la flexibilidad del sistema de tokens.

### 4.6 Enrutamiento y Protección de Rutas

React Router v7 organiza las rutas en tres grupos:

- **Rutas públicas:** accesibles sin autenticación (`/artworks`, `/events`, `/login`, `/register`)
- **Rutas protegidas:** requieren autenticación (`/checkout`, `/orders`, `/favorites`, `/notifications`, `/profile`)
- **Rutas por rol:** requieren rol específico (`/admin/*` solo ADMINISTRADOR, `/dashboard/*` solo ARTISTA)

Un solo componente, `ProtectedRoute`, recibe los roles permitidos (`allowedRoles`) y verifica el estado del `authStore`. Sin sesión, redirige al login y recuerda la página pedida; con un rol que no corresponde, redirige al inicio. Así un artista no puede entrar al panel de administración escribiendo la URL.

### 4.7 App Móvil — Flutter

La app para Android consume la misma API que la web y cubre las mismas funciones, salvo las que se dejaron solo en la web por decisión del equipo (la administración, por ejemplo).

- **Estado:** Riverpod. Cada pantalla lee sus datos de un provider, que guarda la carga, el error y los datos.
- **Navegación:** go_router.
- **HTTP:** Dio con `AuthInterceptor`, que agrega el token a cada petición y, ante un `401`, refresca el token y reintenta la petición, como el interceptor de la web.
- **Sesión:** los tokens se guardan cifrados con `flutter_secure_storage`.
- **Subastas en vivo:** el mismo WebSocket de solo lectura, con `web_socket_channel`.
- **Pago:** la app abre el Web Checkout de Wompi con los datos firmados por el backend (`url_launcher`).
- **Organización:** `features/<dominio>/` con `data`, `domain` y `presentation` (según lo que necesite cada dominio), más `core/` (red, rutas, tema y utilidades) y `shared/` (piezas de diseño comunes).

Quedan como trabajo futuro en la app dos funciones que la web ya tiene: editar y borrar un evento mientras está en revisión, y registrar la vista de una obra musical.

---

## 5. Servicios Independientes e Integraciones

### 5.1 Avisos: Bandeja y Correo desde Django

Todos los avisos salen del propio backend. Antes, los correos de negocio pasaban por un flujo de N8N; hoy esa lógica vive en Django y no hay un servicio aparte que desplegar.

**Flujo de un aviso (por ejemplo, el cierre de una subasta):**
```
Subasta cierra con ganador (dentro de una transacción)
    → NotificationService.send("AUCTION_CLOSED", datos)
        → guarda el registro del envío (NotificationLog)
        → escribe el aviso en la bandeja del ganador, del artista y de los demás postores (Notification)
    → la transacción se confirma
        → Celery ejecuta deliver_notification
            → notification_emails.py arma el correo de ese tipo de aviso
            → EmailService lo envía (Resend → SMTP); si falla, la tarea reintenta
```

Si la operación se revierte (una puja o un pago que falla), el registro y la bandeja también se revierten y no sale ningún correo. La web y la app muestran la bandeja (`GET /api/v1/notifications/`) y un contador de avisos sin leer, que se consulta cada 60 segundos y al volver a la aplicación. La venta de una obra (`ARTWORK_SOLD`) se avisa solo por correo, por decisión del equipo. El administrador ve el registro de todos los envíos en la web.

### 5.2 Resend / SMTP — Email Transaccional

El servicio de email implementa una **cadena de prioridad**:

1. **Resend:** proveedor especializado de email transaccional con alta tasa de entrega. Los emails salen desde el dominio `narinocultura.uk`, lo que mejora la reputación del remitente y reduce la probabilidad de caer en spam.
2. **SMTP:** respaldo. Si Resend no está configurado o falla, Django envía por SMTP estándar (servidor configurable por variables de entorno) para garantizar que el email llega.

### 5.3 Wompi — Pasarela de Pago

**Wompi** es el proveedor de pagos colombiano (subsidiaria de Bancolombia) integrado para procesar pagos con tarjeta de crédito/débito, PSE y efectivo.

**Flujo de pago:**
```
1. Usuario en checkout: POST /api/v1/marketplace/checkout/ crea la orden
2. POST /api/v1/payments/initiate/: el backend arma la referencia, el monto en centavos
   y la firma de integridad (SHA-256 de referencia + monto + moneda + llave de integridad)
3. El cliente abre el Web Checkout de Wompi con esos datos (la web redirige; la app lo abre con url_launcher)
4. Usuario completa el pago en Wompi
5. Wompi notifica al backend: POST /api/v1/payments/wompi-webhook/
6. Backend verifica el checksum del evento (autenticidad)
7. Backend actualiza estado: Orden → PAGADO, Obra → VENDIDA
8. Backend registra los avisos de la compra (bandeja y correo)
```

El uso de firmas criptográficas en ambos sentidos garantiza que:
- Wompi solo acepta inicios de pago con la firma de integridad de nuestro servidor (no se puede manipular el monto desde el cliente)
- El servidor solo acepta notificaciones con el checksum de Wompi (no se puede forjar una confirmación de pago)

Por defecto apunta al **sandbox** de Wompi (`WOMPI_BASE_URL`), el entorno de pruebas. Para producción se requiere cuenta verificada con Wompi Colombia y credenciales de producción.

### 5.4 Cloudinary — CDN y Almacenamiento de Media

**Cloudinary** es el backend de almacenamiento de todas las imágenes de la plataforma. Sus características clave:

- **Persistencia garantizada:** las imágenes sobreviven cualquier redeploy del servidor
- **CDN global:** las imágenes se sirven desde el nodo geográficamente más cercano al usuario
- **Transformaciones automáticas:** se puede pedir versiones redimensionadas, recortadas o comprimidas de la misma imagen vía URL, sin procesar nada en el servidor
- **Gestión de assets:** dashboard de Cloudinary muestra todas las imágenes subidas, carpetas, uso de ancho de banda

La configuración es **condicional en Django**: el backend detecta si las credenciales de Cloudinary están definidas en las variables de entorno. En desarrollo sin credenciales, usa el filesystem local; en producción con credenciales, usa Cloudinary. Esta transparencia es posible gracias al patrón **Storage Backend** de Django.

### 5.5 Inteligencia Artificial

El sistema integra IA en cuatro funcionalidades distintas, con la cadena de la sección 3.2: Groq → Gemini → reglas locales, y en los afiches Gemini → heurística.

#### Chat Conversacional — Asistente Cultural
El endpoint `POST /api/v1/chat/` recibe un mensaje del usuario y responde en lenguaje natural. Accesible a usuarios anónimos (se identifica la sesión por IP) y autenticados (por su usuario). El historial corto de cada conversación se guarda en caché.

El chatbot tiene **contexto del sistema** que lo instruye a ser un asistente cultural de Nariño: conoce la plataforma, sus funcionalidades, y puede responder preguntas sobre arte, música y eventos locales.

**Cadena de prioridad:**
1. Groq y Gemini, en el orden de `AI_PROVIDERS`
2. Respuestas de respaldo basadas en reglas si ningún proveedor responde

#### Descubrimiento Musical — Recomendaciones por Lenguaje Natural
El endpoint `POST /api/v1/music-discovery/recommendations/` convierte una consulta en texto ("bandas de rock en Pasto") en **filtros estructurados** que se aplican sobre la base de datos de músicos. El resultado es una lista de músicos que coinciden con la intención del usuario, sin que este necesite conocer los filtros disponibles.

**Técnica:** el modelo de lenguaje extrae del texto libre los géneros, la ciudad y el tipo de agrupación (solista, banda, DJ o colectivo) y los mapea a los campos de la base de datos. Los géneros solo pueden ser de la tabla de géneros, para que el filtro encuentre algo.

#### Mejora de Obras — AI Enhancement
El endpoint `POST /artworks/{id}/ai-enhance/` genera automáticamente:
- **Tags descriptivos:** palabras clave que describen la obra (técnica, estilo, temática)
- **Descripción enriquecida:** texto más elaborado basado en los metadatos de la obra

Esto ayuda al artista a mejorar la visibilidad de sus obras en búsquedas sin requerir habilidades de redacción.

#### Extracción de Datos de Afiches de Eventos
El endpoint `POST /api/v1/events/extract-from-flyer/` analiza la imagen de un afiche (solo con Gemini, que lee imágenes) y extrae automáticamente: título del evento, fecha, lugar, tipo y descripción. Quien crea el evento (en la web o en la app) sube el afiche y recibe una sugerencia: el formulario llena los campos vacíos y pregunta antes de reemplazar lo que ya se escribió. La sugerencia nunca sale publicada, y el evento que crea un artista queda en revisión hasta que un administrador lo aprueba.

---

## 6. Base de Datos y Estructura de Datos

### 6.1 Elección de PostgreSQL

PostgreSQL es la base de datos relacional del sistema, elegida por:

- **Transacciones ACID:** garantías de atomicidad, consistencia, aislamiento y durabilidad — críticas para pagos y subastas
- **Tipos avanzados:** `JSONField` para datos semi-estructurados (tags de IA, datos de los avisos, respuesta de Wompi) y `UUIDField` para IDs únicos globales
- **Locking pesimista:** `SELECT FOR UPDATE` para concurrencia en pujas, pagos y moderación
- **Índices potentes:** índices compuestos para las consultas más frecuentes

### 6.2 Modelo Relacional Principal

```
User (entidad central)
├── ArtistProfile (1:1) — datos del artista
│   └── Artwork (1:N) — obras del artista
│       ├── ArtworkImage (1:N) — galería
│       └── Category (N:1) — categoría
├── MusicianProfile (1:1) — datos del músico
│   ├── MusicGenre (N:M) — géneros musicales
│   └── MusicalWork (1:N) — obras musicales
├── Cart (1:1) — carrito activo del usuario
│   └── CartItem (1:N) → Artwork
├── Favorite (1:N) → Artwork
├── Notification (1:N) — bandeja de avisos
└── Order (1:N) — historial de órdenes
    ├── OrderItem (1:N) → Artwork
    └── Transaction (1:N) — intentos de pago en Wompi

Auction → Artwork (1:1)
├── Bid (1:N) → User (pujador)
└── payment_order (1:1) → Order — la orden de pago del ganador

Event (organizer → User: artista, gestor o administrador)
├── EventRegistration (1:N) → User
└── featured_musicians (N:M) → MusicianProfile

Follow (tabla intermedia User → ArtistProfile)
MusicianFollower y MusicianReview (User → MusicianProfile)
NotificationLog, ActivityLog, EmailVerification y PasswordReset (registros técnicos por usuario)
```

### 6.3 Estrategias de Optimización de Queries

**Evitar el problema N+1:** Al consultar una lista de obras con sus categorías, sin optimización Django haría una query por obra para obtener su categoría (N+1 queries para N obras). Se usa:

- `select_related()` para relaciones ForeignKey/OneToOne (hace JOIN en SQL)
- `prefetch_related()` para relaciones ManyToMany y reversas (hace query separada optimizada en batch)

**Índices en campos de filtro:** Los campos más usados en filtros y ordenamientos tienen índices explícitos. En las obras, índices compuestos de estado, artista y categoría con la fecha de creación, y un índice por precio. Así las consultas del catálogo siguen siendo rápidas cuando crece el número de registros.

**Paginación en los listados:** Los listados se paginan por número de página (`PageNumberPagination`), y el cliente puede pedir hasta 100 registros por página (`page_size`). La única excepción es la lista de géneros musicales, un catálogo pequeño que se devuelve completo.

### 6.4 Migración y Versionado del Esquema

Django Migrations mantiene un historial versionado de todos los cambios en el esquema de la base de datos. Cada cambio (agregar campo, crear tabla, modificar índice) se representa como una migración reversible que puede aplicarse y revertirse de forma controlada.

En producción, las migraciones se ejecutan automáticamente al iniciar el servidor antes de aceptar tráfico, y el worker de Celery espera a que terminen antes de arrancar. La CI comprueba en cada cambio que no falte ninguna migración (`makemigrations --check`).

---

## 7. Despliegue y Operaciones (DevOps)

### 7.1 Entornos

| Entorno | Infraestructura | Propósito |
|---------|----------------|-----------|
| **Desarrollo** | Máquina local | Django con SQLite y sin Redis por defecto; caché, WebSockets y tareas en memoria |
| **Integración continua** | GitHub Actions | Pruebas, análisis y build de cada cliente, y e2e con PostgreSQL 16 real |
| **Producción** | Railway | Plataforma de hosting con PostgreSQL y Redis managed |

**Desarrollo sin servicios externos:** Con las variables por defecto, el backend arranca con SQLite, caché en memoria, capa de WebSockets en memoria y tareas de Celery ejecutadas en el mismo proceso. Así se puede trabajar sin levantar PostgreSQL ni Redis; con `DB_ENGINE` y `REDIS_URL` se usan los servicios reales. El backend también tiene un `Dockerfile` que reproduce el arranque de producción.

**Integración continua:** Cuatro workflows de GitHub Actions corren en cada PR hacia `develop` o `main` cuando cambia la parte que revisan; los tres primeros también en cada push a esas ramas. Son: backend (ruff, migraciones pendientes, pruebas y cobertura), web (tipos, lint, pruebas y build), app (análisis, pruebas y APK de prueba) y e2e (Playwright contra el backend y la web reales, más un informe de Lighthouse). Un PR solo se fusiona con todos en verde.

**Railway en producción:** Plataforma de hosting que maneja el deployment automático desde el repositorio Git. Provee PostgreSQL y Redis como servicios managed (el equipo no gestiona infraestructura de base de datos manualmente).

### 7.2 Variables de Entorno

Toda configuración sensible se maneja mediante variables de entorno, nunca hardcodeada en el código:

```
# Base de datos
DB_ENGINE=django.db.backends.postgresql
DB_NAME=...  DB_USER=...  DB_PASSWORD=...  DB_HOST=...  DB_PORT=...

# Redis
REDIS_URL=redis://...

# Seguridad
SECRET_KEY=...
ALLOWED_HOSTS=...
CORS_ALLOWED_ORIGINS=...
NUM_PROXIES=1

# Servicios externos
CLOUDINARY_CLOUD_NAME=...
CLOUDINARY_API_KEY=...
CLOUDINARY_API_SECRET=...
WOMPI_PUBLIC_KEY=...
WOMPI_PRIVATE_KEY=...
WOMPI_INTEGRITY_KEY=...
WOMPI_EVENTS_SECRET=...
RESEND_API_KEY=...
GROQ_API_KEY=...
GEMINI_API_KEY=...
```

La librería `python-decouple` lee estas variables con valores por defecto seguros para desarrollo. En producción, el sistema falla explícitamente al arrancar (fail-fast) si `SECRET_KEY` tiene el valor por defecto, si falta `ALLOWED_HOSTS` o `WOMPI_EVENTS_SECRET`, o si `NUM_PROXIES` no es válido, evitando errores sutiles en runtime.

### 7.3 Servidor de Producción (ASGI)

El servidor HTTP estándar de Django (WSGI) no soporta WebSockets. En producción se usa **Daphne** (servidor ASGI) que maneja tanto peticiones HTTP tradicionales como conexiones WebSocket en el mismo proceso. Esto simplifica el deployment — no se necesita un servidor separado para WebSockets.

### 7.4 Proceso de Inicio en Producción

Al arrancar el servidor en Railway, un script ejecuta en secuencia:

1. **Migraciones de base de datos** — aplica cualquier cambio nuevo en el esquema
2. **Archivos estáticos** — `collectstatic`, servidos por WhiteNoise
3. **Géneros musicales** — crea o actualiza el catálogo de géneros
4. **Creación del superusuario** — si no existe, crea la cuenta de administrador con credenciales de variables de entorno
5. **Inicio del servidor Daphne** — comienza a aceptar tráfico HTTP y WebSocket

El worker de Celery corre como un proceso separado en Railway: espera a que terminen las migraciones y arranca con Beat incluido, consumiendo la cola de tareas asíncronas y lanzando las periódicas.

---

## 8. Escalabilidad

### 8.1 Escalado Horizontal del Backend

Django es **stateless por diseño**: cada petición HTTP puede ser manejada por cualquier instancia del servidor sin necesidad de información de sesión local. El estado compartido vive fuera del proceso: caché, colas y canal de WebSockets en Redis, y la lista negra de tokens en PostgreSQL.

Esto permite agregar más instancias del servidor sin coordinación especial. Un load balancer distribuye el tráfico entre las instancias disponibles.

```
Usuario
   │
   ▼
Load Balancer
   ├── Django Instance 1
   ├── Django Instance 2
   └── Django Instance 3 ── Redis (estado compartido)
                              PostgreSQL (datos)
```

### 8.2 Escalado de WebSockets

Los WebSockets de subastas escalan con el mismo mecanismo. El Channel Layer de Redis actúa como bus de mensajes: cuando el servidor A recibe una puja, la publica en Redis; todos los servidores (A, B, C) que tienen usuarios suscritos a esa subasta reciben el mensaje y lo reenvían a sus clientes.

### 8.3 Escalado de la Base de Datos

PostgreSQL escala verticalmente (más CPU/RAM en el mismo nodo) para la mayoría de los casos. Para cargas muy altas se puede agregar **réplicas de lectura**: las queries de lectura (que son la mayoría del tráfico) van a réplicas; solo las escrituras van al nodo primario.

### 8.4 Escalado de Tareas Asíncronas

Los workers de Celery escalan horizontalmente de forma independiente al servidor web. En períodos de alta carga (muchas subastas cerrando simultáneamente, muchos emails en cola), se agregan más workers sin tocar el servidor principal. Para eso, Beat debe pasar a un proceso propio: hoy corre dentro del worker (`--beat`), y si cada worker lo llevara, las tareas periódicas se lanzarían varias veces.

### 8.5 CDN para Media

Cloudinary sirve las imágenes desde su CDN, así que no requiere escalar manualmente: el tráfico de imágenes no pasa por el backend, y cada nodo del CDN guarda en caché las imágenes que más se piden cerca de sus usuarios.

### 8.6 Escalado de Caché

Hoy el caché Redis guarda las categorías y el contexto del asistente; los demás datos que cambien poco pueden sumarse con el mismo mecanismo. Si Redis necesita escalar, se puede usar Redis Cluster que distribuye los datos entre múltiples nodos.

---

## 9. Buenas Prácticas Implementadas

### Seguridad
- Argon2 para hashing de contraseñas
- JWT con rotación de refresh tokens y blacklist
- RBAC con permisos declarativos por endpoint
- Rate limiting diferenciado por tipo de usuario y endpoint, con la IP real detrás del proxy (`NUM_PROXIES`)
- Verificación del checksum SHA-256 de los webhooks de pago, comparado en tiempo constante
- WebSocket de subastas de solo lectura: las pujas pasan por la API autenticada
- Variables de entorno para toda configuración sensible
- CORS configurado explícitamente para el dominio del frontend

### Calidad de Código
- TypeScript estricto en el frontend — errores detectados en compilación
- Serializers de DRF como capa de validación explícita
- Service Layer para encapsular lógica de negocio compleja
- Pruebas por módulo en el backend (runner de Django con `APITestCase`), en la web (Vitest y Testing Library) y en la app (`flutter_test`), más pruebas e2e con Playwright
- Cobertura: la CI exige al menos 95 % en el backend y 90 % en cada grupo crítico (pagos, subastas, eventos, usuarios, tienda e IA); en la práctica, las tres suites se mantienen al 100 %
- Cada commit compila por sí solo y cada PR se fusiona solo con la CI en verde (Git Flow: `feature/*` → `develop` → `main`)

### Resiliencia
- Fallback en cascada para el servicio de IA (Groq → Gemini → reglas locales)
- Fallback de email (Resend → SMTP), y reintentos de los correos de avisos en Celery
- Los avisos se encolan solo si la transacción se confirma: una operación revertida no envía nada
- Caché, WebSockets y tareas en memoria si no hay Redis configurado
- Transacciones atómicas con rollback en operaciones críticas
- Locking pesimista para prevenir race conditions en subastas y pagos

### Mantenibilidad
- Estructura modular por dominio
- Un directorio por módulo con sus modelos, vistas, serializers, URLs y tests
- Variables CSS semánticas para consistencia visual
- Componentes React reutilizables con props tipados (TypeScript)

### Observabilidad
- Logging estructurado en JSON hacia la salida estándar
- Middleware de auditoría que registra actividad de usuarios
- Endpoint `/health/` para monitoreo de disponibilidad
- Registro de cada aviso enviado (`NotificationLog`), visible para el administrador en la web

---

## 10. Flujos de Datos Principales

### 10.1 Flujo de Compra de Obra

```
1. Usuario navega catálogo (/artworks)
   → Frontend consulta GET /api/v1/artworks/ (con filtros de técnica, precio y orden)
   → TanStack Query cachea los resultados

2. Usuario agrega obra al carrito
   → Si autenticado: POST /api/v1/marketplace/cart/items/ → persiste en PostgreSQL
   → Si anónimo: agrega a cartStore → persiste en localStorage y pasa al servidor al iniciar sesión

3. Usuario va a checkout (/checkout)
   → POST /api/v1/marketplace/checkout/ crea la orden
   → POST /api/v1/payments/initiate/: referencia y firma de integridad SHA-256
   → Frontend redirige al Web Checkout de Wompi

4. Usuario completa pago en Wompi
   → Wompi notifica: POST /api/v1/payments/wompi-webhook/
   → Backend verifica el checksum → actualiza Orden (PAGADO), Artwork (VENDIDA)
   → NotificationService registra los avisos de la compra
   → Celery envía los correos de confirmación

5. Frontend muestra la página de resultado (/payment/success, /payment/pending o /payment/declined)
```

### 10.2 Flujo de Subasta en Tiempo Real

```
1. Artista crea subasta para su obra
   → POST /api/v1/auctions/ → subasta PENDIENTE (puede editarla o cancelarla mientras espera)
   → Un administrador la aprueba → subasta ACTIVA, obra EN_SUBASTA

2. Compradores entran a la sala (/auctions/{id})
   → El cliente abre WebSocket a /ws/auctions/{id}/
   → Server envía estado actual (precio, mejor postor, estado y cierre)

3. Comprador puja
   → POST /api/v1/auctions/{id}/bid/ (autenticado)
   → Backend: SELECT FOR UPDATE (locking pesimista)
   → Valida: subasta activa y ya iniciada, no es su propia subasta, monto > precio actual
   → Persiste Bid en PostgreSQL y libera el lock al confirmar la transacción
   → Broadcast por el WebSocket a todos los clientes conectados: nuevo precio
   → Todos los clientes actualizan el precio simultáneamente

4. Celery Beat cierra la subasta (cada 60s revisa subastas vencidas)
   → AuctionService.close_auction() → marca ganador y crea su orden de pago con plazo
   → NotificationService → avisos al ganador, al artista y a los demás postores (bandeja y correo)
   → Si el ganador no paga en el plazo (48 h por defecto), Celery cancela la orden
```

### 10.3 Flujo de Descubrimiento Musical con IA

```
1. Usuario escribe consulta en lenguaje natural
   → "Busco bandas de rock en Pasto"

2. POST /api/v1/music-discovery/recommendations/
   → AIService extrae filtros del texto (Groq → Gemini → reglas):
     - géneros: Rock (solo de la tabla de géneros)
     - ciudad: Pasto
     - tipo de agrupación: BANDA

3. Backend construye filtros sobre MusicianProfile activos:
   → genres__name__in=[Rock], city__icontains=Pasto, aggregation_type=BANDA

4. Devuelve lista de músicos que coinciden
   → La web o la app muestra los perfiles con foto y géneros
```

---

## 11. Conexión entre Componentes (Diagrama de Servicios)

```
┌─────────────────────────────────────────────────────────────┐
│  CLIENTES: Web (React SPA) y App móvil (Flutter)             │
│  Web: TanStack Query │ Zustand │ React Hook Form │ Axios     │
│  App: Riverpod │ go_router │ Dio │ WebSocket                 │
└────────────────────────────────┬────────────────────────────┘
                                 │ HTTP + WebSocket
                                 ▼
┌─────────────────────────────────────────────────────────────┐
│               BACKEND (Django + Channels + Celery)           │
│                                                              │
│  ┌──────────┐  ┌──────────┐  ┌──────────┐  ┌──────────┐   │
│  │ REST API │  │ WebSocket│  │  Celery  │  │ Services │   │
│  │  (DRF)   │  │ Consumer │  │  Workers │  │  Layer   │   │
│  └────┬─────┘  └────┬─────┘  └────┬─────┘  └────┬─────┘   │
└───────┼─────────────┼─────────────┼──────────────┼─────────┘
        │             │             │              │
   ┌────▼──┐    ┌─────▼─────┐  ┌───▼───┐    ┌────▼──────────┐
   │ Post- │    │   Redis   │  │ Redis │    │  Servicios    │
   │ greSQL│    │ (Channels │  │(Colas)│    │  Externos:    │
   │       │    │  Layer)   │  │       │    │  Cloudinary   │
   └───────┘    └───────────┘  └───────┘    │  Wompi        │
                                            │  Resend/SMTP  │
                                            │  Groq, Gemini │
                                            └───────────────┘
```

Cada servicio externo tiene una **interfaz de integración** definida en el código: `services/payment_service.py` (Wompi), `services/email_service.py` (Resend y SMTP) y `services/llm.py` con `services/ai_service.py` (Groq y Gemini). Cloudinary entra como backend de almacenamiento de Django (`django-cloudinary-storage`), sin una clase propia. Si un proveedor externo cambia o necesita reemplazarse, solo se modifica el módulo o la configuración correspondiente — el resto del sistema no necesita cambios.

---

## 12. Decisiones Técnicas Clave (Architecture Decision Records)

### ADR 001 — Service Layer Separado de las Vistas
**Problema:** La lógica de negocio compleja (crear subasta, procesar checkout) mezclada en las vistas hace el código difícil de testear y mantener.  
**Decisión:** Capa de servicios explícita con clases que no dependen del framework HTTP.  
**Resultado:** Las vistas quedan cortas: validan la entrada, llaman al servicio y devuelven la respuesta. Los servicios se prueban directamente, sin pasar por HTTP.

### ADR 002 — WebSockets con Django Channels vs. Server-Sent Events
**Problema:** Todos los que miran una subasta deben ver cada puja al instante, sin recargar.  
**Decisión:** Django Channels (WebSocket) con el canal **de solo lectura**: el servidor empuja cada puja a la sala, y las pujas entran por la API REST, con su autenticación, límites y validación. Escala horizontalmente con Redis Channel Layer.  
**Resultado:** Un solo servidor ASGI (Daphne) maneja HTTP y WebSocket sin infraestructura adicional, y el canal en vivo no abre una segunda puerta para pujar.

### ADR 003 — JWT Stateless vs. Sesiones Django
**Problema:** El sistema necesita escalar horizontalmente — las sesiones de servidor son stateful y no escalan.  
**Decisión:** JWT stateless con refresh token en blacklist. Las instancias del servidor no comparten estado de sesión.  
**Resultado:** Cualquier instancia valida la firma de cualquier token sin sesiones guardadas en el servidor. El logout y el cambio de clave siguen siendo posibles: los refresh tokens van a la lista negra en base de datos, y el access token vence a los 30 minutos.

### ADR 004 — Cloudinary para Almacenamiento de Media
**Problema:** Railway tiene filesystem efímero — las imágenes se perderían al redeployar.  
**Decisión:** Cloudinary como backend de storage para todas las imágenes.  
**Resultado:** Las imágenes persisten indefinidamente, se sirven desde CDN global, y el sistema funciona igualmente en desarrollo (filesystem local) y producción (Cloudinary).

### ADR 005 — Todos los Emails desde Django
**Problema:** Al principio, los emails de negocio (subastas, pagos, eventos) salían por un flujo de N8N, un servicio aparte que había que desplegar y mantener junto al backend.  
**Decisión:** Django arma y envía todos los emails. Los de cuenta (verificación y restablecimiento de la clave) salen en la misma petición; los de los avisos de negocio salen por Celery con reintentos, después de confirmarse la transacción, y cada uno queda en `NotificationLog`.  
**Resultado:** Un solo lugar para el contenido y el envío de los correos, con pruebas automáticas, y un servicio menos en producción.

### ADR 006 — Fallback en Cascada para IA
**Problema:** Los servicios de IA externos pueden no estar disponibles: falta la llave, se agota la cuota gratuita del día (la API responde 429) o el servicio se cae.  
**Decisión:** Tres niveles de fallback dentro de Django: Groq → Gemini → reglas basadas en palabras clave. Groq va primero porque responde en cerca de 1 s de forma estable; las imágenes van solo a Gemini, el único con visión.  
**Resultado:** Las funcionalidades de IA siempre responden aunque degraden en calidad, y con las llaves de capa gratuita no hay cobros: al agotar la cuota solo se pasa al siguiente nivel.

---

## 13. Resumen de Tecnologías

| Categoría | Tecnología | Propósito |
|-----------|-----------|-----------|
| **Backend framework** | Django 5.1.7 + DRF | API REST, ORM, admin |
| **Tiempo real** | Django Channels (ASGI) | WebSockets para subastas |
| **Tareas asíncronas** | Celery + Celery Beat | Colas, tareas periódicas |
| **Broker de mensajes** | Redis | Colas Celery + Channel Layer |
| **Caché** | Redis (django-redis) | Caché de datos frecuentes |
| **Base de datos** | PostgreSQL | Datos relacionales |
| **Autenticación** | JWT (SimpleJWT) | Tokens stateless |
| **Hashing** | Argon2 | Contraseñas seguras |
| **Almacenamiento** | Cloudinary | CDN de imágenes |
| **Pagos** | Wompi | Pasarela de pago colombiana |
| **Email** | Resend / SMTP | Email transaccional |
| **IA** | Groq y Gemini (Google), por HTTPS | Chat, descubrimiento musical, mejora de obras y lectura de afiches |
| **Frontend framework** | React 19 + TypeScript | SPA de la plataforma |
| **Build tool** | Vite | Bundling y desarrollo |
| **Routing** | React Router v7 | Navegación SPA |
| **Estado servidor** | TanStack Query | Caché y sync de datos de API |
| **Estado cliente** | Zustand | Estado de sesión y UI |
| **Forms** | React Hook Form + Zod | Validación declarativa |
| **Estilos** | Tailwind CSS | Clases utilitarias + tokens |
| **HTTP client** | Axios | Peticiones HTTP con interceptores |
| **App móvil** | Flutter + Riverpod + go_router + Dio | App para Android |
| **Pruebas** | Django test, Vitest, flutter_test y Playwright | Pruebas del backend, la web, la app y e2e |
| **Integración continua** | GitHub Actions | Pruebas, análisis y build en cada PR |
| **Hosting backend** | Railway | PaaS con PostgreSQL y Redis |

---

*Documento generado para la exposición de grado del proyecto Nariño Cultura — Ecosistema Digital Cultural del Departamento de Nariño, Colombia.*  
*Universidad Cooperativa de Colombia (UCC) × Corpocarnaval — 2025*
