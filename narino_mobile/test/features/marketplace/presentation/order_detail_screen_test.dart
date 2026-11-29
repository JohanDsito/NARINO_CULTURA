// Las pantallas se construyen sin `const` a propósito: así la línea del
// constructor queda ejecutada (cobertura) y no solo evaluada en compilación.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/features/marketplace/data/marketplace_repository.dart';
import 'package:narino_cultura/features/marketplace/domain/order_item_model.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/cart_provider.dart';
import 'package:narino_cultura/features/marketplace/presentation/screens/order_detail_screen.dart';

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

  Future<void> abrir(WidgetTester tester) => mktPumpApp(
        tester,
        const OrderDetailScreen(orderId: 'o1'),
        overrides: [marketplaceRepositoryProvider.overrideWithValue(repo)],
      );

  testWidgets('orden pagada: estado, fecha, obras, total y comprobante',
      (tester) async {
    when(() => repo.getOrderDetail('o1')).thenAnswer((_) async => mktOrder(
          estado: 'completado',
          creadoEn: DateTime(2026, 11, 6),
          comprobante: 'https://api.test/comprobante.pdf',
        ));
    await abrir(tester);

    expect(find.text('Orden #O1'), findsOneWidget);
    expect(find.text('Pagada'), findsOneWidget);
    expect(find.text('Creada el 6 nov 2026'), findsOneWidget);
    expect(find.text('Cóndor Andino'), findsOneWidget);
    expect(find.text('Luna de Pasto'), findsOneWidget);
    expect(find.text('María Torres'), findsOneWidget);
    expect(find.text(r'$640.000'), findsOneWidget);
    // Pagada: no se ofrece completar el pago.
    expect(find.text('Completar pago'), findsNothing);

    await tester.tap(find.text('Descargar comprobante'));
    await mktSettle(tester);
    expect(abiertas, ['https://api.test/comprobante.pdf']);
  });

  testWidgets('pagada sin comprobante no ofrece descargarlo', (tester) async {
    when(() => repo.getOrderDetail('o1'))
        .thenAnswer((_) async => mktOrder(estado: 'completado'));
    await abrir(tester);
    expect(find.text('Descargar comprobante'), findsNothing);
  });

  testWidgets('un comprobante en una orden pendiente no se muestra',
      (tester) async {
    when(() => repo.getOrderDetail('o1')).thenAnswer(
        (_) async => mktOrder(estado: 'pendiente', comprobante: 'https://x/c.pdf'));
    await abrir(tester);
    expect(find.text('Descargar comprobante'), findsNothing);
  });

  testWidgets('orden pendiente: ofrece completar el pago', (tester) async {
    when(() => repo.getOrderDetail('o1'))
        .thenAnswer((_) async => mktOrder(estado: 'pendiente'));
    await abrir(tester);

    expect(find.text('Pendiente de pago'), findsOneWidget);
    await tester.tap(find.text('Completar pago'));
    await mktSettle(tester);

    expect(find.text('ruta:/marketplace/checkout?orderId=o1'), findsOneWidget);
  });

  for (final c in {
    'fallido': 'Cancelada',
    'reembolsado': 'Reembolsada',
  }.entries) {
    testWidgets('orden ${c.key}: etiqueta "${c.value}" y sin acciones',
        (tester) async {
      when(() => repo.getOrderDetail('o1'))
          .thenAnswer((_) async => mktOrder(estado: c.key));
      await abrir(tester);

      expect(find.text(c.value), findsOneWidget);
      expect(find.text('Completar pago'), findsNothing);
    });
  }

  testWidgets('tocar una obra abre su ficha', (tester) async {
    when(() => repo.getOrderDetail('o1')).thenAnswer((_) async => mktOrder());
    await abrir(tester);

    await tester.tap(find.text('Luna de Pasto'));
    await mktSettle(tester);

    expect(find.text('ruta:/artworks/o2'), findsOneWidget);
  });

  testWidgets('una obra eliminada se muestra con su copia y no abre ficha',
      (tester) async {
    when(() => repo.getOrderDetail('o1')).thenAnswer((_) async => mktOrder(
          estado: 'completado',
          items: const [
            OrderItemModel(
                obraId: null,
                obraTitulo: 'Obra que ya no existe',
                artistaNombre: 'Ana Díaz',
                precio: 320000),
          ],
        ));
    await abrir(tester);

    expect(find.text('Obra que ya no existe'), findsOneWidget);
    expect(find.text('Ana Díaz'), findsOneWidget);

    await tester.tap(find.text('Obra que ya no existe'));
    await mktSettle(tester);

    expect(find.textContaining('ruta:/artworks'), findsNothing);
    expect(find.text('Obra que ya no existe'), findsOneWidget);
  });
  testWidgets('error: motivo y Reintentar', (tester) async {
    var n = 0;
    when(() => repo.getOrderDetail('o1')).thenAnswer((_) async {
      if (++n == 1) throw 'Sin conexión';
      return mktOrder(estado: 'completado');
    });
    await abrir(tester);

    expect(find.text('No pudimos cargar la orden'), findsOneWidget);
    expect(find.text('Sin conexión'), findsOneWidget);

    await tester.tap(find.text('Reintentar'));
    await mktSettle(tester);

    expect(find.text('Pagada'), findsOneWidget);
  });

  testWidgets('mientras carga muestra un indicador', (tester) async {
    when(() => repo.getOrderDetail('o1')).thenAnswer((_) async {
      await Future<void>.delayed(const Duration(seconds: 1));
      return mktOrder();
    });
    await mktPumpApp(tester, const OrderDetailScreen(orderId: 'o1'),
        overrides: [marketplaceRepositoryProvider.overrideWithValue(repo)]);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });
}
