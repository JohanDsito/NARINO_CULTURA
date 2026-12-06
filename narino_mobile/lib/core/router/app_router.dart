import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../core/network/session_expiry.dart';
import '../../core/providers/user_role_provider.dart';
import 'permisos_de_ruta.dart';
import '../../core/utils/storage_utils.dart';
import '../../features/auctions/presentation/screens/auctions_screen.dart';
import '../../features/auctions/presentation/screens/auction_detail_screen.dart';
import '../../features/auctions/domain/auction_model.dart';
import '../../features/auctions/presentation/screens/auction_history_screen.dart';
import '../../features/auctions/presentation/screens/create_auction_screen.dart';
import '../../features/auth/presentation/providers/auth_guard_provider.dart';
import '../../features/auth/presentation/screens/artistic_profile_screen.dart';
import '../../features/auth/presentation/screens/login_screen.dart';
import '../../features/auth/presentation/screens/register_screen.dart';
import '../../features/artists/presentation/screens/artists_screen.dart';
import '../../features/auth/presentation/screens/forgot_password_screen.dart';
import '../../features/auth/presentation/screens/reset_password_screen.dart';
import '../../features/auth/presentation/screens/verify_email_pending_screen.dart';
import '../../features/auth/presentation/screens/verify_email_screen.dart';
import '../../features/events/presentation/screens/events_screen.dart';
import '../../features/events/presentation/screens/event_detail_screen.dart';
import '../../features/events/presentation/screens/publish_event_screen.dart';
import '../../features/events/domain/event_model.dart';
import '../../features/portfolio/presentation/screens/my_portfolio_screen.dart';
import '../../features/home/presentation/screens/home_screen.dart';
import '../../features/marketplace/presentation/screens/marketplace_screen.dart';
import '../../features/marketplace/presentation/screens/cart_screen.dart';
import '../../features/marketplace/presentation/screens/checkout_screen.dart';
import '../../features/marketplace/presentation/screens/favorites_screen.dart';
import '../../features/marketplace/presentation/screens/order_detail_screen.dart';
import '../../features/marketplace/presentation/screens/payment_result_screen.dart';
import '../../features/payouts/presentation/screens/my_payouts_screen.dart';
import '../../features/payouts/presentation/screens/payout_account_screen.dart';
import '../../features/shipping/domain/direccion_model.dart';
import '../../features/shipping/presentation/screens/direccion_form_screen.dart';
import '../../features/shipping/presentation/screens/entrega_screen.dart';
import '../../features/shipping/presentation/screens/envios_screen.dart';
import '../../features/shipping/presentation/screens/mis_direcciones_screen.dart';
import '../../features/marketplace/presentation/screens/purchase_history_screen.dart';
import '../../features/marketplace/presentation/screens/sales_history_screen.dart';
import '../../features/profile/presentation/screens/my_profile_screen.dart';
import '../../features/profile/presentation/screens/edit_profile_screen.dart';
import '../../features/profile/presentation/screens/artist_public_profile_screen.dart';
import '../../features/profile/presentation/screens/following_screen.dart';
import '../../features/profile/presentation/screens/change_password_screen.dart';
import '../../features/profile/presentation/screens/delete_account_screen.dart';
import '../../features/profile/presentation/screens/artist_stats_screen.dart';
import '../../features/profile/presentation/screens/privacy_policy_screen.dart';
import '../../features/legal/presentation/screens/aceptacion_legal_screen.dart';
import '../../features/legal/presentation/screens/terminos_screen.dart';
import '../../features/artworks/presentation/screens/catalog_screen.dart';
import '../../features/artworks/domain/artwork_model.dart';
import '../../features/artworks/presentation/screens/artwork_detail_screen.dart';
import '../../features/artworks/presentation/screens/my_artworks_screen.dart';
import '../../features/artworks/presentation/screens/publish_artwork_screen.dart';
import '../../features/ai/presentation/screens/chatbot_screen.dart';
import '../../features/musicians/domain/musical_work_model.dart';
import '../../features/musicians/presentation/screens/musicians_screen.dart';
import '../../features/musicians/presentation/screens/musician_detail_screen.dart';
import '../../features/musicians/presentation/screens/publish_musical_work_screen.dart';
import '../../features/music_discovery/presentation/screens/music_discovery_screen.dart';
import '../../features/notifications/presentation/screens/notifications_screen.dart';
import '../../features/pilot/presentation/screens/pilot_consent_screen.dart';
import '../../features/pilot/presentation/screens/pilot_link_screen.dart';
import '../../features/pilot/presentation/screens/pilot_questionnaire_screen.dart';
import 'main_shell.dart';
import 'pagina_de_pestana.dart';
import 'rutas_abiertas.dart';

