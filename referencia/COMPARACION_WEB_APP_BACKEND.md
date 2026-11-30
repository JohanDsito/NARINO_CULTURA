# Inventario comparativo: Nariño Cultura (rama develop)

Lectura de solo lectura, 2026-11-29. No se editó nada del repo.

Abreviaturas de rutas (relativas a la raíz del repositorio):
- BE = `Backend/narinocultura_backend`
- WEB = `Front/Narino_Front/src`
- APP = `narino_mobile/lib`

Permiso por defecto de DRF: `IsAuthenticated` (`BE/config/settings/base.py:145`). Donde una vista no declara permisos, figura como "auth (default)".

---

## A. Endpoints del backend

Prefijo `/api/v1/` (`BE/config/urls.py:37-48`). Fuera de ese prefijo: `/health/` (AllowAny), `/api/schema/`, `/api/docs/` (drf_spectacular), `/admin/` (Django admin), `/` (api_root, función sin DRF).

### Users / auth (`BE/apps/users/urls.py`, `views.py`)
| Método | Ruta | Vista | Permiso |
|---|---|---|---|
| POST | auth/register/ | RegisterAPIView | anónimo (throttle AuthAnon) |
| GET / POST | auth/verify-email/ | VerifyEmailAPIView (GET devuelve HTML, POST JSON `token`) | anónimo |
| POST | auth/resend-verification/ | ResendVerificationAPIView | anónimo (throttle) |
| POST | auth/login/ | LoginAPIView | anónimo (throttle AuthAnon) |
| POST | auth/token/refresh/ | TokenRefreshAPIView | anónimo |
| POST | auth/logout/ | LogoutAPIView | auth (default) |
| POST | auth/password-reset/ | PasswordResetRequestAPIView | anónimo (throttle) |
| POST | auth/password-reset/confirm/ | PasswordResetConfirmAPIView | anónimo |
| DELETE | auth/delete-account/ | DeleteAccountAPIView (body `password`) | auth |
| GET / PUT / PATCH | users/me/ | MeAPIView | auth (default) |
| PATCH / POST | users/me/password/ | MePasswordAPIView | auth (default) |

### Artists (router, `BE/apps/artists/`)
| Método | Ruta | Vista | Permiso |
|---|---|---|---|
| GET | artists/ | ArtistProfileViewSet.list (público = is_public; autenticado suma el propio) | anónimo |
| POST | artists/ | create | auth (default) |
| GET | artists/{slug}/ | retrieve | anónimo |
| PUT / PATCH / DELETE | artists/{slug}/ | update/destroy (solo dueño) | auth |
| GET | artists/me/ | me | auth |
| GET | artists/following/ | following | auth |
| POST | artists/{slug}/follow/ | follow (toggle) | auth |
| GET | artists/{slug}/followers/ | followers (solo dueño) | auth |

### Artworks (`BE/apps/artworks/`)
| Método | Ruta | Vista | Permiso |
|---|---|---|---|
| GET | artworks/categories/ | CategoryViewSet (cache 1 h, lookup slug, paginado) | anónimo |
| GET | artworks/ | ArtworkViewSet.list (públicas: DISPONIBLE, EN_SUBASTA, VENDIDA; `?artist=slug`, `?mine=true`) | anónimo |
| POST | artworks/ | create (requiere perfil de artista) | auth + owner-or-read-only |
| GET | artworks/{id}/ | retrieve (suma vista por usuario/IP) | anónimo |
| PUT / PATCH / DELETE | artworks/{id}/ | update/destroy | dueño |
| DELETE | artworks/{id}/delete/ | admin_delete | admin |
| POST | artworks/{id}/ai-enhance/ | ai_enhance (throttle IA) | dueño (get_object) |

### Marketplace (`BE/apps/marketplace/urls.py`) — todas auth (default)
| Método | Ruta | Vista | Permiso |
|---|---|---|---|
| GET | marketplace/cart/ | CartAPIView | auth |
| POST / DELETE | marketplace/cart/items/ | CartItemsAPIView | auth |
| GET / POST / DELETE | marketplace/favorites/ | FavoritesAPIView (lista sin paginar) | auth |
| POST | marketplace/checkout/ | CheckoutAPIView (`order_type`) | auth |
| GET | marketplace/orders/ | OrdersAPIView (paginado, solo propias) | auth |
| GET | marketplace/orders/{id}/ | OrderDetailAPIView (admin ve todas) | auth |
| GET | marketplace/sales/ | SalesAPIView (ventas del artista) | auth |

### Payments (`BE/apps/payments/urls.py`)
| Método | Ruta | Vista | Permiso |
|---|---|---|---|
| POST | payments/initiate/ | InitiatePaymentAPIView | auth |
| POST | payments/wompi-webhook/ | WompiWebhookAPIView (firma X-Event-Checksum) | anónimo (sin auth) |
| GET | payments/transactions/ | TransactionListAPIView (propias; admin todas) | auth |
| GET | payments/transactions/{id}/receipt/ | TransactionReceiptAPIView | dueño o admin |

### Auctions (`BE/apps/auctions/`)
| Método | Ruta | Vista | Permiso |
|---|---|---|---|
| GET | auctions/ | list (pendientes solo vendedor/admin; `?status`, `?mine`, `?participating`) | anónimo |
| POST | auctions/ | create (servicio exige rol ARTISTA) | auth |
| GET | auctions/{id}/ | retrieve | anónimo |
| PUT / PATCH / DELETE | auctions/{id}/ | update/destroy (solo PENDIENTE; vendedor o admin) | auth + IsAuctionSellerOrAdmin |
| GET | auctions/{id}/bids/ | bids (paginado) | anónimo |
| POST | auctions/{id}/bid/ | bid | auth |
| POST | auctions/{id}/close/ | close (servicio: vendedor o admin) | auth |
| POST | auctions/{id}/approve/ | approve | admin |
| POST | auctions/{id}/reject/ | reject | admin |
| WS | ws/auctions/{auction_id}/ | AuctionConsumer (`BE/config/routing.py:6`; `connect` no valida token) | sin auth |

### Events (`BE/apps/events/`)
| Método | Ruta | Vista | Permiso |
|---|---|---|---|
| GET | events/ | list (publicados; ARTISTA ve los propios; filtros `event_type`, `is_published`, `start_date__gte/lte`) | anónimo |
| POST | events/ | create | ARTISTA, GESTOR_CULTURAL, ADMINISTRADOR |
| GET | events/{id}/ | retrieve | anónimo (si publicado) |
| PUT / PATCH / DELETE | events/{id}/ | update/destroy | organizador o admin |
| POST | events/extract-from-flyer/ | extract_from_flyer (IA; multipart `flyer` o `image_url`/`flyer_text`) | ARTISTA, GESTOR, ADMIN (+throttle IA) |
| POST | events/{id}/approve/ | approve (publica y notifica) | admin |
| POST | events/{id}/reject/ | reject (solo no publicados; borra) | admin |
| POST / DELETE | events/{id}/register/ | register / unregister | auth |

