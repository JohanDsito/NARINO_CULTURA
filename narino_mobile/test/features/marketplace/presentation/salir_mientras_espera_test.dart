import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/features/marketplace/data/marketplace_repository.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/cart_provider.dart';
import 'package:narino_cultura/features/marketplace/presentation/screens/cart_screen.dart';
import 'package:narino_cultura/features/marketplace/presentation/screens/checkout_screen.dart';

import '../support/mkt_factories.dart';
import '../support/mkt_install_fake_url_launcher.dart';
import '../support/mkt_pump_app.dart';

class _MockRepo extends Mock implements MarketplaceRepository {}

/// Sale de la pantalla (vuelve atrás) sin destruir los providers de la app.
Future<void> _salir(WidgetTester tester, Type pantalla) async {
  GoRouter.of(tester.element(find.byType(pantalla))).pop();
  await tester.pump();
  await tester.pump(const Duration(seconds: 1));
  expect(find.byType(pantalla), findsNothing);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _MockRepo repo;

  setUp(() {
    repo = _MockRepo();
    installMktFakeUrlLauncher();
    when(() => repo.getCart()).thenAnswer((_) async => [mktCartItem()]);
  });

  Future<void> abrirCarrito(WidgetTester tester) => mktPumpApp(
        tester,
        CartScreen(key: UniqueKey()),
        pushed: true,
        overrides: [marketplaceRepositoryProvider.overrideWithValue(repo)],
      );

  group('carrito: salir de la pantalla mientras se espera al servidor', () {
    testWidgets('al vaciar', (tester) async {
      final gate = Completer<void>();
      when(() => repo.clearCart()).thenAnswer((_) => gate.future);
      await abrirCarrito(tester);
      await tester.tap(find.byTooltip('Vaciar carrito'));
      await mktSettle(tester);
      await tester.tap(find.text('Vaciar'));
      await mktSettle(tester);

      await _salir(tester, CartScreen);
      gate.complete();
      await mktSettle(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('Carrito vaciado.'), findsNothing);
    });

    testWidgets('al quitar una obra', (tester) async {
      final gate = Completer<void>();
      when(() => repo.removeFromCart('o1')).thenAnswer((_) => gate.future);
      await abrirCarrito(tester);
      await tester.tap(find.byTooltip('Quitar del carrito').first);
      await tester.pump();

      await _salir(tester, CartScreen);
      gate.complete();
      await mktSettle(tester);

      expect(tester.takeException(), isNull);
    });

    testWidgets('al crear la orden', (tester) async {
      final gate = Completer<void>();
      when(() => repo.createOrder()).thenAnswer((_) async {
        await gate.future;
        return mktOrder(id: 'orden-9');
      });
      await abrirCarrito(tester);
      await tester.tap(find.text('Continuar al pago'));
      await tester.pump();

      await _salir(tester, CartScreen);
      gate.complete();
      await mktSettle(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('ruta:/marketplace/checkout?orderId=orden-9'),
          findsNothing);
    });
  });

  testWidgets('checkout: salir mientras se inicia el pago no abre Wompi',
      (tester) async {
    final abiertas = installMktFakeUrlLauncher();
    final gate = Completer<String>();
    when(() => repo.getOrderDetail('o1')).thenAnswer((_) async => mktOrder());
    when(() => repo.initiatePayment('o1')).thenAnswer((_) => gate.future);
    await mktPumpApp(
      tester,
      CheckoutScreen(orderId: 'o1', key: UniqueKey()),
      pushed: true,
      overrides: [marketplaceRepositoryProvider.overrideWithValue(repo)],
    );
    await tester.tap(find.textContaining('Pagar \$'));
    await tester.pump();

    await _salir(tester, CheckoutScreen);
    gate.complete('https://checkout.wompi.co/p/?public-key=pub');
    await mktSettle(tester);

    expect(tester.takeException(), isNull);
    expect(abiertas, isEmpty);
  });
}
