import 'package:flutter/material.dart';
import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_model.dart';
import 'package:narino_cultura/features/artworks/presentation/providers/artwork_provider.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/artwork_detail_body.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/error_view.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/loading_view.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/cart_provider.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/favorites_provider.dart';
import 'package:narino_cultura/features/profile/presentation/providers/profile_provider.dart';

import '../../../../support/covb_app.dart';
import '../../../../support/covb_cart_notifier.dart';
import '../../../../support/covb_favorites_notifier.dart';
import '../../../../support/covb_profile_notifier.dart';
import '../../../../support/test_helpers.dart';
import '../../../../support/pautas_accesibilidad.dart';

void main() {
  setUpAll(ensureApiClientInitialized);

  List<Override> base() => [
        favoritesProvider.overrideWith((_) => CovbFavoritesNotifier()),
        profileProvider.overrideWith((_) => CovbProfileNotifier()),
        cartProvider.overrideWith((_) => CovbCartNotifier()),
        currentUserRoleProvider.overrideWith((ref) async => null),
      ];

  testWidgets('con la obra ya en mano la muestra sin pedirla', (tester) async {
    await tester.pumpWidget(covbApp(
      ArtworkDetailScreen(
        artworkId: '9',
        initialArtwork: testArtwork(id: '9', titulo: 'Ya cargada'),
      ),
      overrides: [
        ...base(),
        artworkDetailProvider
            .overrideWith((ref, id) => throw StateError('no debía pedirse')),
      ],
    ));
    await tester.pumpAndSettle();
    expect(find.byType(ArtworkDetailBody), findsOneWidget);
    expect(find.text('Ya cargada'), findsOneWidget);
  });

  testWidgets('mientras llega muestra el indicador y luego el detalle',
      (tester) async {
    final espera = Completer<ArtworkModel>();
    await tester.pumpWidget(covbApp(
      const ArtworkDetailScreen(artworkId: '9'),
      overrides: [
        ...base(),
        artworkDetailProvider.overrideWith((ref, id) => espera.future),
      ],
    ));
    await tester.pump();
    expect(find.byType(LoadingView), findsOneWidget);

    espera.complete(testArtwork(id: '9', titulo: 'Llegó'));
    await tester.pumpAndSettle();
    expect(find.byType(LoadingView), findsNothing);
    expect(find.text('Llegó'), findsOneWidget);
  });

  testWidgets('si falla muestra la pantalla de error con el motivo',
      (tester) async {
    await tester.pumpWidget(covbApp(
      const ArtworkDetailScreen(artworkId: '9'),
      overrides: [
        ...base(),
        artworkDetailProvider
            .overrideWith((ref, id) => Future.error('Obra no encontrada.')),
      ],
    ));
    await tester.pumpAndSettle();
    expect(find.byType(ErrorView), findsOneWidget);
    expect(find.text('Obra no encontrada.'), findsOneWidget);
  });

  // RNF09 (a)
  testWidgets('cumple las pautas de accesibilidad en claro y oscuro', (tester) async {
    await expectPautasAccesibilidad(tester, (tema) async {
      await tester.pumpWidget(covbApp(
        ArtworkDetailScreen(
          key: UniqueKey(),
          artworkId: '9',
          initialArtwork: testArtwork(id: '9', titulo: 'Cóndor Andino'),
        ),
        theme: tema,
        overrides: [
          ...base(),
          artworkDetailProvider.overrideWith((ref, id) => throw StateError('no debía pedirse')),
        ],
      ));
      await tester.pumpAndSettle();
    });
  });
}