### Musicians (`BE/apps/musicians/`)
| Método | Ruta | Vista | Permiso |
|---|---|---|---|
| GET | musicians/genres/ | MusicGenreViewSet (sin paginar) | anónimo |
| GET | musicians/ | list (is_active; `search`, `genre`, `city`, `region`, `aggregation_type`, `is_verified`) | anónimo |
| POST | musicians/ | create | auth |
| GET | musicians/{slug}/ | retrieve | anónimo |
| PUT / PATCH / DELETE | musicians/{slug}/ | update/destroy (propio) | auth |
| GET | musicians/me/ | me | auth |
| GET | musicians/following/ | following | auth |
| POST | musicians/{slug}/follow/ | follow (toggle, devuelve `following`) | auth |
| GET | musicians/{slug}/followers/ | followers (solo dueño) | auth |
| GET | musicians/{slug}/works/ | works (`?type=`) | anónimo |
| POST | musicians/{slug}/works/add/ | add_work (solo dueño) | auth |
| GET / POST | musicians/{slug}/reviews/ | reviews (POST exige sesión, 401 manual) | GET anónimo, POST auth |
| GET / POST / PUT / PATCH / DELETE | musicians/works/ y musicians/works/{id}/ | MusicalWorkViewSet (propias) | auth |
| POST | musicians/works/{id}/view/ | register_view | auth |

### Music discovery y chat (`BE/apps/music_discovery/urls.py`)
| Método | Ruta | Vista | Permiso |
|---|---|---|---|
| POST | music-discovery/recommendations/ | MusicRecommendationView (IA + fallback por palabras clave; throttles) | anónimo |
| POST | chat/ | ChatAPIView (máx. 500 caracteres; throttle `chat`) | anónimo |

### Notifications (`BE/apps/notifications/urls.py`) — auth (default)
| Método | Ruta | Vista |
|---|---|---|
| GET | notifications/ (`?unread=true`) | NotificationListAPIView (paginado) |
| GET | notifications/unread-count/ | NotificationUnreadCountAPIView |
| POST | notifications/read-all/ | NotificationMarkAllReadAPIView |
| POST / PATCH | notifications/{id}/read/ | NotificationMarkReadAPIView (`patch = post`) |

### Administration (`BE/apps/administration/urls.py`) — todas IsAdmin
| Método | Ruta | Vista |
|---|---|---|
| GET / POST | admin/users/ | AdminCreateUserAPIView (GET sin paginar; `search`, `role`, `is_active`, `is_verified`) |
| GET / PUT / PATCH / DELETE | admin/users/{uuid}/ | AdminUserDetailAPIView (protege al último admin) |
| GET | admin/artworks/pending/ | PendingArtworksAPIView (lista sin paginar) |
| POST / PATCH | admin/artworks/{uuid}/moderate/ | ModerateArtworkAPIView (`status` DISPONIBLE o INACTIVA) |
| DELETE | admin/artworks/{uuid}/moderate/ | ModerateArtworkAPIView.delete (borra la obra) |
| GET | admin/transactions/ | AdminTransactionsAPIView (sin paginar) |
| GET | admin/notifications/log/ | AdminNotificationLogAPIView (sin paginar) |
| GET | admin/metrics/ | AdminMetricsAPIView |

### Sistema
| Método | Ruta | Vista | Permiso |
|---|---|---|---|
| GET | health/ | HealthCheckAPIView (BD y caché) | anónimo |

Notas de permisos:
- `IsCulturalManager`, `IsArtist`, `IsBuyer` existen en `BE/utils/permissions.py:13-22` pero no los usa ninguna vista. El rol GESTOR_CULTURAL solo aparece en permisos de eventos.
- Paginación por defecto: `PageNumberPagination`, tamaño 20, `page_size` hasta 100 (`BE/utils/pagination.py`, `BE/config/settings/base.py:146-147`).

---

## B. Funcionalidades por área

Estado: **completo** = flujo de UI y llamada al backend; **parcial** = falta una parte visible; **solo API** = endpoint o función definido sin pantalla; **no encontrado** = no hay rastro en el código.

