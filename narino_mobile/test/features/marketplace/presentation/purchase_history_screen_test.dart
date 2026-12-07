// Las pantallas se construyen sin `const` a propósito: así la línea del
// constructor queda ejecutada (cobertura) y no solo evaluada en compilación.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/features/marketplace/data/marketplace_repository.dart';
import 'package:narino_cultura/features/marketplace/domain/filtro_compras.dart';
import 'package:narino_cultura/features/marketplace/domain/order_model.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/cart_provider.dart';
import 'package:narino_cultura/features/marketplace/presentation/screens/purchase_history_screen.dart';
import 'package:narino_cultura/features/marketplace/presentation/screens/purchase_history_screen/fechas_de_compra.dart';

import '../support/mkt_factories.dart';
import '../support/mkt_install_fake_url_launcher.dart';
import '../support/mkt_pump_app.dart';

class _MockRepo extends Mock implements MarketplaceRepository {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => registerFallbackValue(const FiltroCompras()));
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

  // Hace de backend: aplica el estado y las fechas del filtro que llega (HU-24).
  List<OrderModel> filtrar(List<OrderModel> list, FiltroCompras f) => [
        for (final o in list)
          if ((f.estado == 'todos' || o.estado == f.estado) &&
              (f.desde == null || !o.creadoEn.isBefore(f.desde!)) &&
              (f.hasta == null || !o.creadoEn.isAfter(f.hasta!)))
            o,
      ];

  Future<void> abrir(WidgetTester tester, List<OrderModel> list,
      {double height = 2000}) {
    when(() => repo.getPurchaseHistory(filtro: any(named: 'filtro'))).thenAnswer(
        (i) async => filtrar(list, i.namedArguments[#filtro] as FiltroCompras));
    return mktPumpApp(
      tester,
      PurchaseHistoryScreen(hoy: DateTime(2026, 11, 30)),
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
    expect(find.text('No tienes compras con estos filtros.'), findsOneWidget);
    verify(() => repo.getPurchaseHistory(filtro: const FiltroCompras(estado: 'reembolsado'))).called(1);
  });

  Future<void> elegirFechas(WidgetTester tester, String desde, String hasta) async {
    await tester.tap(find.text('Todas las fechas'));
    await mktSettle(tester);
    expect(find.text('Fechas de compra'), findsOneWidget);
    // Se escriben las fechas en vez de tocarlas en el calendario
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await mktSettle(tester);
    final campos = find.byType(TextField);
    await tester.enterText(campos.at(0), desde);
    await tester.enterText(campos.at(1), hasta);
    await tester.tap(find.text('OK'));
    await mktSettle(tester);
  }

  testWidgets('las fechas piden al backend solo las compras de ese rango y se pueden quitar',
      (tester) async {
    await abrir(tester, ordenes);

    await elegirFechas(tester, '11/01/2026', '11/30/2026');

    expect(find.text('1 nov 2026 – 30 nov 2026'), findsOneWidget);
    expect(find.text('Orden #CANCELAD'), findsNothing); // 1 oct
    expect(find.text('Cóndor Andino y 1 más'), findsOneWidget); // 25 nov
    verify(() => repo.getPurchaseHistory(
        filtro: FiltroCompras(desde: DateTime(2026, 11), hasta: DateTime(2026, 11, 30)))).called(1);

    // Estado y fechas juntos
    await tester.tap(find.widgetWithText(ChoiceChip, 'Pendientes'));
    await mktSettle(tester);
    expect(find.text('Cóndor Andino y 1 más'), findsOneWidget);
    expect(find.text('Cóndor Andino'), findsNothing);

    await tester.tap(find.byTooltip('Quitar las fechas'));
    await mktSettle(tester);
    expect(find.text('Todas las fechas'), findsOneWidget);
    expect(find.byTooltip('Quitar las fechas'), findsNothing);
  });

  testWidgets('cerrar el selector sin elegir no cambia nada', (tester) async {
    await abrir(tester, ordenes);

    await tester.tap(find.text('Todas las fechas'));
    await mktSettle(tester);
    await tester.tap(find.byIcon(Icons.close));
    await mktSettle(tester);

    expect(find.text('Todas las fechas'), findsOneWidget);
    verify(() => repo.getPurchaseHistory(filtro: any(named: 'filtro'))).called(1);
  });

  testWidgets('el rango elegido vuelve a abrirse marcado', (tester) async {
    await abrir(tester, ordenes);
    await elegirFechas(tester, '09/01/2026', '10/31/2026');
    expect(find.text('1 sep 2026 – 31 oct 2026'), findsOneWidget);

    await tester.tap(find.text('1 sep 2026 – 31 oct 2026'));
    await mktSettle(tester);
    await tester.tap(find.byIcon(Icons.edit_outlined));
    await mktSettle(tester);
    expect(find.widgetWithText(TextField, '09/01/2026'), findsOneWidget);
  });

  testWidgets('solo desde o solo hasta se leen claro', (tester) async {
    for (final (filtro, texto) in [
      (FiltroCompras(desde: DateTime(2026, 3, 5)), 'Desde el 5 mar 2026'),
      (FiltroCompras(hasta: DateTime(2026, 12, 31)), 'Hasta el 31 dic 2026'),
    ]) {
      await mktPumpApp(tester, Scaffold(body: FechasDeCompra(filtro: filtro, onCambio: (_, __) {})));
      expect(find.text(texto), findsOneWidget);
    }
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
    when(() => repo.getPurchaseHistory(filtro: any(named: 'filtro'))).thenAnswer((_) async {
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

    verify(() => repo.getPurchaseHistory(filtro: any(named: 'filtro'))).called(2);
  });

  testWidgets('mientras carga muestra un indicador', (tester) async {
    when(() => repo.getPurchaseHistory(filtro: any(named: 'filtro'))).thenAnswer((_) async {
      await Future<void>.delayed(const Duration(seconds: 1));
      return const [];
    });
    await mktPumpApp(tester, const PurchaseHistoryScreen(),
        overrides: [marketplaceRepositoryProvider.overrideWithValue(repo)]);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(ChoiceChip), findsNothing);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('con un filtro puesto, los filtros siguen a la vista mientras carga',
      (tester) async {
    when(() => repo.getPurchaseHistory(filtro: any(named: 'filtro'))).thenAnswer((_) async {
      await Future<void>.delayed(const Duration(seconds: 1));
      return [ordenes[1]];
    });
    await mktPumpApp(tester, const PurchaseHistoryScreen(),
        overrides: [marketplaceRepositoryProvider.overrideWithValue(repo)]);
    await tester.pump(const Duration(seconds: 2));

    await tester.tap(find.widgetWithText(ChoiceChip, 'Pendientes'));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Pendientes'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('Cóndor Andino y 1 más'), findsOneWidget);
  });
}