/// Rutas que no exigen sesión.

const kPublicRoutes = [
  '/login',
  '/register',
  '/forgot-password',
  '/reset-password',
  '/verify-email-pending'
];

/// Adónde volver al iniciar sesión: la ruta que se abrió sin sesión (p. ej. el App Link del retorno de un pago).
/// Solo rutas de la app: ni direcciones externas, ni otra ruta pública (sería un bucle), ni `/home` (es el destino de
/// siempre). Cualquier otra cosa da `null`.
String? destinoTrasLogin(String? desde) {
  if (desde == null || !desde.startsWith('/') || desde.startsWith('//')) return null;
  // Con «/» al comienzo y sin «//» no falla: lo que no es válido en una ruta se escapa
  final ruta = Uri.parse(desde).path;
  if (ruta == '/home' || kPublicRoutes.contains(ruta)) return null;
  return desde;
}

final appRouterProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/login',
    // Al expirar la sesión, el redirect manda al login sin esperar a que la
    // persona navegue (MO-SEG-04).
    refreshListenable: SessionExpiry.notifier,
    redirect: (context, state) async {
      try {
        if (esRutaAbierta(state.matchedLocation)) return null;
        final isAuth = await StorageUtils.hasToken();
        final isPublic = kPublicRoutes.contains(state.matchedLocation);

        if (!isAuth && !isPublic) {
          // El login vuelve aquí al entrar: antes el App Link sin sesión acababa en el inicio
          final destino = destinoTrasLogin(state.uri.toString());
          return destino == null ? '/login' : Uri(path: '/login', queryParameters: {'desde': destino}).toString();
        }
        if (isAuth && isPublic) return destinoTrasLogin(state.uri.queryParameters['desde']) ?? '/home';
        if (isAuth && !isPublic) {
          final isVerified = await ref.read(isEmailVerifiedProvider.future);
          if (!isVerified) {
            final loc = state.matchedLocation;
            final allowedPrefixes = <String>[
              '/home',
              '/catalog',
              '/marketplace',
              '/events',
              '/auctions',
              '/artworks/',
              '/artistas/',
              '/artists',
              '/musicians',
              '/music-discovery',
              '/artistic-profile',
              '/payment/pending/',
            ];

            final isAllowed = allowedPrefixes.any((p) {
              if (loc == p) return true;
              return loc.startsWith(p);
            });

            if (!isAllowed) return '/catalog';
          }
          // V-0035: cada ruta saca a quien no tiene el rol (llegó por un enlace o un aviso), y se le dice por qué
          if (!rutaPermitida(state.matchedLocation, await ref.read(currentUserRoleProvider.future))) {
            avisoSinPermiso.value++;
            return '/home';
          }
        }
        return null;
      } catch (_) {
        return '/login';
      }
    },
    routes: [
      GoRoute(
        path: '/login',
        builder: (_, state) => LoginScreen(destino: destinoTrasLogin(state.uri.queryParameters['desde'])),
      ),
      GoRoute(path: '/register', builder: (_, __) => const RegisterScreen()),
      GoRoute(
        path: '/forgot-password',
        builder: (_, __) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/reset-password',
        builder: (_, __) => const ResetPasswordScreen(),
      ),
      GoRoute(
        path: '/artistic-profile',
        builder: (_, __) => const ArtisticProfileScreen(),
      ),
      GoRoute(
        path: kRutaPoliticaPrivacidad,
        builder: (_, __) => const PrivacyPolicyScreen(),
      ),
      // V-0037 (G): los Términos se leen con o sin sesión; aceptarlos, solo con sesión
      GoRoute(path: kRutaTerminos, builder: (_, __) => const TerminosScreen()),
      GoRoute(path: kRutaAceptacionLegal, builder: (_, __) => const AceptacionLegalScreen()),
      // Retorno del pago desde Wompi (App Link a la web): la app espera la confirmación de esa orden y, al llegar,
      // muestra el resultado
      GoRoute(
        path: '/payment/pending/:orderId',
        redirect: (_, state) =>
            '/marketplace/checkout?orderId=${state.pathParameters['orderId']}&esperando=1',
      ),
      // La prueba piloto (#515): el consentimiento, el cuestionario y el enlace del QR del observador (App Link a la web)
      GoRoute(path: '/piloto/consentimiento', builder: (_, __) => const PilotConsentScreen()),
      GoRoute(path: '/piloto/cuestionario', builder: (_, __) => const PilotQuestionnaireScreen()),
      GoRoute(
        path: '/piloto/:token',
        builder: (_, state) => PilotLinkScreen(token: state.pathParameters['token']!),
      ),
      GoRoute(
        path: kRutaVerificarCorreo,
        builder: (_, state) =>
            VerifyEmailScreen(token: state.uri.queryParameters['token'] ?? ''),
      ),
      GoRoute(
        path: '/verify-email-pending',
        builder: (_, state) {
          final email = state.extra as String? ?? '';
          return VerifyEmailPendingScreen(email: email);
        },
      ),
      ShellRoute(
        builder: (context, state, child) =>
            MainShell(location: state.uri.path, child: child),
        routes: [
          GoRoute(path: '/home', pageBuilder: (_, s) => paginaDePestana(s, const HomeScreen())),
          GoRoute(path: '/catalog', pageBuilder: (_, s) => paginaDePestana(s, const CatalogScreen())),
          GoRoute(
            path: '/artworks/publish',
            builder: (_, __) => const PublishArtworkScreen(),
          ),
          GoRoute(
            path: '/profile/my-artworks',
            builder: (_, __) => const MyArtworksScreen(),
          ),
          GoRoute(
            path: '/artworks/:id',
            builder: (_, state) {
              final id = state.pathParameters['id']!;
              final artwork = state.extra is ArtworkModel
                  ? state.extra as ArtworkModel
                  : null;
              return ArtworkDetailScreen(
                artworkId: id,
                initialArtwork: artwork,
              );
            },
          ),
          GoRoute(
            path: '/artworks/:id/edit',
            builder: (_, state) {
              final id = state.pathParameters['id']!;
              return PublishArtworkScreen(artworkIdToEdit: id);
            },
          ),
          GoRoute(
            path: '/marketplace',
            pageBuilder: (_, s) => paginaDePestana(s, const MarketplaceScreen()),
          ),
          GoRoute(
            path: '/marketplace/cart',
            builder: (_, __) => const CartScreen(),
          ),
          GoRoute(
            path: '/marketplace/entrega',
            builder: (_, __) => const EntregaScreen(),
          ),
          GoRoute(
            path: '/marketplace/checkout',
            builder: (_, state) {
              final orderId = state.uri.queryParameters['orderId']!;
              return CheckoutScreen(
                orderId: orderId,
                esperandoPago: state.uri.queryParameters['esperando'] == '1',
              );
            },
          ),
          GoRoute(
            path: '/marketplace/payment-result',
            builder: (_, state) {
              final orderId = state.uri.queryParameters['orderId']!;
              final success = state.uri.queryParameters['success'] == 'true';
              // Subasta (#511): con el plazo, un rechazo lleva a reintentar con la orden nueva
              final antes = DateTime.tryParse(state.uri.queryParameters['antes'] ?? '');
              return PaymentResultScreen(orderId: orderId, success: success, pagarAntesDe: antes);
            },
          ),
          GoRoute(
            path: '/marketplace/purchases',
            builder: (_, __) => const PurchaseHistoryScreen(),
          ),
          GoRoute(
            path: '/marketplace/sales',
            builder: (_, __) => const SalesHistoryScreen(),
          ),
          GoRoute(
            path: '/marketplace/favorites',
            builder: (_, __) => const FavoritesScreen(),
          ),
          GoRoute(
            path: '/marketplace/order/:id',
            builder: (_, state) {
              final id = state.pathParameters['id']!;
              return OrderDetailScreen(orderId: id);
            },
          ),
          GoRoute(
              path: '/auctions', pageBuilder: (_, s) => paginaDePestana(s, const AuctionsScreen())),
          GoRoute(
            path: '/auctions/new',
            builder: (_, __) => const CreateAuctionScreen(),
          ),
          GoRoute(
            path: '/auctions/history',
            builder: (_, __) => const AuctionHistoryScreen(),
          ),
          GoRoute(
            path: '/auctions/:id/edit',
            // La subasta llega por `extra`; sin ella (enlace directo) no hay qué editar.
            redirect: (_, state) =>
                state.extra is AuctionModel ? null : '/auctions',
            builder: (_, state) =>
                CreateAuctionScreen(subasta: state.extra as AuctionModel),
          ),
          GoRoute(
            path: '/auctions/:id',
            builder: (_, state) {
              final id = state.pathParameters['id']!;
              return AuctionDetailScreen(auctionId: id);
            },
          ),
          GoRoute(path: '/events', pageBuilder: (_, s) => paginaDePestana(s, const EventsScreen())),
          GoRoute(
            path: '/events/new',
            builder: (_, __) => const PublishEventScreen(),
          ),
          GoRoute(
            path: '/events/:id/edit',
            // El evento llega por `extra`; sin él (enlace directo) no hay qué editar.
            redirect: (_, state) =>
                state.extra is EventModel ? null : '/events',
            builder: (_, state) =>
                PublishEventScreen(evento: state.extra as EventModel),
          ),
          GoRoute(
            path: '/events/:id',
            builder: (context, state) => EventDetailScreen(
              eventId: state.pathParameters['id']!,
            ),
          ),
          GoRoute(path: '/artists', pageBuilder: (_, s) => paginaDePestana(s, const ArtistsScreen())),
          GoRoute(path: '/chatbot', builder: (_, __) => const ChatbotScreen()),
          GoRoute(
            path: '/musicians',
            pageBuilder: (_, s) => paginaDePestana(s, const MusiciansScreen()),
          ),
          GoRoute(
            path: '/musicians/works/publish',
            builder: (_, __) => const PublishMusicalWorkScreen(),
          ),
          GoRoute(
            path: '/musicians/works/:id/edit',
            // La obra llega por `extra`; sin ella (enlace directo) no hay qué editar.
            redirect: (_, state) =>
                state.extra is MusicalWorkModel ? null : '/musicians',
            builder: (_, state) =>
                PublishMusicalWorkScreen(obra: state.extra as MusicalWorkModel),
          ),
          GoRoute(
            path: '/musicians/:slug',
            builder: (_, state) => MusicianDetailScreen(
              slug: state.pathParameters['slug']!,
            ),
          ),
          GoRoute(
            path: '/music-discovery',
            builder: (_, __) => const MusicDiscoveryScreen(),
          ),
          GoRoute(
            path: '/notifications',
            builder: (_, __) => const NotificationsScreen(),
          ),
          GoRoute(
              path: '/profile', pageBuilder: (_, s) => paginaDePestana(s, const MyProfileScreen())),
          GoRoute(
            path: '/profile/edit',
            builder: (_, __) => const EditProfileScreen(),
          ),
          GoRoute(
            path: '/profile/following',
            builder: (_, __) => const FollowingScreen(),
          ),
          GoRoute(
            path: '/profile/password',
            builder: (_, __) => const ChangePasswordScreen(),
          ),
          GoRoute(
            path: '/profile/delete-account',
            builder: (_, __) => const DeleteAccountScreen(),
          ),
          GoRoute(
            path: '/profile/portfolio',
            builder: (_, __) => const MyPortfolioScreen(),
          ),
          GoRoute(
            path: '/profile/payouts',
            builder: (_, __) => const MyPayoutsScreen(),
          ),
          GoRoute(
            path: '/profile/payout-account',
            builder: (_, __) => const PayoutAccountScreen(),
          ),
          GoRoute(
            path: '/profile/shipping',
            builder: (_, __) => const EnviosScreen(),
          ),
          GoRoute(
            path: '/profile/addresses',
            builder: (_, __) => const MisDireccionesScreen(),
          ),
          GoRoute(
            path: '/profile/addresses/form',
            builder: (_, state) => DireccionFormScreen(direccion: state.extra as DireccionModel?),
          ),
          GoRoute(
            path: '/profile/stats',
            builder: (_, __) => const ArtistStatsScreen(),
          ),
          GoRoute(
            path: '/profile/privacy',
            builder: (_, __) => const PrivacyPolicyScreen(),
          ),
          GoRoute(
            path: '/artistas/:id',
            builder: (context, state) => ArtistPublicProfileScreen(
              artistId: state.pathParameters['id']!,
            ),
          ),
        ],
      ),
    ],
  );
});