| Área | Funcionalidad | Endpoint(s) | Web | App | Notas |
|---|---|---|---|---|---|
| Auth y cuenta | Registro | POST auth/register/ | completo `/register` (`WEB/components/auth/register-form.tsx`) | completo `/register` (`APP/features/auth/presentation/screens/register_screen.dart`) | Web recoge teléfono y no lo envía (ver D13). App envía `accept_privacy_policy: true` fijo (`APP/features/auth/data/auth_service.dart:39`). |
| Auth y cuenta | Verificación de correo | POST auth/verify-email/ | completo `/verify-email` (`WEB/pages/auth/VerifyEmailPage.tsx`) | parcial: pantalla de espera `/verify-email-pending` sin llamar a verify | El correo enlaza a la web `/verify-email` (`BE/services/email_service.py:148-150`). |
| Auth y cuenta | Reenviar verificación | POST auth/resend-verification/ | solo API (no llamado) | completo (`APP/features/auth/data/auth_repository.dart:88-90`) | |
| Auth y cuenta | Login | POST auth/login/ | completo `/login` | completo `/login` | |
| Auth y cuenta | Refresco de token | POST auth/token/refresh/ | completo (`WEB/api/axiosInstance.ts:34-54`) | completo (`APP/core/network/interceptors/auth_interceptor.dart`) | Rotación de refresh en ambos. |
| Auth y cuenta | Cerrar sesión | POST auth/logout/ | completo (`WEB/api/auth.api.ts`, `logout`) | completo (`APP/features/auth/data/auth_repository.dart:105`) | |
| Auth y cuenta | Recuperar clave (solicitud) | POST auth/password-reset/ | completo `/forgot-password` | completo `forgot_password_screen.dart` | |
| Auth y cuenta | Restablecer clave (confirmar) | POST auth/password-reset/confirm/ | completo `/reset-password` | no encontrado (sin llamada en APP) | Enlace del correo va a la web (`BE/services/email_service.py:178-180`). |
| Auth y cuenta | Cambio de clave | PATCH/POST users/me/password/ | completo (`WEB/components/profile/change-password-section.tsx`, POST) | completo `change_password_screen.dart` (PATCH, `account_security_service.dart:13-17`) | Backend acepta ambos métodos (`BE/apps/users/views.py:253-254`). |
| Auth y cuenta | Consentimiento (política de privacidad) | campo `accept_privacy_policy` en register | completo (checkbox `termsAccepted`) | parcial: `terms_check.dart` en UI, pero el servicio envía `true` fijo | Backend exige `true` (`BE/apps/users/serializers.py:16-28`). |
| Auth y cuenta | Borrar cuenta | DELETE auth/delete-account/ | completo `/profile` (`delete-account-section.tsx`) | completo `/profile/delete-account` | 409 si hay pago en curso (`BE/apps/users/views.py:311-317`). El 204 lleva cuerpo, que DRF no entrega. |
| Auth y cuenta | Cambio de correo | no encontrado | no encontrado | no encontrado | No hay endpoint ni pantalla. |
| Auth y cuenta | Sesiones (ver/cerrar otras) | no encontrado | no encontrado | no encontrado | Solo logout del refresh actual. |
| Auth y cuenta | Preferencias de avisos | no encontrado | no encontrado | no encontrado | No hay modelo ni endpoint de preferencias. |
| Perfil | Ver/editar perfil propio (nombre, avatar) | GET/PATCH users/me/ | completo `/profile` (`WEB/pages/user/UserProfilePage.tsx`) | completo `/profile`, `/profile/edit` (`edit_profile_screen.dart`) | Web sube avatar con `avatar` (`WEB/api/auth.api.ts:90`). |
| Perfil | Perfil de artista (crear/editar) | POST/PATCH artists/ | completo `/dashboard/profile` (`artist-profile-form.tsx`) | parcial: `/artistic-profile` (registro) y `/profile/edit` | |
| Perfil | Perfil de músico (crear/editar) | POST/PATCH musicians/ | completo `/dashboard/musician/profile` | completo (`APP/features/auth/presentation/screens/artistic_profile_screen/musician_step_form.dart`, `edit_profile_screen/edit_profile_music_section.dart`) | |
| Catálogo | Catálogo público y búsqueda | GET artworks/?search=&category=&page= | completo `/artworks` (`ArtworksCatalogPage.tsx:26-32`) | completo `/catalog` (`catalog_screen.dart`) | |
| Catálogo | Filtros (técnica, precio, orden) | GET artworks/?technique=&price_min=&price_max=&ordering= | no (solo búsqueda y categoría) | completo (`APP/features/artworks/presentation/screens/catalog_screen/filtros_sheet.dart`) | Backend soporta todo (`BE/apps/artworks/filters.py:9-15`, `views.py:45`). |
| Catálogo | Categorías | GET artworks/categories/ | completo (select de categoría) | completo (`category_chips.dart`) | |
| Catálogo | Detalle de obra | GET artworks/{id}/ | completo `/artworks/:id` | completo `/artworks/:id` | Suma vistas por usuario o IP (`BE/apps/artworks/views.py:80-88`). |
| Catálogo | Compartir obra | ninguno (cliente) | completo (`share-artwork-button.tsx`) | completo (`artwork_share_sheet.dart`) | |
| Catálogo | Mis obras (listar) | GET artworks/?mine=true | completo `/dashboard/artworks` | completo `/profile/my-artworks` | |
| Catálogo | Crear/editar/borrar obra | POST artworks/, PATCH/DELETE artworks/{id}/ | completo `/dashboard/artworks/new`, `/:id/edit` | completo `/artworks/publish`, `/artworks/:id/edit`; borrar en `my_artworks_screen.dart` | |
| Catálogo | Mejorar descripción con IA | POST artworks/{id}/ai-enhance/ | completo (`ArtworkDetailPage.tsx`, `aiEnhanceArtwork`) | completo (`mejora_ia_provider.dart`, `mejorar_descripcion_ia.dart`) | |
| Favoritos | Favoritos | GET/POST/DELETE marketplace/favorites/ | completo `/favorites` | completo `/marketplace/favorites` | App re-consulta obras aunque el backend ya las trae (D11). |
| Seguir | Seguir artistas | POST artists/{slug}/follow/; GET artists/following/ | completo (`ArtistProfilePage.tsx`, `follow-stats-card.tsx`) | completo (`artist_public_profile_screen/follow_artist_button.dart`, `following_screen.dart`) | |
| Seguir | Seguir músicos | POST musicians/{slug}/follow/; GET musicians/following/ | parcial: estado inicial siempre "no sigue" (D1) | completo (`APP/features/musicians/presentation/providers/seguidos_provider.dart`) | |
| Carrito y pagos | Carrito | GET/POST/DELETE marketplace/cart/ y cart/items/ | completo (`WEB/hooks/useCartSync.ts`, `useCartCount.ts`, `CheckoutPage.tsx`) | completo `/marketplace/cart` (`cart_screen.dart`) | |
| Carrito y pagos | Checkout | POST marketplace/checkout/ | completo `/checkout` | completo `/marketplace/checkout` | |
| Carrito y pagos | Pago Wompi | POST payments/initiate/ | completo: abre `checkout.wompi.co` (`WEB/api/payments.api.ts:26-37`), vuelve a `/payment/success|pending|declined` | completo: `APP/features/marketplace/data/marketplace_service.dart:192-200` + `/marketplace/payment-result` | Web y app usan rutas de retorno distintas. |
| Carrito y pagos | Comprobante de pago | GET payments/transactions/{id}/receipt/ | solo API (`payments.api.ts:47`, sin uso) | no encontrado | El comprobante llega en la orden (`payment.receipt_url`, `BE/apps/marketplace/serializers.py:99-113`). |
| Carrito y pagos | Transacciones propias | GET payments/transactions/ | solo API (`payments.api.ts:40`, sin uso) | no encontrado | |
| Pedidos | Mis compras (listar) | GET marketplace/orders/ | completo `/orders` (`OrdersPage.tsx`) | completo `/marketplace/purchases` (`purchase_history_screen.dart`) | |
| Pedidos | Detalle de pedido | GET marketplace/orders/{id}/ | no encontrado | completo `/marketplace/order/:id` (`order_detail_screen.dart`) | |
| Pedidos | Ventas del artista | GET marketplace/sales/ | completo `/dashboard/sales` y `/dashboard/analytics` (`ArtistAnalyticsPage.tsx`, `getSales`) | completo `/marketplace/sales` (`sales_history_screen.dart`) y `/profile/stats` (`artist_stats_screen.dart`) | No hay endpoint de analíticas propio; todo sale de `marketplace/sales`. |
| Subastas | Lista de subastas | GET auctions/?status= | completo `/auctions` (pestañas En curso / Finalizadas / Canceladas, `AuctionsPage.tsx:16-18`) | completo `/auctions` (`auctions_screen.dart`) | Web no usa `mine` ni `participating`. |
| Subastas | Sala en vivo | GET auctions/{id}/ + WS ws/auctions/{id}/ | completo `/auctions/:id` (`AuctionRoomPage.tsx`, `services/auctionSocket.ts`) | completo `/auctions/:id` (`auction_detail_screen.dart`, `data/auction_ws_client.dart`) | Mensajes WS: `connected`, `snapshot`, `bid_placed`, `auction_closed`. |
| Subastas | Pujar | POST auctions/{id}/bid/ | completo (`placeBid`) | completo (`barra_puja.dart`) | |
| Subastas | Historial de pujas de la subasta | GET auctions/{id}/bids/ | no encontrado | completo (`auctions_service.dart:106`) | |
| Subastas | Mis pujas / mis subastas | GET auctions/?participating=true, ?mine=true | no encontrado | completo `/auctions/history` (`auction_history_screen.dart`) | |
| Subastas | Crear subasta (artista) | POST auctions/ | no encontrado | completo `/auctions/new` (`create_auction_screen.dart`, `auctions_service.dart:138`) | Servicio exige ARTISTA y obra DISPONIBLE (`BE/services/auction_service.py:23-28`). |
| Subastas | Editar/borrar subasta pendiente | PUT/PATCH/DELETE auctions/{id}/ | no encontrado | no encontrado | |
| Subastas | Cerrar subasta | POST auctions/{id}/close/ | solo API (`closeAuction`, `auctions.api.ts:36-41`, sin uso) | no encontrado | |
| Subastas | Aprobar / rechazar subasta | POST auctions/{id}/approve|reject/ | completo `/admin/auctions` (`AdminAuctionsPage.tsx`) | no encontrado | |
| Eventos | Agenda (lista / calendario) | GET events/?start_date__gte=&start_date__lte=&is_published=true | parcial: solo calendario (`WEB/pages/events/EventsPage.tsx:11`, `EventCalendar`) | completo: lista y calendario con alternador (`events_screen.dart`, `eventos_vista_lista.dart`, `eventos_vista_calendario.dart`) | Web no tiene vista de lista. |
| Eventos | Detalle de evento | GET events/{id}/ | completo `/events/:id` | completo `/events/:id` | Mapa: web abre Google Maps (`EventDetailPage.tsx:177`), app tiene `evento_mapa.dart`. |
| Eventos | Inscribirse / cancelar | POST/DELETE events/{id}/register/ | completo (`registerToEvent`, `EventDetailPage`) | completo (`events_service.dart:38,43`) | |
| Eventos | Crear evento (artista/gestor) | POST events/ (JSON o multipart con `flyer`) | completo `/dashboard/events/new` (`ArtistEventCreatePage.tsx`, `event-form-modal.tsx`) | completo `/events/new` (`publish_event_screen.dart`) | Web envía `ticket_url`, que el backend no tiene (D6). |
| Eventos | Crear evento leyendo el afiche con IA | POST events/extract-from-flyer/ | no encontrado | no encontrado | Solo backend (`BE/apps/events/views.py:68-110`). |
| Eventos | Aprobar / rechazar evento | POST events/{id}/approve|reject/ | completo `/admin/events` (`AdminEventsPage.tsx`) | no encontrado | |
| Eventos | Editar / borrar evento | PATCH/DELETE events/{id}/ | solo API (`updateEvent`, `deleteEvent`, sin uso) | no encontrado | |
| Músicos | Directorio de músicos | GET musicians/ (search, genre, city, aggregation_type) | completo `/musicians` (`MusicianDirectoryPage.tsx`) | completo `/musicians` (`musicians_screen.dart`) | |
| Músicos | Perfil de músico | GET musicians/{slug}/ | completo `/musicians/:slug` | completo `/musicians/:slug` | |
| Músicos | Obras musicales (listar) | GET musicians/{slug}/works/ | completo (`MusicianProfilePage.tsx`) | completo (`musician_works_tab.dart`) | |
| Músicos | Publicar obra musical | POST musicians/works/ (web) / POST musicians/{slug}/works/add/ (app) | completo `/dashboard/musician/works/new` | completo `/musicians/works/publish` (`publish_musical_work_screen.dart`) | Dos endpoints distintos para lo mismo (D17). |
| Músicos | Editar / borrar obra musical | PATCH/DELETE musicians/works/{id}/ | completo `/dashboard/musician/works/:id/edit` y listado | no encontrado | |
| Músicos | Registrar vista de obra musical | POST musicians/works/{id}/view/ | solo API (`registerWorkView`, sin uso) | no encontrado | |
| Músicos | Reseñas | GET/POST musicians/{slug}/reviews/ | solo API (`getMusicianReviews`, `addMusicianReview`, sin uso) | completo (`musician_reviews_tab.dart`, `review_sheet.dart`) | |
| Músicos | Descubrir música (lenguaje natural) | POST music-discovery/recommendations/ | completo `/music-discovery` (`MusicDiscoveryPage.tsx`) | completo (`music_discovery_screen.dart`) | |
| Músicos | Géneros | GET musicians/genres/ | completo (`getMusicGenres`) | completo (`musician_service.dart:103`) | |
| Artistas | Directorio de artistas | GET artists/ | completo `/artists` (`ArtistsPage.tsx`) | no encontrado | |
| Artistas | Perfil público de artista | GET artists/{slug}/; GET artworks/?artist=slug | completo `/artists/:slug` | completo `/artistas/:id` (`artist_public_profile_screen.dart`) | |
| Notificaciones | Bandeja | GET notifications/ | completo `/notifications` (`NotificationsPage.tsx`) | completo `/notifications` (`notifications_screen.dart`) | |
| Notificaciones | Contador sin leer | GET notifications/unread-count/ | completo (campana, `useUnreadNotifications.ts`, polling 60 s, línea 17) | completo (`notifications_provider.dart`, encabezado de inicio) | App: no encontrado polling. |
| Notificaciones | Marcar leída / todas | POST notifications/{id}/read/, POST read-all/ | completo | completo (`notifications_service.dart:41-51`) | |
| Notificaciones | Tiempo real | no hay WS de notificaciones | polling | no encontrado | Solo hay WS para subastas (`BE/config/routing.py:6`). |
| Asistente IA | Chat | POST chat/ | completo, widget flotante en todas las páginas (`WEB/components/ai/chatbot-widget.tsx`) | completo `/chatbot` (`chatbot_screen.dart`) | |
| Panel artista | Inicio del panel | ninguno | completo `/dashboard` (selector por disciplina, `ArtistRoleSelectPage.tsx`) | parcial: perfil propio (`my_profile_screen.dart`) | |
| Panel artista | Mis eventos | GET events/ (ARTISTA ve los propios, `BE/apps/events/views.py:39-42`) | no verificado | no verificado | No hay endpoint dedicado. |
| Panel artista | Mis subastas | GET auctions/?mine=true | no encontrado | completo (pestaña "Mis subastas") | |
| Administración | Dashboard de métricas | GET admin/metrics/ | completo `/admin/dashboard` (`AdminDashboardPage.tsx`) | no encontrado | |
| Administración | Usuarios (listar, filtrar, rol, suspender, borrar, crear) | admin/users/ GET/POST; admin/users/{uuid}/ PATCH/DELETE | completo `/admin/users` (búsqueda en cliente, `AdminUsersPage.tsx:115`) | no encontrado | `getAdminUser` sin uso. |
| Administración | Moderación de obras | GET admin/artworks/pending/; POST admin/artworks/{uuid}/moderate/; DELETE artworks/{id}/delete/ | completo `/admin/artworks` | no encontrado | |
| Administración | Transacciones | GET admin/transactions/ | completo `/admin/transactions` | no encontrado | |
| Administración | Log de notificaciones | GET admin/notifications/log/ | solo API (`getAdminNotificationsLog`, sin uso) | no encontrado | |
| Sistema | Salud | GET /health/ | no | no | |

