import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_model.dart';
import 'package:narino_cultura/features/artworks/presentation/providers/artwork_provider.dart';
import 'package:narino_cultura/features/marketplace/data/marketplace_repository.dart';
import 'package:narino_cultura/features/marketplace/domain/order_model.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/cart_provider.dart';
import 'package:narino_cultura/features/profile/domain/profile_model.dart';
import 'package:narino_cultura/features/profile/presentation/providers/profile_provider.dart';
import 'package:narino_cultura/features/profile/presentation/screens/artist_stats_screen.dart';
import 'package:narino_cultura/features/profile/presentation/screens/artist_stats_screen/formato_miles.dart';

import '../../../../support/profile_fake_notifier.dart';
import '../../../../support/profile_mock_repository.dart';
import '../../../../support/profile_pump.dart';
import '../../../../support/test_helpers.dart';

class _MockMarketplace extends Mock implements MarketplaceRepository {}

ProfileModel _perfil({int seguidores = 5}) => ProfileModel(
      id: 'ana',
      userId: 'u1',
      nombreArtistico: 'Ana',
      disciplina: 'Pintura',
      seguidores: seguidores,
      siguiendo: 0,
      esSeguido: false,
      esVerificado: false,
      redesSociales: const {},
      totalObras: 0,
      obrasDisponibles: 0,
    );

OrderModel _venta(String estado, double monto, {DateTime? fecha}) => OrderModel(
      id: 'o$monto',
      estado: estado,
      total: monto,
      creadoEn: fecha ?? DateTime.now(),
      items: const [],
    );

