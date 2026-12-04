// Las pantallas se construyen sin `const` a propósito: así la línea del
// constructor queda ejecutada (cobertura) y no solo evaluada en compilación.

import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/auctions/data/auctions_repository.dart';
import 'package:narino_cultura/features/auctions/domain/auction_model.dart';
import 'package:narino_cultura/features/auctions/presentation/providers/auctions_provider.dart';
import 'package:narino_cultura/features/auctions/presentation/screens/auctions_screen.dart';

import '../support/auc_install_fake_path_provider.dart';
import '../support/auc_model_factory.dart';
import '../support/auc_pump_app.dart';
import '../../../support/pautas_accesibilidad.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';

class _MockRepo extends Mock implements AuctionsRepository {}

void main() {
  late _MockRepo repo;

  setUp(() => repo = _MockRepo());

  List<Override> overrides({String? role, String? userId}) => [
        auctionsRepositoryProvider.overrideWithValue(repo),
        currentUserRoleProvider.overrideWith((ref) async => role),
        currentUserIdProvider.overrideWith((ref) async => userId),
      ];

  void stubList(List<AuctionModel> list) =>
      when(() => repo.getAuctions(estado: 'activa'))
          .thenAnswer((_) async => list);

  testWidgets('mientras carga muestra el indicador y luego la lista',
      (tester) async {
    final gate = Completer<List<AuctionModel>>();
    when(() => repo.getAuctions(estado: 'activa'))
        .thenAnswer((_) => gate.future);

    await aucPumpApp(tester, const AuctionsScreen(), overrides: overrides());
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    gate.complete([aucModel(titulo: 'Volcán Galeras')]);
    await aucSettle(tester);

    expect(find.text('SUBASTAS EN VIVO'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Volcán Galeras'), findsOneWidget);
  });

  testWidgets('separa "En vivo ahora" de "Próximamente" y cuenta las subastas',
      (tester) async {
    stubList([
      aucModel(id: '1', titulo: 'En vivo uno'),
      aucModel(id: '2', titulo: 'En vivo dos'),
      aucModel(
          id: '3',
          titulo: 'Futura tardía',
          inicio: const Duration(days: 3),
          cierre: const Duration(days: 6)),
      aucModel(
          id: '4',
          titulo: 'Futura pronto',
          inicio: const Duration(days: 1),
          cierre: const Duration(days: 4)),
      aucModel(id: '5', titulo: 'Cancelada', estado: 'cancelada'),
    ]);

    await aucPumpApp(tester, const AuctionsScreen(),
        overrides: overrides(), height: 4000);

    expect(find.text('En vivo ahora'), findsOneWidget);
    expect(find.text('2 subastas'), findsOneWidget);
    expect(find.text('Próximamente'), findsWidgets);
    expect(find.text('En vivo uno'), findsOneWidget);
    // Las canceladas no se listan.
    expect(find.text('Cancelada'), findsNothing);
    // Las próximas van ordenadas por fecha de inicio.
    final pronto = tester.getTopLeft(find.text('Futura pronto')).dy;
    final tarde = tester.getTopLeft(find.text('Futura tardía')).dy;
    expect(pronto, lessThan(tarde));
  });

  testWidgets('una sola subasta en vivo dice "1 subasta"', (tester) async {
    stubList([aucModel()]);
    await aucPumpApp(tester, const AuctionsScreen(), overrides: overrides());
    expect(find.text('1 subasta'), findsOneWidget);
    expect(find.text('Próximamente'), findsNothing);
  });

  testWidgets('la tarjeta muestra precio base o puja actual y "VAS GANANDO"',
      (tester) async {
    stubList([
      aucModel(id: 'sin', titulo: 'Sin pujas'),
      aucModel(
          id: 'con',
          titulo: 'Con pujas',
          actual: 520000,
          lider: 'yo',
          totalPujas: 2),
    ]);

    await aucPumpApp(tester, const AuctionsScreen(),
        overrides: overrides(userId: 'yo'));

    expect(find.text('Precio base'), findsOneWidget);
    expect(find.text('Puja actual'), findsOneWidget);
    expect(find.text(r'$520.000'), findsOneWidget);
    expect(find.text('VAS GANANDO'), findsOneWidget);
  });

  testWidgets('quien no lidera no ve "VAS GANANDO"', (tester) async {
    stubList([aucModel(lider: 'otro', actual: 500000)]);
    await aucPumpApp(tester, const AuctionsScreen(),
        overrides: overrides(userId: 'yo'));
    expect(find.text('VAS GANANDO'), findsNothing);
  });

  testWidgets('tocar una tarjeta abre el detalle de esa subasta',
      (tester) async {
    stubList([aucModel(id: 'a77', titulo: 'Abrir esta')]);
    await aucPumpApp(tester, const AuctionsScreen(), overrides: overrides());

    await tester.tap(find.text('Abrir esta'));
    await aucSettle(tester);

    expect(find.text('ruta:/auctions/a77'), findsOneWidget);
  });

  testWidgets('el botón de historial navega a /auctions/history',
      (tester) async {
    stubList([aucModel()]);
    await aucPumpApp(tester, const AuctionsScreen(), overrides: overrides());

    await tester.tap(find.byTooltip('Mi historial'));
    await aucSettle(tester);

    expect(find.text('ruta:/auctions/history'), findsOneWidget);
  });

  group('lista vacía', () {
    testWidgets('visitante: mensaje sin acción de crear', (tester) async {
      stubList(<AuctionModel>[]);
      await aucPumpApp(tester, const AuctionsScreen(), overrides: overrides());

      expect(find.text('No hay subastas en este momento'), findsOneWidget);
      expect(find.textContaining('Vuelve pronto'), findsOneWidget);
      expect(find.text('Abrir una subasta'), findsNothing);
      expect(find.byTooltip('Abrir subasta'), findsNothing);
    });

    for (final rol in ['artista']) {
      testWidgets('$rol puede abrir una subasta desde el estado vacío',
          (tester) async {
        stubList(<AuctionModel>[]);
        await aucPumpApp(tester, const AuctionsScreen(),
            overrides: overrides(role: rol));

        expect(find.textContaining('Abre una subasta con una de tus obras'),
            findsOneWidget);
        await tester.tap(find.text('Abrir una subasta'));
        await aucSettle(tester);

        expect(find.text('ruta:/auctions/new'), findsOneWidget);
      });
    }

    testWidgets(
        'V-0035: el administrador modera, no vende: sin «Abrir subasta» ni en '
        'el encabezado ni en el estado vacío', (tester) async {
      stubList(<AuctionModel>[]);
      await aucPumpApp(tester, const AuctionsScreen(),
          overrides: overrides(role: 'admin'));

      expect(find.text('Abrir una subasta'), findsNothing);
      expect(find.byTooltip('Abrir subasta'), findsNothing);
    });

    testWidgets('el botón "+" del encabezado solo lo ve el artista',
        (tester) async {
      stubList([aucModel()]);
      await aucPumpApp(tester, const AuctionsScreen(),
          overrides: overrides(role: 'artista'));

      await tester.tap(find.byTooltip('Abrir subasta'));
      await aucSettle(tester);

      expect(find.text('ruta:/auctions/new'), findsOneWidget);
    });
  });

  group('error', () {
    testWidgets('muestra el mensaje y Reintentar vuelve a cargar',
        (tester) async {
      var llamadas = 0;
      when(() => repo.getAuctions(estado: 'activa')).thenAnswer((_) async {
        llamadas++;
        if (llamadas == 1) throw 'Sin conexión a internet';
        return [aucModel(titulo: 'Recuperada')];
      });

      await aucPumpApp(tester, const AuctionsScreen(), overrides: overrides());

      expect(find.text('No pudimos cargar las subastas'), findsOneWidget);
      expect(find.text('Sin conexión a internet'), findsOneWidget);

      await tester.tap(find.text('Reintentar'));
      await aucSettle(tester);

      expect(find.text('Recuperada'), findsOneWidget);
      expect(llamadas, 2);
    });
  });

  testWidgets('deslizar hacia abajo recarga las subastas', (tester) async {
    stubList([aucModel(titulo: 'Una')]);
    await aucPumpApp(tester, const AuctionsScreen(), overrides: overrides());

    await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
    await aucSettle(tester);
    await tester.pump(const Duration(seconds: 1));

    verify(() => repo.getAuctions(estado: 'activa')).called(2);
  });

  testWidgets('funciona también con el tema oscuro', (tester) async {
    stubList([aucModel(titulo: 'Oscura')]);
    await aucPumpApp(tester, const AuctionsScreen(),
        overrides: overrides(), dark: true);
    expect(find.text('Oscura'), findsOneWidget);
  });

  testWidgets('a menos de una hora del cierre la cuenta regresiva es urgente',
      (tester) async {
    stubList([aucModel(cierre: const Duration(minutes: 30))]);
    await aucPumpApp(tester, const AuctionsScreen(), overrides: overrides());

    expect(find.textContaining(RegExp(r'Cierra en 00:(29|30):')),
        findsOneWidget);
  });

  testWidgets('una subasta programada cuenta hacia el inicio',
      (tester) async {
    stubList([
      aucModel(
          inicio: const Duration(hours: 3), cierre: const Duration(days: 1))
    ]);
    await aucPumpApp(tester, const AuctionsScreen(), overrides: overrides());

    expect(find.textContaining(RegExp(r'Empieza en 0[23]:')), findsOneWidget);
  });

  testWidgets('la tarjeta carga la imagen de la obra cuando hay URL',
      (tester) async {
    installAucFakePathProvider();
    stubList([aucModel(imagenUrl: 'https://img.test/obra.png')]);
    await aucPumpApp(tester, const AuctionsScreen(), overrides: overrides());

    expect(find.byType(CachedNetworkImage), findsOneWidget);
    // Mientras no llega (o si falla) se ve el respaldo con el martillo.
    expect(find.byIcon(Icons.gavel_rounded), findsWidgets);
  });

  // RNF09 (a): con subastas, sobre el fondo del shell
  testWidgets('cumple las pautas de accesibilidad en claro y oscuro', (tester) async {
    stubList([aucModel(titulo: 'Volcán Galeras'), aucModel(id: 'a2', titulo: 'Laguna de la Cocha')]);
    await expectPautasAccesibilidad(tester, (tema) async {
      await aucPumpApp(tester, NcFondoCarnaval(child: AuctionsScreen(key: UniqueKey())),
          overrides: overrides(), dark: tema.brightness == Brightness.dark);
      await aucSettle(tester);
    });
  });
}