---

## C. Diferencias funcionales

### Solo en la web
- Directorio de artistas `/artists` (la app no tiene pantalla de directorio, solo perfil).
- Catálogo sin filtros de técnica, precio ni orden (solo búsqueda y categoría).
- Panel de administración completo: `/admin/dashboard`, `/admin/users`, `/admin/artworks`, `/admin/events`, `/admin/auctions`, `/admin/transactions`.
- Verificación de correo (`/verify-email`) y confirmación de restablecimiento de clave (`/reset-password`).
- Edición y borrado de obras musicales (`/dashboard/musician/works/:id/edit` y listado).
- Vista de calendario de eventos sin vista de lista; mapa como enlace externo.
- Pantallas de retorno de pago `/payment/success|pending|declined` (la app usa `/marketplace/payment-result`).
- Chat como widget flotante en todas las páginas (la app lo tiene como pantalla).
- Tema: sigue la preferencia del sistema por defecto (`WEB/store/themeStore.ts:63-69`).

### Solo en la app
- Crear subasta (`/auctions/new`) e historial de subastas ("Mis pujas", "Mis subastas").
- Reseñas de músicos (lista y escritura).
- Filtros avanzados del catálogo (técnica, rango de precio, orden).
- Alternador lista/calendario en eventos y mapa embebido.
- Tab "Inicio" como portada móvil y "Perfil" como pestaña.
- Notificación visible en encabezado con contador.