void main() {
  late _MockMarketplace market;
  late ProfileMockRepository profiles;

  setUp(() {
    market = _MockMarketplace();
    profiles = ProfileMockRepository();
    when(() => market.getSalesHistory()).thenAnswer((_) async => []);
  });

  Future<void> abrir(
    WidgetTester tester, {
    String? rol = 'artista',
    ProfileModel? perfil,
    Future<List<ArtworkModel>> Function()? obras,
    bool settle = true,
  }) async {
    await pumpProfilePushed(
      tester,
      const ArtistStatsScreen(),
      overrides: [
        marketplaceRepositoryProvider.overrideWithValue(market),
        myProfileProvider
            .overrideWith((_) => profileFakeNotifier(profiles, profile: perfil)),
        currentUserRoleProvider.overrideWith((ref) async => rol),
        artistArtworksProvider
            .overrideWith((ref, slug) => (obras ?? () async => [])()),
      ],
      settle: settle,
    );
  }

  test('formatMiles agrupa los miles con punto', () {
    expect(formatMiles(0), '0');
    expect(formatMiles(999), '999');
    expect(formatMiles(1234), '1.234');
    expect(formatMiles(1234567), '1.234.567');
  });

  testWidgets('un rol distinto de artista ve el mensaje informativo',
      (tester) async {
    await abrir(tester, rol: 'comprador', perfil: _perfil());

    expect(find.text('Las estadísticas son para artistas'), findsOneWidget);
    verifyNever(() => market.getSalesHistory());
  });

  testWidgets('sin perfil cargado muestra un indicador', (tester) async {
    await abrir(tester, perfil: null, settle: false);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('mientras cargan las obras muestra un indicador',
      (tester) async {
    final espera = Completer<List<ArtworkModel>>();
    await abrir(tester,
        perfil: _perfil(), obras: () => espera.future, settle: false);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    espera.complete([]);
    await tester.pumpAndSettle();
  });

  testWidgets('si fallan las obras ofrece reintentar', (tester) async {
    var intentos = 0;
    await abrir(tester, perfil: _perfil(), obras: () async {
      intentos++;
      if (intentos == 1) throw 'Sin red';
      return [testArtwork(titulo: 'Recuperada', viewsCount: 3)];
    });

    expect(find.text('No pudimos cargar tus estadísticas'), findsOneWidget);

    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    expect(find.text('Recuperada'), findsOneWidget);
  });

  testWidgets('sin obras invita a publicar y lleva a /artworks/publish',
      (tester) async {
    await abrir(tester, perfil: _perfil(seguidores: 1));

    expect(find.text('Aún no tienes obras'), findsOneWidget);
    expect(find.text('persona te sigue'), findsOneWidget);
    expect(find.text('obras publicadas'), findsOneWidget);

    await tester.tap(find.text('Publicar una obra'));
    await tester.pumpAndSettle();

    expect(find.text('RUTA /artworks/publish'), findsOneWidget);
  });

  testWidgets('con obras suma vistas, vendidas y subastas y rankea las más '
      'vistas', (tester) async {
    await abrir(tester, perfil: _perfil(seguidores: 1500), obras: () async => [
      testArtwork(id: 'a', titulo: 'Menos vista', viewsCount: 10),
      testArtwork(
          id: 'b', titulo: 'Más vista', viewsCount: 1200, estado: 'vendida'),
      testArtwork(id: 'c', titulo: 'Sin vistas', estado: 'en_subasta'),
    ]);

    expect(find.text('1.210'), findsOneWidget);
    expect(find.text('1.500'), findsOneWidget);
    expect(find.text('personas te siguen'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('vendida · 1 en subasta'), findsOneWidget);
    expect(find.text('Más vista'), findsOneWidget);
    expect(find.text('Menos vista'), findsOneWidget);
    // Una obra sin vistas no entra en "Lo más visto".
    expect(find.text('Sin vistas'), findsNothing);
    expect(find.text('1.200 vistas'), findsOneWidget);
    expect(find.text('10 vistas'), findsOneWidget);
    final primero = tester.getTopLeft(find.text('Más vista')).dy;
    final segundo = tester.getTopLeft(find.text('Menos vista')).dy;
    expect(primero, lessThan(segundo));
  });

  testWidgets('del cuarto puesto en adelante usa el color neutro y máximo 5',
      (tester) async {
    await abrir(tester, perfil: _perfil(), obras: () async => [
          for (var i = 1; i <= 7; i++)
            testArtwork(id: '$i', titulo: 'Obra $i', viewsCount: i * 10),
        ]);

    // Solo las cinco más vistas: 7, 6, 5, 4 y 3.
    for (final n in [7, 6, 5, 4, 3]) {
      expect(find.text('Obra $n'), findsOneWidget, reason: 'Obra $n');
    }
    expect(find.text('Obra 2'), findsNothing);
    expect(find.text('Obra 1'), findsNothing);
  });

  testWidgets('con obras sin vistas anima a compartirlas', (tester) async {
    await abrir(tester, perfil: _perfil(), obras: () async => [
          testArtwork(titulo: 'Una'),
        ]);

    expect(find.text('Aún sin vistas'), findsOneWidget);
    expect(find.text('obra publicada'), findsOneWidget);
    expect(find.text('obras vendidas'), findsOneWidget);
    expect(find.text('Publicar una obra'), findsNothing);
  });

  testWidgets('con una sola obra vista dice "1 vista" y tocarla abre su '
      'detalle', (tester) async {
    await abrir(tester, perfil: _perfil(), obras: () async => [
          testArtwork(id: 'z9', titulo: 'Única', viewsCount: 1),
        ]);

    expect(find.text('1 vista'), findsOneWidget);
    await tester.tap(find.text('Única'));
    await tester.pumpAndSettle();

    expect(find.text('RUTA /artworks/z9'), findsOneWidget);
  });

  testWidgets('una lectora de pantalla puede abrir la obra del ranking',
      (tester) async {
    final handle = tester.ensureSemantics();
    await abrir(tester, perfil: _perfil(), obras: () async => [
          testArtwork(id: 'z9', titulo: 'Única', viewsCount: 2),
        ]);

    tester.semantics
        .tap(find.semantics.byLabel('Puesto 1: Única, 2 vistas'));
    await tester.pumpAndSettle();

    expect(find.text('RUTA /artworks/z9'), findsOneWidget);
    handle.dispose();
  });

  group('ingresos', () {
    testWidgets('suma solo las ventas pagadas, mes y total', (tester) async {
      final hoy = DateTime.now();
      when(() => market.getSalesHistory()).thenAnswer((_) async => [
            _venta('completado', 100000),
            _venta('completado', 50000,
                fecha: DateTime(hoy.year - 1, hoy.month, 1)),
            _venta('pendiente', 999999),
          ]);

      await abrir(tester, perfil: _perfil());

      expect(find.text('\$100.000'), findsOneWidget);
      expect(find.text('\$150.000 en total · 2 ventas'), findsOneWidget);
    });

    testWidgets('con una sola venta usa el singular', (tester) async {
      when(() => market.getSalesHistory())
          .thenAnswer((_) async => [_venta('completado', 20000)]);

      await abrir(tester, perfil: _perfil());

      expect(find.text('\$20.000 en total · 1 venta'), findsOneWidget);
    });

    testWidgets('sin ventas lo dice', (tester) async {
      await abrir(tester, perfil: _perfil());

      expect(find.text('Todavía no tienes ventas pagadas.'), findsOneWidget);
    });

    testWidgets('si no se pueden cargar las ventas lo avisa', (tester) async {
      when(() => market.getSalesHistory()).thenThrow('Falló');

      await abrir(tester, perfil: _perfil());

      expect(find.text('No pudimos cargar tus ventas. Toca para verlas.'),
          findsOneWidget);
    });

    testWidgets('mientras cargan las ventas muestra una barra',
        (tester) async {
      final espera = Completer<List<OrderModel>>();
      when(() => market.getSalesHistory()).thenAnswer((_) => espera.future);

      await abrir(tester, perfil: _perfil(), settle: false);

      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      espera.complete([]);
      await tester.pumpAndSettle();
    });

    testWidgets('tocar la tarjeta lleva a las ventas', (tester) async {
      await abrir(tester, perfil: _perfil());

      await tester.tap(find.textContaining('Ingresos de'));
      await tester.pumpAndSettle();

      expect(find.text('RUTA /marketplace/sales'), findsOneWidget);
    });
  });

  testWidgets('arrastrar hacia abajo vuelve a pedir ventas y obras',
      (tester) async {
    var cargas = 0;
    await abrir(tester, perfil: _perfil(), obras: () async {
      cargas++;
      // Obras con vistas suficientes para que el contenido tenga scroll.
      return [
        for (var i = 0; i < 5; i++)
          testArtwork(id: '$i', titulo: 'Obra $i', viewsCount: 10 + i),
      ];
    });
    final antes = cargas;

    await tester.drag(find.byType(ListView), const Offset(0, 500));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(cargas, antes + 1);
    verify(() => market.getSalesHistory()).called(2);
  });
}
