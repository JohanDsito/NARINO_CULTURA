// Las pantallas se construyen sin `const` a propósito: así la línea del
// constructor queda ejecutada (cobertura) y no solo evaluada en compilación.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/marketplace/presentation/screens/payment_result_screen.dart';

import '../support/mkt_pump_app.dart';

void main() {
  const orden = '0a1b2c3d-1111-2222-3333-444455556666';

  group('pago exitoso', () {
    testWidgets('celebra, nombra la orden y ofrece ver compras o seguir',
        (tester) async {
      await mktPumpApp(
          tester, const PaymentResultScreen(orderId: orden, success: true));

      expect(find.text('¡Pago confirmado!'), findsOneWidget);
      expect(find.textContaining('Tu orden #0A1B2C3D quedó pagada'),
          findsOneWidget);
      expect(find.byIcon(Icons.celebration_outlined), findsOneWidget);
      expect(find.text('Intentar de nuevo'), findsNothing);
    });

    testWidgets('"Ver mis compras" lleva al historial', (tester) async {
      await mktPumpApp(
          tester, const PaymentResultScreen(orderId: orden, success: true));

      await tester.tap(find.text('Ver mis compras'));
      await mktSettle(tester);

      expect(find.text('ruta:/marketplace/purchases'), findsOneWidget);
    });

    testWidgets('"Seguir explorando" vuelve a la tienda', (tester) async {
      await mktPumpApp(
          tester, const PaymentResultScreen(orderId: orden, success: true));

      await tester.tap(find.text('Seguir explorando'));
      await mktSettle(tester);

      expect(find.text('ruta:/marketplace'), findsOneWidget);
    });
  });

  group('pago fallido', () {
    testWidgets('explica que no hubo cobro y ofrece reintentar',
        (tester) async {
      await mktPumpApp(
          tester, const PaymentResultScreen(orderId: orden, success: false),
          dark: true);

      expect(find.text('El pago no se completó'), findsOneWidget);
      expect(find.textContaining('No se hizo ningún cobro'), findsOneWidget);
      expect(find.textContaining('#0A1B2C3D'), findsOneWidget);
      expect(find.byIcon(Icons.error_outline_rounded), findsOneWidget);
      expect(find.text('Ver mis compras'), findsNothing);
    });

    testWidgets('"Intentar de nuevo" lleva al carrito, donde volvieron las obras',
        (tester) async {
      await mktPumpApp(
          tester, const PaymentResultScreen(orderId: 'o1', success: false));
      expect(find.textContaining('volvieron a tu carrito'), findsOneWidget);

      await tester.tap(find.text('Intentar de nuevo'));
      await mktSettle(tester);

      // La orden quedó cancelada: pagar otra vez abre una orden nueva desde el carrito
      expect(find.text('ruta:/marketplace/cart'), findsOneWidget);
    });

    testWidgets(
        '#511: subasta rechazada antes del plazo: la obra sigue reservada y se reintenta desde «Mis compras»',
        (tester) async {
      await mktPumpApp(
          tester,
          PaymentResultScreen(
              orderId: 'o1',
              success: false,
              pagarAntesDe: DateTime(2026, 12, 4, 9, 5),
              ahora: () => DateTime(2026, 12, 3, 10)));
      expect(find.textContaining('La obra sigue reservada para ti'),
          findsOneWidget);
      expect(find.textContaining('antes del 4 dic 2026, 09:05'), findsOneWidget);
      expect(find.textContaining('carrito'), findsNothing);

      await tester.tap(find.text('Intentar de nuevo'));
      await mktSettle(tester);
      expect(find.text('ruta:/marketplace/purchases'), findsOneWidget);
    });

    testWidgets('#511: subasta rechazada después del plazo: lo dice y lleva a sus compras',
        (tester) async {
      await mktPumpApp(
          tester,
          PaymentResultScreen(
              orderId: 'o1',
              success: false,
              pagarAntesDe: DateTime(2026, 12, 4, 9, 5),
              ahora: () => DateTime(2026, 12, 4, 9, 5)));
      expect(find.textContaining('ya venció'), findsOneWidget);
      expect(find.text('Intentar de nuevo'), findsNothing);

      await tester.tap(find.text('Volver a la tienda'));
      await mktSettle(tester);
      expect(find.text('ruta:/marketplace'), findsOneWidget);
    });

    testWidgets('#511: por defecto la hora es la del reloj', (tester) async {
      await mktPumpApp(
          tester,
          PaymentResultScreen(
              orderId: 'o1',
              success: false,
              pagarAntesDe: DateTime.now().add(const Duration(days: 1))));
      await tester.tap(find.text('Intentar de nuevo'));
      await mktSettle(tester);
      expect(find.text('ruta:/marketplace/purchases'), findsOneWidget);
    });

    testWidgets('"Volver a la tienda" regresa a la tienda', (tester) async {
      await mktPumpApp(
          tester, const PaymentResultScreen(orderId: 'o1', success: false));

      await tester.tap(find.text('Volver a la tienda'));
      await mktSettle(tester);

      expect(find.text('ruta:/marketplace'), findsOneWidget);
    });
  });
}