### En ambas, con distinta ruta o alcance
- Cambio de clave: web POST, app PATCH.
- Estadísticas del artista: web `/dashboard/analytics`, app `/profile/stats`; ambas usan `marketplace/sales`.
- Eliminar cuenta: ambas.
- Mejora de descripción con IA: ambas.

### Backend sin ningún uso en clientes
- POST events/extract-from-flyer/ (lectura de afiche con IA).
- PUT/PATCH/DELETE events/{id}/ (web define la función, pero no hay UI; app no lo tiene).
- POST auctions/{id}/close/ (web define `closeAuction`, sin uso; app no lo tiene).
- GET payments/transactions/ y GET payments/transactions/{id}/receipt/ (web define, sin uso).
- GET admin/notifications/log/ (web define, sin uso).
- GET admin/users/{uuid}/ (web define `getAdminUser`, sin uso).
- POST musicians/works/{id}/view/ (web define `registerWorkView`, sin uso).
- GET/POST musicians/{slug}/reviews/ en web (define `getMusicianReviews` y `addMusicianReview`, sin uso; la app sí los usa).
- GET marketplace/orders/{id}/ en web (sin uso; la app sí).
- POST auth/resend-verification/ en web (sin uso; la app sí).
- GET auctions/{id}/bids/ en web (sin uso; la app sí).
- Roles GESTOR_CULTURAL: permiso en backend para eventos; no hay UI en ningún cliente.
- Utilidades `IsCulturalManager`, `IsArtist`, `IsBuyer` sin uso (`BE/utils/permissions.py`).

---

## D. Inconsistencias de contrato

Cada punto cita archivo y línea. "Impacto" describe lo observable, sin proponer arreglo.

1. **Estado de seguimiento de músico en la web.** `WEB/pages/musicians/MusicianProfilePage.tsx:20` inicia `isFollowing` en `false` y nunca lo lee del servidor. El backend sí manda `is_following` (`BE/apps/musicians/serializers.py:14,18,107`). Impacto: tras recargar, el botón muestra "no sigues" aunque sí siga. Además `:23` solo alterna el estado local sin usar la respuesta `following`.

2. **Tipo de músico en la web incompleto.** `WEB/types/musician.ts:12-40` no declara `is_following`, `average_rating`, `reviews_count` ni `works_count`, que el backend sí envía (`BE/apps/musicians/serializers.py:8-30, 168-200`).

3. **Reseña de músico.** `WEB/types/musician.ts:61-69` declara `updated_at` y no `reviewer_name`. El backend manda `reviewer_name` y no `updated_at` (`BE/apps/musicians/serializers.py:219-233`).

4. **Organizador de evento.** `WEB/api/events.api.ts:17` declara `organizer.id: number`. El backend lo envía como UUID (`BE/apps/events/serializers.py:25`, `UUIDField`).

5. **Latitud y longitud.** `WEB/api/events.api.ts:11-12` las declara `number`. El modelo es `DecimalField` (`BE/apps/events/models.py:23-24`) y DRF lo serializa como texto por defecto. La app lo parsea (`APP/features/events/domain/event_model.dart:106-108`, acepta `latitud` y `latitude`). La web solo lo concatena en una URL (`EventDetailPage.tsx:177`), así que no falla.

6. **`ticket_url` no existe en el backend.** La web lo envía (`WEB/api/events.api.ts:36, 107, 122`). La app no lo envía (búsqueda sin resultados en `APP/`). `BE/apps/events/serializers.py:38-55` no tiene ese campo. Impacto: el valor se descarta en silencio.

7. **Métrica de ingresos.** `WEB/api/admin.api.ts:10` declara `revenue_last_30_days: number`. El backend devuelve texto (`BE/apps/administration/views.py:261`, `str(...)`). La web convierte con `Number()` (`WEB/pages/admin/AdminDashboardPage.tsx:169-170`), así que funciona.

8. **Respuesta de moderación.** `WEB/api/admin.api.ts:92-97` tipa la respuesta como `Artwork`. El backend responde `{"detail": ...}` (`BE/apps/administration/views.py:185`).

9. **Transacción.** `WEB/types/marketplace.ts:53` declara `updated_at`. `BE/apps/payments/serializers.py:13-23` no lo incluye. El tipo no tiene uso (`getTransactions` sin llamadas).

10. **Paginación de artistas en la web.** `WEB/api/artists.api.ts:26-30` devuelve solo el arreglo `results`, sin `count` ni `next`. El backend pagina (`BE/utils/pagination.py`). La app pide `?page_size=100` (`APP/features/profile/data/profile_service.dart:55`).

11. **Favoritos en la app.** El comentario en `APP/features/marketplace/data/marketplace_service.dart:108-109` dice que el backend solo trae `artwork` y `artwork_title`. El serializer ya manda imagen, precio, estado y artista (`BE/apps/marketplace/serializers.py:48-61`). La app vuelve a pedir las obras (`marketplace_service.dart:113-125`).

12. **Teléfono en el registro.** La web tiene el campo (`WEB/components/auth/register-form.tsx:36, 213-214`) pero el payload no lo envía (`:108-115`). El backend lo acepta (`BE/apps/users/serializers.py:23`). En `APP/features/auth/presentation/screens/register_screen.dart` no hay campo de teléfono (búsqueda sin resultados).

13. **Largo y reglas de clave, varias versiones.**
   - Backend: mínimo 8, sin máximo ni reglas de carácter (`BE/apps/users/serializers.py:13, 90, 119`).
   - Web registro: entre 8 y 14 caracteres (`WEB/utils/passwordRules.ts:4-5, 10-13`), con el texto "mayúsculas, minúsculas y caracteres . , &" (`:7`).
   - Web restablecer clave: mínimo 8, sin máximo (`WEB/components/auth/reset-password-form.tsx:17`).
   - App registro: 8 o más con mayúscula y dígito (`APP/features/auth/presentation/screens/register_screen.dart:86`).

14. **Nombre en el registro.** Web: mínimo 1 carácter (`WEB/components/auth/register-form.tsx:31-32`). App: mínimo 3 (`register_screen.dart:70`). Backend: sin mínimo.

15. **Email.** Web usa `z.string().email()` (`register-form.tsx:28`). App usa regex (`register_screen.dart:77`, `login_screen.dart:56`). Pueden diferir en casos límite.

16. **Estados de obra.** Backend: DISPONIBLE, EN_SUBASTA, VENDIDA, INACTIVA (`BE/apps/artworks/models.py:23-26`). Web: mismos valores en mayúsculas (`WEB/types/artwork.ts:2`). App: los normaliza a minúsculas en español `en_subasta`, `vendida`, `inactiva`, `disponible` (`APP/features/artworks/domain/artwork_model.dart:113-133`).

