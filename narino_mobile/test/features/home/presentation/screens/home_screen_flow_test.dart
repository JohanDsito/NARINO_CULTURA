import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_state.dart';
import 'package:narino_cultura/features/artworks/presentation/providers/artwork_provider.dart';
import 'package:narino_cultura/features/events/domain/event_model.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen/featured_strip.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/cart_provider.dart';
import 'package:narino_cultura/features/notifications/presentation/providers/notifications_provider.dart';

import '../../../../support/covb_app.dart';
import '../../../../support/covb_artwork_notifier.dart';
import '../../../../support/covb_cart_notifier.dart';
import '../../../../support/test_helpers.dart';

void main() {
  var pedidasObras = 0;
  var pedidosEventos = 0;

  Future<void> abrir(
    WidgetTester tester, {
    bool errores = false,
    bool sinAnimaciones = false,
    double alto = 1500,
  }) async {
    pedidasObras = 0;
    pedidosEventos = 0;
    tester.view.physicalSize = Size(360, alto);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Widget app = covbApp(
      HomeScreen(key: UniqueKey()),
      overrides: [
        artworkProvider
            .overrideWith((_) => CovbArtworkNotifier(const ArtworkState())),
        categoriesProvider.overrideWith((ref) async => const []),
        currentUserRoleProvider.overrideWith((ref) async => null),
        cartProvider.overrideWith((_) => CovbCartNotifier()),
        unreadNotificationsCountProvider.overrideWith((ref) async => 0),
        homeFeaturedArtworksProvider.overrideWith((ref, limit) async {
          pedidasObras++;
          if (errores) throw 'falló';
          return [testArtwork(id: '1', titulo: 'Destacada')];
        }),
        homeUpcomingEventsProvider.overrideWith((ref, limit) async {
          pedidosEventos++;
          if (errores) throw 'falló';
          return const <EventModel>[];
        }),
      ],
    );
    if (sinAnimaciones) {
      app = MediaQuery(
          data: const MediaQueryData(disableAnimations: true), child: app);
    }
    await tester.pumpWidget(app);
    await tester.pump(const Duration(milliseconds: 200));
  }

  testWidgets('el botón del asistente abre el chat', (tester) async {
    await abrir(tester);
    await tester.tap(find.byTooltip('Asistente IA'));
    await tester.pumpAndSettle();
    expect(find.text('ruta: /chatbot'), findsOneWidget);
  });

  testWidgets('arrastrar hacia abajo vuelve a pedir obras y eventos',
      (tester) async {
    await abrir(tester, alto: 1500);
    expect((pedidasObras, pedidosEventos), (1, 1));
    await tester.fling(find.byType(ListView).first, const Offset(0, 500), 1000);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(pedidasObras, 2);
    expect(pedidosEventos, 2);
  });

  testWidgets('si la recarga falla no revienta y deja el aviso',
      (tester) async {
    await abrir(tester, errores: true);
    expect(find.text('Reintentar'), findsOneWidget);
    await tester.tap(find.text('Reintentar'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(pedidasObras, greaterThan(1));
    expect(find.text('Reintentar'), findsOneWidget);
  });

  testWidgets('al volver a la pestaña se ve lo guardado y se actualiza en segundo plano', (tester) async {
    await abrir(tester);
    expect(pedidasObras, 1);
    final pantalla = tester.element(find.byType(HomeScreen));
    // Lo guardado sigue vivo al salir (en la app lo guarda `guardarPor`)
    ProviderScope.containerOf(pantalla)
        .listen(homeFeaturedArtworksProvider(kHomeFeaturedLimit), (_, __) {});
    final router = GoRouter.of(pantalla);

    router.go('/otra');
    await tester.pump(const Duration(milliseconds: 200));
    router.go('/');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(pedidasObras, 2);
    expect(find.text('Destacada'), findsWidgets);
  });
}
