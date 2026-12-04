// Las pantallas se construyen sin `const` a propósito: así la línea del
// constructor queda ejecutada (cobertura) y no solo evaluada en compilación.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/features/marketplace/data/marketplace_repository.dart';
import 'package:narino_cultura/features/marketplace/domain/order_model.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/cart_provider.dart';
import 'package:narino_cultura/features/marketplace/presentation/screens/sales_history_screen.dart';

import '../support/mkt_factories.dart';
import '../support/mkt_pump_app.dart';

class _MockRepo extends Mock implements MarketplaceRepository {}

void main() {
  late _MockRepo repo;

  setUp(() => repo = _MockRepo());

  Future<void> abrir(WidgetTester tester, List<OrderModel> list,
      {double height = 2000}) {
    when(() => repo.getSalesHistory()).thenAnswer((_) async => list);
    return mktPumpApp(
      tester,
      const SalesHistoryScreen(),
      height: height,
      overrides: [marketplaceRepositoryProvider.overrideWithValue(repo)],
    );
  }

  testWidgets('resume lo ganado este mes, el histórico y las obras vendidas',
      (tester) async {
    final ahora = DateTime.now();
    final mesPasado = DateTime(ahora.year, ahora.month - 1, 15);
    await abrir(tester, [
      // Este mes: el artista recibe 270.000 de 300.000.
      mktOrder(
          id: 'v1',
          estado: 'completado',
          total: 300000,
          montoVendedor: 270000,
          creadoEn: ahora,
          items: const [
            OrderItemModel(
                obraId: 'o1',
                obraTitulo: 'Obra del mes',
                artistaNombre: '',
                precio: 300000)
          ]),
      // Mes pasado, sin seller_amount: se usa el total (2 obras).
      mktOrder(
          id: 'v2',
          estado: 'completado',
          total: 500000,
          creadoEn: mesPasado),
      // No pagada: no cuenta en las estadísticas.
      mktOrder(id: 'v3', estado: 'pendiente', total: 900000, creadoEn: ahora),
    ]);

    expect(find.text('Mis ventas'), findsOneWidget);
    expect(find.text('GANADO ESTE MES'), findsOneWidget);
    // Mes: 270.000; histórico: 270.000 + 500.000.
    expect(find.text(r'$270.000'), findsWidgets);
    expect(find.text(r'$770.000'), findsOneWidget);
    // Obras vendidas: 1 (v1) + 2 (v2); la pendiente no suma.
    expect(find.text('3'), findsOneWidget);
    expect(find.text('Total histórico'), findsOneWidget);
    expect(find.text('Obras vendidas'), findsOneWidget);
    expect(find.text('Historial'), findsOneWidget);
    // En ventas la orden pagada se rotula "Vendida".
    expect(find.text('Vendida'), findsNWidgets(2));
  });

  testWidgets('sin ventas muestra ceros y una invitación a publicar',
      (tester) async {
    await abrir(tester, const []);

    expect(find.text(r'$0'), findsWidgets);
    expect(find.text('Tu primera venta está cerca'), findsOneWidget);
    expect(find.text('Historial'), findsNothing);

    await tester.tap(find.text('Publicar una obra'));
    await mktSettle(tester);
    expect(find.text('ruta:/artworks/publish'), findsOneWidget);
  });

  testWidgets('tocar una venta abre el detalle de la orden', (tester) async {
    await abrir(tester, [
      mktOrder(id: 'venta-9', estado: 'completado', creadoEn: DateTime.now()),
    ]);

    await tester.tap(find.text('Cóndor Andino y 1 más'));
    await mktSettle(tester);

    expect(find.text('ruta:/marketplace/order/venta-9'), findsOneWidget);
  });

  testWidgets('error: motivo y Reintentar', (tester) async {
    var n = 0;
    when(() => repo.getSalesHistory()).thenAnswer((_) async {
      if (++n == 1) throw 'Sin conexión';
      return const <OrderModel>[];
    });
    await mktPumpApp(tester, const SalesHistoryScreen(),
        overrides: [marketplaceRepositoryProvider.overrideWithValue(repo)]);

    expect(find.text('No pudimos cargar tus ventas'), findsOneWidget);
    await tester.tap(find.text('Reintentar'));
    await mktSettle(tester);

    expect(find.text('GANADO ESTE MES'), findsOneWidget);
  });

  testWidgets('deslizar hacia abajo vuelve a pedir las ventas', (tester) async {
    await abrir(tester, [mktOrder(estado: 'completado')], height: 400);

    await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
    await mktSettle(tester);
    await tester.pump(const Duration(seconds: 1));

    verify(() => repo.getSalesHistory()).called(2);
  });

  testWidgets('mientras carga muestra un indicador', (tester) async {
    when(() => repo.getSalesHistory()).thenAnswer((_) async {
      await Future<void>.delayed(const Duration(seconds: 1));
      return const <OrderModel>[];
    });
    await mktPumpApp(tester, const SalesHistoryScreen(),
        overrides: [marketplaceRepositoryProvider.overrideWithValue(repo)]);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });
}