17. **Estados de subasta.** Backend: PENDIENTE, ACTIVA, CERRADA, CANCELADA (`BE/apps/auctions/models.py:10-13`). Web: mayúsculas (`WEB/types/auction.ts:2`, `WEB/pages/auctions/AuctionRoomPage.tsx:63, 93, 109`). App: minúsculas `activa`, `pendiente`, `cerrada`, `cancelada` (`APP/features/auctions/domain/auction_model.dart:125-127`, `auction_history_screen.dart:10-13`). La app marca `cerrada` del lado cliente al recibir `auction_closed` (`auction_detail_screen.dart:153`). La web no tiene pestaña para PENDIENTE (`WEB/pages/auctions/AuctionsPage.tsx:16-18`); la app la muestra como "En revisión".

18. **Estados de pedido.** Backend: PENDIENTE, PAGADO, CANCELADO, REEMBOLSADO (`BE/apps/marketplace/models.py:50-53`). Web: igual (`WEB/types/marketplace.ts:2`). App: PAGADO se muestra como `completado` (`APP/features/marketplace/domain/order_model.dart:35-38`, `marketplace_service.dart:206-208`).

19. **Roles.** Backend: ARTISTA, COMPRADOR, GESTOR_CULTURAL, ADMINISTRADOR. Web: los mapea a `artist`, `buyer`, `cultural_manager`, `admin` (`WEB/types/auth.ts:5-17`); el registro solo ofrece buyer y artist. App: `APP/core/providers/user_role_provider.dart:21-27` normaliza a `artista`, `comprador`, `gestor`, `admin`.

20. **Respuestas paginadas o en arreglo.** El backend mezcla formas:
   - Sin paginar: favoritos, cart, `musicians/genres/`, `admin/users/`, `admin/artworks/pending/`, `admin/transactions/`, `admin/notifications/log/`, followers (`BE/apps/*/views.py`).
   - Paginadas: artworks, artworks/categories (`BE/apps/artworks/views.py:29-33`), auctions, events, musicians, orders, sales, notifications, transactions.
   - La web normaliza con `Array.isArray` (`WEB/api/artworks.api.ts:39-41`, `musicians.api.ts:51-53`) y la app con `r.data is List ? ... : r.data['results']` (`marketplace_service.dart:112-115`). La app de músicos devuelve `count: 0` si no hay paginación (`APP/features/musicians/data/musician_service.dart:27`).

21. **Nombre del identificador de artista.** El backend busca por `slug` (`BE/apps/artists/views.py:16`). La app llama `artistDetail` y `profileById` con `{id}` (`APP/core/constants/api_constants.dart:26-27`), pero el valor es el slug (`APP/features/profile/domain/profile_model.dart:71`). Impacto: funciona, pero el nombre de la constante no coincide con el contenido.

22. **Seguir músico vs artista.** Artistas: `POST artists/{slug}/follow/` devuelve `detail` (`BE/apps/artists/views.py:75-89`). Músicos: devuelve `detail` y `following` (`BE/apps/musicians/views.py:90-97`). La web de músicos no usa `following` (D1).

23. **Mensajes sin tildes visibles.** Textos que el backend envía y el usuario puede ver:
   - "Token invalido o expirado." (`BE/apps/users/views.py:72, 222`)
   - "Sesion cerrada correctamente." (`:182`)
   - "Contrasena actualizada correctamente." (`:228, 251`)
   - "Refresh token invalido." (`:165`)
   - Verificación de correo, página HTML: "Enlace invalido", "Correo verificado" (`:85, 97`).

24. **Eliminar cuenta.** El backend responde 204 con cuerpo (`BE/apps/users/views.py:301-310`). Por el estándar HTTP el cuerpo no llega al cliente. La web muestra su propio mensaje.

25. **Verificación de correo.** El backend acepta GET (HTML) y POST (JSON) (`BE/apps/users/views.py:81-107`). La web usa POST (`WEB/api/auth.api.ts:37`). La app no llama a verify (D de B).

26. **Búsqueda de usuarios admin.** El backend acepta `?search=` (`BE/apps/administration/views.py:38-40`). La web filtra en cliente y no lo envía (`WEB/pages/admin/AdminUsersPage.tsx:115`). No es un error, pero la parte de búsqueda del backend no se usa.

27. **Tipo de respuesta de checkout.** Backend: `order_id`, `total_amount` (`BE/apps/marketplace/views.py:83`). App lo consume como mapa (`marketplace_service.dart:160-162`). Sin diferencia en claves.

28. **Pago Wompi.** Las claves de `payments/initiate/` coinciden con la web (`WEB/api/payments.api.ts:5-12`, `BE/services/payment_service.py:65-72`). Sin diferencia.

---

## E. Comparación visual por código

### Paleta (tokens)
Web modo claro (`WEB/src/index.css:25-42`), modo oscuro (`:52-69`); mapeo a Tailwind (`WEB/tailwind.config.ts:28-70`). App (`APP/core/theme/app_colors.dart:12-74`), acentos en `APP/core/theme/nc_theme.dart:173-206` (oscuro) y `:217-246` (claro).

| Token | Web claro | App claro | Web oscuro | App oscuro |
|---|---|---|---|---|
| Fondo | #F5F5F7 (`index.css:25`) | #F5F5F7 (`app_colors.dart:65`) | #050505 (`:52`) | #050505 (`:54`) |
| Tarjeta | #FFFFFF (`:26`) | #FFFFFF (`:66`) | #121214 (`:53`) | #121214 (`:55`) |
| Subtle | #EBEBF0 (`:27`) | #EBEBED (`:68`) | #1C1C1F (`:54`) | #1C1C1F (`:57`) |
| Texto principal | #1D1D1F (`:29`) | #1D1D1F (`:70`) | #F5F5F7 (`:56`) | #F5F5F7 (`:59`) |
| Texto secundario | #6E6E73 (`:30`) | #626267 (`:73`) | #86868B (`:57`) | #9A9AA0 (`:61`) |
| Texto tenue | #74747A (`:31`) | #6A6A6F (`:74`) | #7C7C82 (`:58`) | #84848A (`:62`) |
| Borde | rgba(0,0,0,.08) (`:32`) | rgba(0,0,0,.06) (`:69`) | rgba(255,255,255,.08) (`:59`) | rgba(255,255,255,.08) (`:58`) |
| Azul (acción) | #0055FF (`:37`) | #0055FF (`azulNeonLight` `:21`) | #00E5FF (`:64`) | #00E5FF (`azulNeon` `:18`) |
| Tomate | fill #FF3300 (`:38`), tinta #C82800 | fill #FF3300 (`:12`), tinta #C82800 (`:41`) | fill #FF3300 (`:65`) | fill #FF3300; texto #FF4D26 (`app_colors.dart:50`) |
| Naranja | fill #FF6600 (`:39`), tinta #B34700 | fill #FF6600 (`:15`), tinta #B34700 (`:42`) | #FF6600 (`:66`) | #FF6600 (`:15`) |
| Oro | fill #D4AF37 (`:40`), tinta #8A6400 | fill #D4AF37 (`:24`), tinta #8A6400 (`:43`); icono #B8860B (`:27`) | #D4AF37 (`:67`) | #D4AF37 (`:24`) |
| Magenta | fill #E50050 (`:41`), tinta #C8004A | fill #E50050 (`:33`), tinta #C8004A (`:44`) | fill #E50050, texto #FF0055 (`:68`) | fill #E50050 (`nc_theme.dart:194`), texto #FF3377 (`app_colors.dart:51`) |
| Verde | fill #00C46A (`:42`), tinta #007A47 | fill #00C46A (`:37`), tinta #007A47 (`:45`) | #00C46A (`:69`) | #00C46A (`:37`) |

