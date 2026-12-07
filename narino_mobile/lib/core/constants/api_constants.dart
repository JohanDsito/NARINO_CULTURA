import 'env_constants.dart';

abstract final class ApiConstants {
  static String get baseUrl => EnvConstants.apiBaseUrl;

  // Auth
  static const String login = '/api/v1/auth/login/';
  static const String register = '/api/v1/auth/register/';
  static const String refreshToken = '/api/v1/auth/token/refresh/';
  static const String logout = '/api/v1/auth/logout/';
  static const String resendVerification = '/api/v1/auth/resend-verification/';
  static const String verifyEmail = '/api/v1/auth/verify-email/';
  static const String forgotPassword = '/api/v1/auth/password-reset/';
  static const String passwordResetConfirm =
      '/api/v1/auth/password-reset/confirm/';
  static const String deleteAccount = '/api/v1/auth/delete-account/';
  static const String mePassword = '/api/v1/users/me/password/';

  // Perfil de usuario
  static const String profile = '/api/v1/users/me/';
  static const String myProfile = '/api/v1/users/me/';
  /// V-0037 (G): aceptar los Términos y la privacidad vigentes, y sus versiones con la comisión de hoy (pública).
  static const String meLegal = '/api/v1/users/me/legal/';
  static const String legal = '/api/v1/legal/';
  /// Artistas y músicos que sigue el usuario (no existe `users/me/following/`).
  static const String artistsFollowing = '/api/v1/artists/following/';
  static const String musiciansFollowing = '/api/v1/musicians/following/';

  // Artistas
  static const String artists = '/api/v1/artists/';
  static const String artistFilterOptions = '/api/v1/artists/filter-options/';
  static const String artistMe = '/api/v1/artists/me/';
  static const String artistDetail = '/api/v1/artists/{slug}/';
  static const String profileById = '/api/v1/artists/{slug}/';
  static const String artistFollow = '/api/v1/artists/{slug}/follow/';

  /// Página pública para compartir una obra (la sirve el backend, con vista previa para redes).
  static String compartirObra(String id) =>
      '${EnvConstants.backendOrigin}/compartir/obras/$id/';

  // Obras
  static const String artworks = '/api/v1/artworks/';
  static const String artworkDetail = '/api/v1/artworks/{id}/';
  static const String artworkAiEnhance = '/api/v1/artworks/{id}/ai-enhance/';
  static const String artworkAiSuggestion =
      '/api/v1/artworks/{id}/ai-suggestion/';
  static const String artworkCategories = '/api/v1/artworks/categories/';
  static const String recommendations = '/api/v1/artworks/recommendations/';

  // Marketplace
  static const String marketplace = '/api/v1/marketplace/';
  static const String cart = '/api/v1/marketplace/cart/';
  static const String cartItems = '/api/v1/marketplace/cart/items/';
  static const String orders = '/api/v1/marketplace/orders/';
  static const String orderDetail = '/api/v1/marketplace/orders/{id}/';
  /// «No me interesa»: el segundo postor rechaza la obra que se le ofreció (#508).
  static const String orderDeclineOffer = '/api/v1/marketplace/orders/{id}/decline-offer/';
  static const String favorites = '/api/v1/marketplace/favorites/';
  static const String checkout = '/api/v1/marketplace/checkout/';
  static const String salesHistory = '/api/v1/marketplace/sales/';

  // La entrega de las compras (V-0037)
  static const String divipola = '/api/v1/shipping/divipola/';
  static const String myShipping = '/api/v1/artists/me/shipping/';
  static const String addresses = '/api/v1/shipping/addresses/';
  static const String address = '/api/v1/shipping/addresses/{id}/';
  static const String cartQuote = '/api/v1/marketplace/quote/';
  static const String orderQuote = '/api/v1/marketplace/orders/{id}/quote/';
  static const String orderDelivery = '/api/v1/marketplace/orders/{id}/delivery/';
  static const String shipmentReceived = '/api/v1/shipping/shipments/{id}/received/';
  static const String shipmentShip = '/api/v1/shipping/shipments/{id}/ship/';
  static const String shipmentReady = '/api/v1/shipping/shipments/{id}/ready/';
  static const String shipmentDeliver = '/api/v1/shipping/shipments/{id}/deliver/';
  // «Tengo un problema» (V-0037, F, RF46)
  static const String shipmentClaim = '/api/v1/shipping/shipments/{id}/claim/';
  static const String claimAcceptCancel = '/api/v1/shipping/claims/{id}/accept-cancel/';
  static const String claimArtistResponse = '/api/v1/shipping/claims/{id}/artist-response/';
  static const String claimReturnAddress = '/api/v1/shipping/claims/{id}/return-address/';
  static const String claimReturnReceived = '/api/v1/shipping/claims/{id}/return-received/';
  static const String claimRefundAccount = '/api/v1/shipping/claims/{id}/refund-account/';

