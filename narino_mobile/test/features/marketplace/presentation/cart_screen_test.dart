// Las pantallas se construyen sin `const` a propósito: así la línea del
// constructor queda ejecutada (cobertura) y no solo evaluada en compilación.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/features/marketplace/data/marketplace_repository.dart';
import 'package:narino_cultura/features/marketplace/domain/cart_item_model.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/cart_provider.dart';
import 'package:narino_cultura/features/marketplace/presentation/screens/cart_screen.dart';

import '../support/mkt_factories.dart';
import '../support/mkt_pump_app.dart';
import '../../../support/pautas_accesibilidad.dart';

class _MockRepo extends Mock implements MarketplaceRepository {}

void main() {
  late _MockRepo repo;

  setUp(() => repo = _MockRepo());

  Future<void> abrir(WidgetTester tester, List<CartItemModel> items,
      {bool oscuro = false}) async {
    when(() => repo.getCart()).thenAnswer((_) async => items);
    await mktPumpApp(
      tester,
      CartScreen(key: UniqueKey()),
      dark: oscuro,
      overrides: [marketplaceRepositoryProvider.overrideWithValue(repo)],
    );
  }

  testWidgets('mientras carga muestra un indicador', (tester) async {
    final gate = Completer<List<CartItemModel>>();
    when(() => repo.getCart()).thenAnswer((_) => gate.future);
    await mktPumpApp(tester, const CartScreen(),
        overrides: [marketplaceRepositoryProvider.overrideWithValue(repo)]);

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    gate.complete([mktCartItem()]);
    await mktSettle(tester);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  group('carrito vacío', () {
    testWidgets('invita a explorar la tienda y oculta la barra de pago',
        (tester) async {
      await abrir(tester, const []);

      expect(find.text('Tu carrito está vacío'), findsOneWidget);
      expect(find.text('Continuar al pago'), findsNothing);
      expect(find.byTooltip('Vaciar carrito'), findsNothing);

      await tester.tap(find.text('Explorar la tienda'));
      await mktSettle(tester);
      expect(find.text('ruta:/marketplace'), findsOneWidget);
    });
  });

  group('con obras', () {
    final dos = [
      mktCartItem(id: 'c1', obraId: 'o1', titulo: 'Cóndor Andino', precio: 320000),
      mktCartItem(
          id: 'c2',
          obraId: 'o2',
          titulo: 'Luna de Pasto',
          artista: '',
          precio: 180000),
    ];

    testWidgets('lista cada obra con su precio y suma el total',
        (tester) async {
      await abrir(tester, dos);

      expect(find.text('Cóndor Andino'), findsOneWidget);
      expect(find.text('Luna de Pasto'), findsOneWidget);
      expect(find.text('María Torres'), findsOneWidget);
      expect(find.text(r'$320.000'), findsOneWidget);
      expect(find.text('2 obras'), findsOneWidget);
      expect(find.text(r'$500.000'), findsOneWidget);
    });

    testWidgets('una sola obra dice "1 obra"', (tester) async {
      await abrir(tester, [mktCartItem()]);
      expect(find.text('1 obra'), findsOneWidget);
    });

    testWidgets('tocar una obra abre su ficha', (tester) async {
      await abrir(tester, dos);
      await tester.tap(find.text('Cóndor Andino'));
      await mktSettle(tester);
      expect(find.text('ruta:/artworks/o1'), findsOneWidget);
    });

    testWidgets('quitar una obra la saca y avisa', (tester) async {
      when(() => repo.removeFromCart('o1')).thenAnswer((_) async {});
      await abrir(tester, dos);

      await tester.tap(find.byTooltip('Quitar del carrito').first);
      await mktSettle(tester);

      verify(() => repo.removeFromCart('o1')).called(1);
      expect(find.text('Cóndor Andino'), findsNothing);
      expect(find.text('"Cóndor Andino" salió del carrito.'), findsOneWidget);
      expect(find.text('1 obra'), findsOneWidget);
    });

    testWidgets('si no se pudo quitar, avisa el motivo y deja la obra',
        (tester) async {
      when(() => repo.removeFromCart('o1')).thenThrow('Sin conexión');
      await abrir(tester, dos);

      await tester.tap(find.byTooltip('Quitar del carrito').first);
      await mktSettle(tester);

      expect(find.text('Sin conexión'), findsOneWidget);
      expect(find.text('Cóndor Andino'), findsOneWidget);
    });

    testWidgets('deslizar hacia abajo recarga el carrito', (tester) async {
      await abrir(tester, dos);

      await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
      await mktSettle(tester);
      await tester.pump(const Duration(seconds: 1));

      verify(() => repo.getCart()).called(2);
    });
  });

  group('vaciar carrito', () {
    testWidgets('cancelar el diálogo no borra nada', (tester) async {
      await abrir(tester, [mktCartItem()]);

      await tester.tap(find.byTooltip('Vaciar carrito'));
      await mktSettle(tester);
      expect(find.text('¿Vaciar el carrito?'), findsOneWidget);

      await tester.tap(find.text('Cancelar'));
      await mktSettle(tester);

      verifyNever(() => repo.clearCart());
      expect(find.text('Cóndor Andino'), findsOneWidget);
    });

    testWidgets('confirmar vacía el carrito y lo avisa', (tester) async {
      when(() => repo.clearCart()).thenAnswer((_) async {});
      await abrir(tester, [mktCartItem()]);

      await tester.tap(find.byTooltip('Vaciar carrito'));
      await mktSettle(tester);
      await tester.tap(find.text('Vaciar'));
      await mktSettle(tester);

      verify(() => repo.clearCart()).called(1);
      expect(find.text('Carrito vaciado.'), findsOneWidget);
      expect(find.text('Tu carrito está vacío'), findsOneWidget);
    });

    testWidgets('si falla, muestra el motivo', (tester) async {
      when(() => repo.clearCart()).thenThrow('No se pudo vaciar el carrito.');
      await abrir(tester, [mktCartItem()]);

      await tester.tap(find.byTooltip('Vaciar carrito'));
      await mktSettle(tester);
      await tester.tap(find.text('Vaciar'));
      await mktSettle(tester);

      expect(find.text('No se pudo vaciar el carrito.'), findsOneWidget);
      expect(find.text('Cóndor Andino'), findsOneWidget);
    });
  });

  group('obras que ya no están disponibles', () {
    testWidgets('una sola: avisa, no suma su precio y bloquea el pago',
        (tester) async {
      await abrir(tester, [
        mktCartItem(precio: 100000),
        mktCartItem(
            id: 'c2',
            obraId: 'o2',
            titulo: 'Vendida ya',
            precio: 900000,
            estadoObra: 'VENDIDA'),
      ]);

      expect(
          find.text('Una obra ya no está disponible. Quítala para continuar '
              'con el pago.'),
          findsOneWidget);
      expect(find.text('Ya no disponible'), findsOneWidget);
      // Solo cuenta la obra que sí se puede pagar.
      expect(find.text('1 obra'), findsOneWidget);
      expect(find.text(r'$100.000'), findsWidgets);
      expect(find.text(r'$900.000'), findsNothing);

      await tester.tap(find.text('Continuar al pago'));
      await mktSettle(tester);
      verifyNever(() => repo.createOrder());
    });

    testWidgets('varias: dice cuántas son', (tester) async {
      await abrir(tester, [
        mktCartItem(estadoObra: 'VENDIDA'),
        mktCartItem(id: 'c2', obraId: 'o2', estadoObra: 'EN_SUBASTA'),
      ]);
      expect(find.text('2 obras ya no están disponibles. Quítalas para '
          'continuar.'), findsOneWidget);
    });
  });

  group('continuar al pago', () {
    testWidgets('crea la orden y abre el checkout', (tester) async {
      when(() => repo.createOrder())
          .thenAnswer((_) async => mktOrder(id: 'orden-5'));
      await abrir(tester, [mktCartItem()]);

      await tester.tap(find.text('Continuar al pago'));
      await mktSettle(tester);

      verify(() => repo.createOrder()).called(1);
      expect(find.text('ruta:/marketplace/checkout?orderId=orden-5'),
          findsOneWidget);
    });

    testWidgets('si no se pudo crear la orden muestra el error y no navega',
        (tester) async {
      when(() => repo.createOrder()).thenThrow('Una obra ya no está disponible.');
      await abrir(tester, [mktCartItem()]);

      await tester.tap(find.text('Continuar al pago'));
      await mktSettle(tester);

      expect(find.text('Una obra ya no está disponible.'), findsOneWidget);
      expect(find.textContaining('ruta:'), findsNothing);
    });

    testWidgets('un segundo toque mientras se crea no duplica la orden',
        (tester) async {
      final gate = Completer<dynamic>();
      when(() => repo.createOrder()).thenAnswer((_) async {
        final o = mktOrder(id: 'una-sola');
        await gate.future;
        return o;
      });
      await abrir(tester, [mktCartItem()]);

      // Dos toques seguidos, antes de que se redibuje el botón.
      await tester.tap(find.text('Continuar al pago'));
      await tester.tap(find.text('Continuar al pago'));
      await tester.pump();
      // Mientras se crea, el botón muestra el indicador de carga.
      expect(find.text('Continuar al pago'), findsNothing);
      gate.complete(null);
      await mktSettle(tester);

      verify(() => repo.createOrder()).called(1);
    });
  });

  testWidgets('en tema oscuro también se ve', (tester) async {
    when(() => repo.getCart()).thenAnswer((_) async => [mktCartItem()]);
    await mktPumpApp(tester, const CartScreen(),
        dark: true,
        overrides: [marketplaceRepositoryProvider.overrideWithValue(repo)]);
    expect(find.text('Cóndor Andino'), findsOneWidget);
  });

  // RNF09 (a)
  testWidgets('cumple las pautas de accesibilidad en claro y oscuro', (tester) async {
    await expectPautasAccesibilidad(
        tester,
        (tema) => abrir(tester, [mktCartItem()],
            oscuro: tema.brightness == Brightness.dark));
  });
}