Diferencias: subtle, texto secundario, texto tenue y borde difieren en ambos modos. En oscuro la web usa el mismo color de relleno para texto (tomate, magenta); la app tiene tintas separadas (`app_colors.dart:50-51`).

### Sombras y radios
- Web sombra de tarjeta: claro `0 10px 30px rgba(0,0,0,.08)` (`WEB/src/index.css:34`), oscuro `0 18px 40px rgba(0,0,0,.55)` (`:61`).
- App sombra estándar: blur 24, offset (0,4), negro 0.05 claro y 0.6 oscuro (`APP/core/theme/nc_theme.dart:94-101`). Sombras tintadas y de brillo en `:103-119`.
- Web radios: tarjeta 22 px, botón píldora, input 14 px, tag píldora (`WEB/tailwind.config.ts:75-81`).
- App radios: entrada 14 (`APP/core/theme/app_theme.dart:47`), tarjeta 22 (`:179, 249, 290`), botón 16 (`:187, 256`), hoja inferior 22 (`:243`). Botones píldora 99 (`APP/shared/widgets/design/nc_primary_button.dart:47`, `nc_icon_button.dart:63`). Banner y evento 16 (`nc_banner.dart:54`, `nc_event_item.dart:54`).

### Tipografía
- Web: Inter variable autoalojada (`WEB/src/index.css:2`, `WEB/tailwind.config.ts:23-27`). Títulos con letter-spacing -0.02em (`index.css:152-154`). Fallback con métricas de Inter (`index.css:107-114`).
- App: Inter por `google_fonts` (`APP/core/theme/app_typography.dart:2, 15`). Títulos 800 con -0.04em (`:24-26`), 24/800 con -0.03em (`:28-30`), 19/700 con -0.02em (`:32-34`).

### Modo claro y oscuro
- Web: clase `.dark` en `<html>` (`WEB/src/index.css:49`, `WEB/src/store/themeStore.ts:52-55`). Por defecto sigue la preferencia del sistema (`themeStore.ts:63-69`).
- App: `ThemeMode.dark` por defecto (`APP/core/providers/theme_provider.dart:14`), con persistencia.

### Colores por sección
| Sección | Web | App (`APP/core/theme/nc_theme.dart:76-81`) |
|---|---|---|
| Catálogo | magenta (hover del título, `WEB/pages/artworks/ArtworksCatalogPage.tsx:130`) | magenta |
| Tienda / Marketplace | naranja (`WEB/pages/marketplace/MarketplacePage.tsx:62, 66, 70, 81, 99`) | naranja |
| Subastas | oro (`WEB/pages/auctions/AuctionsPage.tsx:50, 95, 111`) | oro (+ tomate para "en vivo") |
| Eventos | tomate (`WEB/components/events/event-calendar.tsx:108`) | tomate |
| Música | azul (`WEB/pages/musicians/MusicDiscoveryPage.tsx:46, 87, 100`) | azul |
| Acción principal | azul | azul ("La acción principal SIEMPRE es azul", `nc_theme.dart:14`) |

### Navegación
- Web (barra superior, `WEB/src/components/layout/navbar.tsx:24-29`): **Artistas, Obras, Músicos, Marketplace, Subastas, Eventos**. Iconos: carrito, notificaciones, tema, botón "Ingresar" (`navbar.tsx:162, 209`).
- App (barra inferior, `APP/core/router/main_shell.dart:23-55`): **Inicio, Catálogo, Tienda, Subastas, Eventos, Perfil**.
- Solo en la web: Artistas, Músicos. Solo en la app: Inicio, Perfil. Catálogo ↔ Obras, Tienda ↔ Marketplace.

### Iconografía
- Web: `lucide-react` (`WEB/package.json:27`) y `react-icons` (`:31`).
- App: Material Icons (`Icons.*`, p. ej. `main_shell.dart:24-54`).

### Logo y nombre del producto
- Web: cuadro con icono Mountain de lucide sobre degradado (`navbar.tsx:77-79`), texto "Nariño Cultura" (`navbar.tsx:83`, oculto con `sr-only` en pantallas angostas). Título de página `WEB/index.html:13`. Pie de página: "Nariño Cultura" y "Ecosistema cultural y artístico del departamento de Nariño, Colombia." (`WEB/src/components/layout/footer.tsx:31, 34`).
- App: letra "N" sobre degradado naranja a magenta (`APP/shared/widgets/design/nc_brand_mark.dart:4, 20-21`), texto "Nariño Cultura" (`nc_brand.dart:16, 28`), nombre de app (`APP/core/constants/app_constants.dart:2`), etiqueta Android (`narino_mobile/android/app/src/main/AndroidManifest.xml:4`), descripción de pubspec "Plataforma digital para el ecosistema artístico de Nariño" (`narino_mobile/pubspec.yaml:1-2`).
- Diferencia: la web usa icono de montaña y la app una "N". Descripciones distintas.

### Textos visibles que cambian entre clientes
| Concepto | Web | App |
|---|---|---|
| Catálogo | "Obras" (nav) | "Catálogo" (tab, `main_shell.dart:29`) |
| Tienda | "Marketplace" (nav, `navbar.tsx:27`) | "Tienda" (tab, `main_shell.dart:35`; `marketplace_screen.dart:71`) |
| Título de catálogo | "Catálogo de Obras" (captura) | "Catálogo de Obras" (`catalog_screen.dart:94`) |
| Eyebrow de catálogo | "ARTES PLÁSTICAS" | "ARTES PLÁSTICAS" (`catalog_screen.dart:90`) |
| Eyebrow de subastas | "SUBASTAS EN VIVO" (captura) | "PUJAS EN TIEMPO REAL" (`auctions_screen.dart:40`) |
| Título de subastas | "Subastas" | "Subastas" (`auctions_screen.dart:46`) |
| Estados de subasta | "En curso", "Finalizadas", "Canceladas" (`AuctionsPage.tsx:16-18`) | "Activas", "En revisión", "Finalizadas", "Cancelada" (`auction_history_screen.dart:10-13`); "En vivo ahora", "Próximamente" (`auctions_screen.dart:115, 127`) |
| Eyebrow de eventos | "EVENTOS" (`event-calendar.tsx:108`) | "AGENDA CULTURAL" (`events_screen.dart:79`) |
| Título de eventos | "Agenda Cultural" (`event-calendar.tsx:109`) | "Eventos" (`events_screen.dart:83`) |
| Eyebrow de músicos | no verificado | "MÚSICA DE NARIÑO" (`musicians_screen.dart:68`) |
| Login: título | "Iniciar sesión" (captura) | "Inicia sesión" (`login_screen.dart:93`) |
| Login: botón | "Ingresar" (`login-form.tsx:116`) | "Iniciar sesión" (`login_screen.dart:143`) |
| Login: etiqueta de correo | "Email" (`login-form.tsx:97`) | "Correo electrónico" (`login_screen.dart:113`) |
| Precio | Intl es-CO (`WEB/src/utils/index.ts:19-27`); captura "$ 410.000" | `formatCOP` "$410.000" (`APP/core/utils/money.dart:2-6`) |
| Hero de inicio | "Arte y tradición desde el corazón de Nariño" (`WEB/pages/home/HomePage.tsx:89`) | "La cultura viva de Nariño en un solo ecosistema" (captura; código no verificado) |
| CTA de inicio | "Ver catálogo", "Ver tienda", "Ver subastas", "Ver eventos" (`HomePage.tsx:32-62`) | "Explorar obras", "Ver la agenda cultural" (`hero_section.dart:32, 74`) |
| "Remates" | no encontrado | no encontrado |

