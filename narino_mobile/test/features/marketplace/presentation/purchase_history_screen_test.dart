// Las pantallas se construyen sin `const` a propósito: así la línea del
// constructor queda ejecutada (cobertura) y no solo evaluada en compilación.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/features/marketplace/data/marketplace_repository.dart';
import 'package:narino_cultura/features/marketplace/domain/order_model.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/cart_provider.dart';
import 'package:narino_cultura/features/marketplace/presentation/screens/purchase_history_screen.dart';

import '../support/mkt_factories.dart';
import '../support/mkt_install_fake_url_launcher.dart';
import '../support/mkt_pump_app.dart';

class _MockRepo extends Mock implements MarketplaceRepository {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _MockRepo repo;
  late List<String> abiertas;

  setUp(() {
    repo = _MockRepo();
    abiertas = installMktFakeUrlLauncher();
  });

  final unaObra = [
    const OrderItemModel(
        obraId: 'o1',
        obraTitulo: 'Cóndor Andino',
        artistaNombre: 'María',
        precio: 320000),
  ];

  final ordenes = [
    mktOrder(
        id: 'pagada-0001',
        estado: 'completado',
        creadoEn: DateTime(2026, 11, 20),
        total: 320000,
        items: unaObra,
        comprobante: 'https://api.test/c.pdf'),
    mktOrder(
        id: 'pendiente-02',
        estado: 'pendiente',
        creadoEn: DateTime(2026, 11, 25)),
    mktOrder(
        id: 'cancelada-03',
        estado: 'fallido',
        creadoEn: DateTime(2026, 10, 1),
        items: const []),
    mktOrder(
        id: 'reembolsada-4',
        estado: 'reembolsado',
        creadoEn: DateTime(2026, 9, 1),
        items: unaObra),
  ];

  Future<void> abrir(WidgetTester tester, List<OrderModel> list,
      {double height = 2000}) {
    when(() => repo.getPurchaseHistory()).thenAnswer((_) async => list);
    return mktPumpApp(
      tester,
      const PurchaseHistoryScreen(),
      width: 1000,
      height: height,
      overrides: [marketplaceRepositoryProvider.overrideWithValue(repo)],
    );
  }

  testWidgets('lista las órdenes, la más reciente primero, con su estado',
      (tester) async {
    await abrir(tester, ordenes);

    expect(find.text('Mis compras'), findsOneWidget);
    // Títulos según la cantidad de obras.
    expect(find.text('Cóndor Andino'), findsNWidgets(2));
    expect(find.text('Cóndor Andino y 1 más'), findsOneWidget);
    expect(find.text('Orden #CANCELAD'), findsOneWidget);
    // Etiquetas de estado (las de las tarjetas, no las de los filtros).
    expect(find.text('Pagado'), findsOneWidget);
    expect(find.text('Pendiente'), findsOneWidget);
    expect(find.text('Cancelado'), findsOneWidget);
    expect(find.text('Reembolsado'), findsOneWidget);
    // Orden: pendiente (25 nov) antes que pagada (20 nov).
    final pend = tester.getTopLeft(find.text('Cóndor Andino y 1 más')).dy;
    final pag = tester.getTopLeft(find.text('Cóndor Andino').first).dy;
    expect(pend, lessThan(pag));
    expect(find.textContaining('20 nov 2026'), findsOneWidget);
  });

  testWidgets('los filtros muestran solo las órdenes de ese estado',
      (tester) async {
    await abrir(tester, ordenes);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Pendientes'));
    await mktSettle(tester);
    expect(find.text('Cóndor Andino y 1 más'), findsOneWidget);
    expect(find.text('Orden #CANCELAD'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Cancelados'));
    await mktSettle(tester);
    expect(find.text('Orden #CANCELAD'), findsOneWidget);
    expect(find.text('Cóndor Andino y 1 más'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Todas'));
    await mktSettle(tester);
    expect(find.text('Cóndor Andino y 1 más'), findsOneWidget);
  });

  testWidgets('un filtro sin resultados lo dice', (tester) async {
    await abrir(tester, [ordenes[0]]);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Reembolsados'));
    await mktSettle(tester);

    expect(find.text('Nada por aquí'), findsOneWidget);
    expect(find.text('No tienes compras con este estado.'), findsOneWidget);
  });

  testWidgets('tocar una orden abre su detalle', (tester) async {
    await abrir(tester, [ordenes[0]]);

    await tester.tap(find.text('Cóndor Andino'));
    await mktSettle(tester);

    expect(find.text('ruta:/marketplace/order/pagada-0001'), findsOneWidget);
  });

  testWidgets('una orden pagada con comprobante lo abre desde la tarjeta',
      (tester) async {
    await abrir(tester, [ordenes[0]]);

    await tester.tap(find.text('Comprobante'));
    await mktSettle(tester);

    expect(abiertas, ['https://api.test/c.pdf']);
  });

  testWidgets('sin compras invita a ir a la tienda', (tester) async {
    await abrir(tester, const []);

    expect(find.text('Aún no has comprado obras'), findsOneWidget);
    await tester.tap(find.text('Ir a la tienda'));
    await mktSettle(tester);
    expect(find.text('ruta:/marketplace'), findsOneWidget);
  });

  testWidgets('error: motivo y Reintentar', (tester) async {
    var n = 0;
    when(() => repo.getPurchaseHistory()).thenAnswer((_) async {
      if (++n == 1) throw 'Sin conexión';
      return [ordenes[0]];
    });
    await mktPumpApp(tester, const PurchaseHistoryScreen(),
        overrides: [marketplaceRepositoryProvider.overrideWithValue(repo)]);

    expect(find.text('No pudimos cargar tus compras'), findsOneWidget);
    await tester.tap(find.text('Reintentar'));
    await mktSettle(tester);

    expect(find.text('Cóndor Andino'), findsOneWidget);
  });

  testWidgets('deslizar hacia abajo vuelve a pedir las compras',
      (tester) async {
    await abrir(tester, ordenes, height: 500);

    await tester.fling(find.byType(ListView).last, const Offset(0, 400), 1000);
    await mktSettle(tester);
    await tester.pump(const Duration(seconds: 1));

    verify(() => repo.getPurchaseHistory()).called(2);
  });

  testWidgets('mientras carga muestra un indicador', (tester) async {
    when(() => repo.getPurchaseHistory()).thenAnswer((_) async {
      await Future<void>.delayed(const Duration(seconds: 1));
      return const [];
    });
    await mktPumpApp(tester, const PurchaseHistoryScreen(),
        overrides: [marketplaceRepositoryProvider.overrideWithValue(repo)]);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });
}