  // Pagos
  static const String initiatePayment = '/api/v1/payments/initiate/';

  // Subastas
  static const String auctions = '/api/v1/auctions/';
  static const String auctionBid = '/api/v1/auctions/{id}/bid/';
  static const String auctionDetail = '/api/v1/auctions/{id}/';

  // Eventos
  static const String events = '/api/v1/events/';
  static const String eventDetail = '/api/v1/events/{id}/';
  /// Lee un afiche con IA (multipart, campo `flyer`) y devuelve una sugerencia.
  static const String eventExtractFromFlyer =
      '/api/v1/events/extract-from-flyer/';
  static const String eventRegister = '/api/v1/events/{id}/register/';

  // Músicos
  static const String musicians = '/api/v1/musicians/';
  static const String musicianMe = '/api/v1/musicians/me/';
  static const String musicianGenres = '/api/v1/musicians/genres/';
  static const String musicianFilterOptions = '/api/v1/musicians/filter-options/';
  static const String musicianDetail = '/api/v1/musicians/{slug}/';
  static const String musicianFollow = '/api/v1/musicians/{slug}/follow/';
  static const String musicianWorks = '/api/v1/musicians/{slug}/works/';
  static const String musicianAddWork = '/api/v1/musicians/{slug}/works/add/';
  /// Obra musical propia: `PATCH` para editarla y `DELETE` para borrarla.
  static const String musicianWorkDetail = '/api/v1/musicians/works/{id}/';

  /// Catálogo público de obras musicales, la más reciente primero.
  static const String musicalWorksCatalog =
      '/api/v1/musicians/works/catalog/';
  static const String musicianWorkView = '/api/v1/musicians/works/{id}/view/';

  // «Fotos y videos», el portafolio multimedia del artista (#70)
  static const String artistPortfolio = '/api/v1/artists/{slug}/portfolio/';
  static const String myPortfolio = '/api/v1/artists/me/portfolio/';
  // Pagos a los artistas (#480)
  static const String myPayouts = '/api/v1/payouts/me/';
  static const String myPayoutAccount = '/api/v1/artists/me/payout-account/';
  static const String myPortfolioItem = '/api/v1/artists/me/portfolio/{id}/';
  static const String myPortfolioReorder = '/api/v1/artists/me/portfolio/reorder/';
  static const String musicianReviews = '/api/v1/musicians/{slug}/reviews/';

  // Descubrimiento musical
  static const String musicDiscoveryRecommendations =
      '/api/v1/music-discovery/recommendations/';

  // Inteligencia Artificial
  static const String aiChat = '/api/v1/chat/';

  // Notificaciones
  static const String notifications = '/api/v1/notifications/';
  static const String notificationRead = '/api/v1/notifications/{id}/read/';
  static const String notificationsReadAll =
      '/api/v1/notifications/read-all/';
  static const String notificationsUnreadCount =
      '/api/v1/notifications/unread-count/';
  /// El celular que recibe los avisos como push (POST al entrar, DELETE al salir).
  static const String notificationsDevices = '/api/v1/notifications/devices/';

  /// Prueba piloto guiada: `pilot/<código de ingreso>/` y sus acciones.
  static const String pilot = '/api/v1/pilot/';

  // WebSocket
  static String get auctionWsBase => EnvConstants.auctionWsBaseUrl;

  // Timeouts
  static const int connectTimeout = 15000;
  static const int receiveTimeout = 15000;
  // Subir una foto de obra por una red lenta puede tardar; sin límite, la
  // petición podía quedarse colgada para siempre (MO-DISP-03).
  static const int sendTimeout = 60000;
}