Tildes: el backend envía textos sin tilde (D23) que se muestran en ambos clientes cuando usan `detail`.

---

## F. Capturas (27-nov, pares solicitados)

Lectura visual de las capturas. Es el estado del 27-nov; el código puede haber cambiado.

1. **Inicio (01 web ↔ 55 app), claro.**
   - Web: barra superior blanca translúcida con icono de montaña sobre degradado rojo-naranja y texto "Nariño Cultura". Hero en dos columnas con titular "Arte y tradición desde el corazón de Nariño", botones azul píldora "Iniciar sesión" y "Crear cuenta", y "Explorar obras" en texto. Cuatro tarjetas con eyebrow de color (ARTES PLÁSTICAS magenta, ARTESANOS naranja, EN VIVO oro, AGENDA tomate). Calendario de eventos bajo la sección "Agenda Cultural". Pie con línea de gradiente y redes.
   - App: encabezado con cuadro "N" en degradado, íconos de bolsa, campana con insignia "2" y tema. Hero con kicker "El alma del Carnaval" en oro, titular de tres líneas "La cultura viva de Nariño en un solo ecosistema", botón azul a todo el ancho y botón gris. Tarjeta "Obra destacada" con imagen. Barra inferior con seis pestañas.
   - Coincide: fondo con orbes de color, azul como acción principal, tipografía Inter. Difiere: estructura de navegación, copy del hero, tarjetas de sección solo en web.

2. **Catálogo (04 web ↔ 56 app), claro.**
   - Web: buscador a lo ancho y selector "Todas las categorías". Cuadrícula de cuatro columnas con imagen, título, técnica en gris y precio en naranja. Pastillas "En subasta" y "Vendida" sobre las imágenes.
   - App: buscador en píldora con ícono, fila de chips (Filtros, Todas en magenta, Artesanía, Cerámica), cuadrícula de dos columnas con botón de corazón sobre la imagen, artista en gris y precio en naranja.
   - Difiere: la app muestra artista en vez de técnica y tiene chips de filtro y botón de favorito en la tarjeta.

3. **Detalle de obra (06 web ↔ 57 app), claro.**
   - Web: dos columnas, imagen a la izquierda; a la derecha pastilla verde "Disponible" y "2 vistas", título, técnica, precio en naranja, descripción, botón azul "Agregar al carrito" y enlace "Guardar en favoritos".
   - App: imagen a pantalla completa con íconos superiores (atrás, favorito, compartir), hoja inferior con chips (Pintura, Disponible), precio "COP", tarjeta "Creada por Ana Barniz" con "Ver perfil", sección "Sobre la obra" y barra fija con precio y botón.
   - Difiere: layout y ubicación de acciones; la app muestra el artista en tarjeta.

4. **Subastas (07 web ↔ 59 app), claro.**
   - Web: eyebrow "SUBASTAS EN VIVO" en oro, título "Subastas", pestañas "En curso / Finalizadas / Canceladas" con subrayado oro. Tarjeta con pastilla "En curso", "Precio base", "Puja actual" en oro y "Cierra en 2 días".
   - App: eyebrow "PUJAS EN TIEMPO REAL" con punto rojo, título "Subastas", ícono de historial, sección "En vivo ahora", tarjeta grande con pastilla roja "EN VIVO" y contador "Cierra en 1d 23h", "Puja actual" en oro.
   - Difiere: textos de eyebrow y estados, y formato de tarjeta (la app es más grande y con imagen).

5. **Eventos (09 web ↔ 61 app), claro.**
   - Web: eyebrow "EVENTOS" en tomate, "Agenda Cultural", calendario de cuadros con navegación, día seleccionado con contorno azul, pastilla "Concier..." en tomate, panel lateral "No hay eventos para este día".
   - App: eyebrow "AGENDA CULTURAL", título "Eventos", ícono de alternar vista, buscador, chips por tipo (Todos en tomate, Concierto con ícono de nota, Exposición con paleta), calendario con días circulares (el 29 en azul), tarjeta "Eventos del 29 de noviembre" con bloque de fecha, tipo "CONCIERTO" en azul, hora y lugar, y miniatura.
   - Difiere: la app muestra lista debajo del calendario; la web muestra panel lateral.

6. **Catálogo oscuro (40 web ↔ 53 app).**
   - Web: fondo casi negro con orbes rojo, cian y naranja. Navbar con "Obras" en cian (azul oscuro). Botón "Ingresar" en cian. Las tarjetas están en estado de carga (esqueletos grises), así que no se ven imágenes.
   - App: fondo negro con orbes, tarjetas con borde sutil y placeholder con ícono de paleta sobre degradado rojo oscuro (no hay imágenes). Precio naranja, chip "Todas" en rojo (magenta), pestaña activa "Catálogo" en cian.
   - Difiere: la web capturó el estado de carga y la app el estado sin imagen; no son comparables como imagen final.

7. **Login (02 web ↔ 54 app), claro.**
   - Web: dos columnas, a la izquierda "Te damos la bienvenida" con barra de gradiente y botón "Explorar obras"; a la derecha tarjeta "Iniciar sesión" con campos "Email" y "Contraseña", botón azul "Ingresar", enlaces "¿No tienes cuenta? Crear una aquí" y "¿Olvidaste tu contraseña?".
   - App: centrado, cuadro "N" con barra de gradiente, eyebrow "EL ALMA DEL CARNAVAL" en oro, título "Hola de nuevo", tarjeta "Inicia sesión" con campos de contorno e íconos (sobre, candado, ojo), enlace "¿Olvidaste tu contraseña?", botón azul "Iniciar sesión" y "¿Aún no tienes cuenta? Regístrate".
   - Difiere: textos (Email / Correo electrónico; Ingresar / Iniciar sesión; Te damos la bienvenida / Hola de nuevo), layout y estilo de campos.

---

## Notas y "no encontrado"

- No se encontró pantalla de directorio de artistas en la app.
- No se encontró pantalla de admin en la app (el rol `ADMINISTRADOR` solo se normaliza en `APP/core/providers/user_role_provider.dart:25`).
- No se encontró cambio de correo, gestión de sesiones ni preferencias de avisos en ningún cliente ni en el backend.
- No se encontró "Remates" en ningún texto.
- No se encontró polling de notificaciones en la app.
- No se encontró llamada a `password-reset/confirm` ni a `verify-email` en la app.
- No se encontró mapa interactivo en la web (solo enlace a Google Maps).
