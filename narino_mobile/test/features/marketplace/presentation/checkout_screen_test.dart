// Las pantallas se construyen sin `const` a propósito: así la línea del
// constructor queda ejecutada (cobertura) y no solo evaluada en compilación.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/features/marketplace/data/marketplace_repository.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/cart_provider.dart';
import 'package:narino_cultura/features/marketplace/presentation/screens/checkout_screen.dart';
import 'package:narino_cultura/features/marketplace/presentation/screens/checkout_screen/checkout_esperando.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';

import '../support/mkt_factories.dart';
import '../support/mkt_install_fake_url_launcher.dart';
import '../support/mkt_pump_app.dart';

class _MockRepo extends Mock implements MarketplaceRepository {}

const _wompi = 'https://checkout.wompi.co/p/?public-key=pub&reference=ref';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _MockRepo repo;
  late List<String> abiertas;

  setUp(() {
    repo = _MockRepo();
    abiertas = installMktFakeUrlLauncher();
    when(() => repo.getOrderDetail('o1')).thenAnswer((_) async => mktOrder());
    when(() => repo.initiatePayment('o1')).thenAnswer((_) async => _wompi);
  });

  Future<void> abrir(WidgetTester tester,
          {bool pushed = false,
          DateTime Function()? ahora,
          bool horizontal = false,
          bool esperandoPago = false}) =>
      mktPumpApp(
        tester,
        CheckoutScreen(
            orderId: 'o1',
            esperandoPago: esperandoPago,
            ahora: ahora ?? DateTime.now),
        pushed: pushed,
        // Un teléfono en horizontal: 800 × 360
        width: horizontal ? 800 : 430,
        height: horizontal ? 360 : 1400,
        overrides: [marketplaceRepositoryProvider.overrideWithValue(repo)],
      );

  Future<void> pagar(WidgetTester tester) async {
    await tester.tap(find.textContaining('Pagar \$'));
    await mktSettle(tester);
  }

  group('resumen de la orden', () {
    testWidgets('muestra código, obras, total y el aviso de pago seguro',
        (tester) async {
      await abrir(tester);

      expect(find.text('Pagar'), findsOneWidget); // título de la barra
      expect(find.text('Resumen del pedido'), findsOneWidget);
      expect(find.text('#0A1B2C3D'), findsOneWidget);
      expect(find.text('Cóndor Andino'), findsOneWidget);
      expect(find.text('Luna de Pasto'), findsOneWidget);
      expect(find.text('María Torres'), findsOneWidget);
      expect(find.text(r'$640.000'), findsOneWidget);
      expect(find.text(r'Pagar $640.000'), findsOneWidget);
      expect(find.textContaining('Pago seguro con Wompi'), findsOneWidget);
      expect(find.text('Esperando la confirmación del pago…'), findsNothing);
    });

    testWidgets('mientras carga no hay botón de pago', (tester) async {
      final gate = Completer<dynamic>();
      when(() => repo.getOrderDetail('o1')).thenAnswer((_) async {
        await gate.future;
        return mktOrder();
      });
      await abrir(tester);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.textContaining('Pagar \$'), findsNothing);

      gate.complete(null);
      await mktSettle(tester);
      expect(find.textContaining('Pagar \$'), findsOneWidget);
    });

    testWidgets('una orden sin obras no se puede pagar', (tester) async {
      when(() => repo.getOrderDetail('o1'))
          .thenAnswer((_) async => mktOrder(items: const [], total: 0));
      await abrir(tester);

      expect(find.text('Esta orden no tiene obras.'), findsOneWidget);
      await tester.tap(find.textContaining('Pagar \$'));
      await mktSettle(tester);
      verifyNever(() => repo.initiatePayment(any()));
    });

    testWidgets('error de carga: motivo y Reintentar', (tester) async {
      var n = 0;
      when(() => repo.getOrderDetail('o1')).thenAnswer((_) async {
        if (++n == 1) throw 'Elemento no encontrado.';
        return mktOrder();
      });
      await abrir(tester);

      expect(find.text('No pudimos cargar la orden'), findsOneWidget);
      expect(find.text('Elemento no encontrado.'), findsOneWidget);

      await tester.tap(find.text('Reintentar'));
      await mktSettle(tester);

      expect(find.text('Resumen del pedido'), findsOneWidget);
    });
  });

  group('MO-EXP-03: teléfono en horizontal', () {
    testWidgets(
        'el total se ve completo y el botón de pagar va al final del contenido, no fijo encima',
        (tester) async {
      final gate = Completer<dynamic>();
      when(() => repo.getOrderDetail('o1')).thenAnswer((_) async {
        await gate.future;
        return mktOrder();
      });
      await abrir(tester, horizontal: true);
      // Mientras carga tampoco hay botón
      expect(find.textContaining('Pagar \$'), findsNothing);
      gate.complete(null);
      await mktSettle(tester);

      expect(find.byType(NcGlassBottomBar), findsNothing);
      final alto = tester.view.physicalSize.height / tester.view.devicePixelRatio;
      final total = tester.getRect(find.text(r'$640.000'));
      expect(total.bottom, lessThanOrEqualTo(alto),
          reason: 'El total del resumen debe verse sin que nada lo tape');

      // El botón está al final de la lista: se llega desplazando
      final boton = find.text(r'Pagar $640.000');
      await tester.scrollUntilVisible(boton, 100,
          scrollable: find.byType(Scrollable).first);
      expect(find.descendant(of: find.byType(ListView), matching: boton),
          findsOneWidget);
      await pagar(tester);
      verify(() => repo.initiatePayment('o1')).called(1);
      // Esperando a Wompi, el botón para volver a abrirlo también va en la lista
      final volver = find.text('Volver a abrir Wompi');
      await tester.scrollUntilVisible(volver, 100,
          scrollable: find.byType(Scrollable).first);
      expect(find.descendant(of: find.byType(ListView), matching: volver),
          findsOneWidget);
      expect(find.byType(NcGlassBottomBar), findsNothing);
    });

    testWidgets('en vertical el botón sigue fijo abajo', (tester) async {
      await abrir(tester);
      expect(
          find.descendant(
              of: find.byType(NcGlassBottomBar),
              matching: find.text(r'Pagar $640.000')),
          findsOneWidget);
    });
  });

  group('pagar', () {
    testWidgets('inicia el pago, abre Wompi y queda esperando la confirmación',
        (tester) async {
      await abrir(tester);

      await pagar(tester);

      verify(() => repo.initiatePayment('o1')).called(1);
      expect(abiertas, [_wompi]);
      expect(find.text('Esperando la confirmación del pago…'), findsOneWidget);
      expect(find.text('Volver a abrir Wompi'), findsOneWidget);
      expect(find.textContaining('Pagar \$'), findsNothing);
    });

    testWidgets('"Volver a abrir Wompi" abre otra vez la misma página',
        (tester) async {
      await abrir(tester);
      await pagar(tester);

      await tester.tap(find.text('Volver a abrir Wompi'));
      await mktSettle(tester);

      expect(abiertas, [_wompi, _wompi]);
    });

    testWidgets('si no se puede iniciar el pago avisa y no abre nada',
        (tester) async {
      when(() => repo.initiatePayment('o1')).thenThrow('Pago no disponible.');
      await abrir(tester);

      await pagar(tester);

      expect(find.text('Pago no disponible.'), findsOneWidget);
      expect(abiertas, isEmpty);
      expect(find.text('Esperando la confirmación del pago…'), findsNothing);
    });

    testWidgets('si el teléfono no puede abrir la página lo avisa',
        (tester) async {
      abiertas = installMktFakeUrlLauncher(abre: false);
      await abrir(tester);

      await pagar(tester);

      expect(find.text('No se pudo abrir la página de pago.'), findsOneWidget);
      // Igual espera: la persona puede pagar desde otro lugar.
      expect(find.text('Volver a abrir Wompi'), findsOneWidget);
    });

    testWidgets('una URL inválida no intenta abrir nada pero sigue esperando',
        (tester) async {
      when(() => repo.initiatePayment('o1')).thenAnswer((_) async => 'http://[');
      await abrir(tester);

      await pagar(tester);

      expect(abiertas, isEmpty);
      expect(find.text('Esperando la confirmación del pago…'), findsOneWidget);
    });

    testWidgets('un segundo toque mientras se inicia no duplica el pago',
        (tester) async {
      final gate = Completer<void>();
      when(() => repo.initiatePayment('o1')).thenAnswer((_) async {
        await gate.future;
        return _wompi;
      });
      await abrir(tester);

      await tester.tap(find.textContaining('Pagar \$'));
      await tester.tap(find.textContaining('Pagar \$'));
      gate.complete();
      await mktSettle(tester);

      verify(() => repo.initiatePayment('o1')).called(1);
    });
  });

  group('de vuelta desde Wompi (App Link)', () {
    testWidgets('espera la confirmación sin ofrecer pagar otra vez y muestra el resultado',
        (tester) async {
      when(() => repo.getPaymentStatus('o1')).thenAnswer((_) async => 'pendiente');
      await abrir(tester, esperandoPago: true);

      expect(find.byType(CheckoutEsperando), findsOneWidget);
      expect(find.textContaining('Pagar \$'), findsNothing);
      // No hay una página de Wompi que reabrir
      expect(find.text('Volver a abrir Wompi'), findsNothing);
      verifyNever(() => repo.initiatePayment(any()));

      when(() => repo.getPaymentStatus('o1')).thenAnswer((_) async => 'fallido');
      await tester.pump(const Duration(seconds: 5));
      await mktSettle(tester);
      expect(find.text('ruta:/marketplace/payment-result?orderId=o1&success=false'),
          findsOneWidget);
      expect(abiertas, isEmpty);
    });
  });

  group('sondeo de la confirmación', () {
    testWidgets('pago completado: pasa a la pantalla de resultado exitoso',
        (tester) async {
      when(() => repo.getPaymentStatus('o1')).thenAnswer((_) async => 'completado');
      await abrir(tester);
      await pagar(tester);

      await tester.pump(const Duration(seconds: 5));
      await mktSettle(tester);

      expect(find.text('ruta:/marketplace/payment-result?orderId=o1&success=true'),
          findsOneWidget);
    });

    for (final estado in ['fallido', 'reembolsado']) {
      testWidgets('pago $estado: resultado no exitoso', (tester) async {
        when(() => repo.getPaymentStatus('o1')).thenAnswer((_) async => estado);
        await abrir(tester);
        await pagar(tester);

        await tester.pump(const Duration(seconds: 5));
        await mktSettle(tester);

        expect(
            find.text(
                'ruta:/marketplace/payment-result?orderId=o1&success=false'),
            findsOneWidget);
      });
    }

    testWidgets('#511: en una subasta el resultado lleva el plazo de la orden',
        (tester) async {
      when(() => repo.getOrderDetail('o1')).thenAnswer((_) async =>
          mktOrder(subasta: true, pagarAntesDe: DateTime.utc(2026, 12, 4, 15)));
      when(() => repo.getPaymentStatus('o1')).thenAnswer((_) async => 'fallido');
      await abrir(tester);
      await pagar(tester);

      await tester.pump(const Duration(seconds: 5));
      await mktSettle(tester);

      expect(
          find.text('ruta:/marketplace/payment-result?orderId=o1&success=false'
              '&antes=2026-12-04T15%3A00%3A00.000Z'),
          findsOneWidget);
    });

    testWidgets('#511: una orden normal con plazo no lo pasa', (tester) async {
      when(() => repo.getOrderDetail('o1')).thenAnswer(
          (_) async => mktOrder(pagarAntesDe: DateTime.utc(2026, 12, 4, 15)));
      when(() => repo.getPaymentStatus('o1')).thenAnswer((_) async => 'fallido');
      await abrir(tester);
      await pagar(tester);

      await tester.pump(const Duration(seconds: 5));
      await mktSettle(tester);

      expect(find.text('ruta:/marketplace/payment-result?orderId=o1&success=false'),
          findsOneWidget);
    });

    testWidgets('mientras siga pendiente sigue esperando y consultando',
        (tester) async {
      when(() => repo.getPaymentStatus('o1')).thenAnswer((_) async => 'pendiente');
      await abrir(tester);
      await pagar(tester);

      await tester.pump(const Duration(seconds: 5));
      await tester.pump(const Duration(seconds: 5));

      verify(() => repo.getPaymentStatus('o1')).called(2);
      expect(find.text('Esperando la confirmación del pago…'), findsOneWidget);
      expect(find.textContaining('ruta:'), findsNothing);

      // Al salir de la pantalla se corta el sondeo.
      clearInteractions(repo);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));
      verifyNever(() => repo.getPaymentStatus(any()));
    });

    testWidgets('pasados 10 minutos deja de esperar y lo explica',
        (tester) async {
      when(() => repo.getPaymentStatus('o1')).thenAnswer((_) async => 'pendiente');
      final inicio = DateTime(2026, 11, 28, 10);
      var ahora = inicio;
      await abrir(tester, ahora: () => ahora);
      await pagar(tester);
      expect(find.text('Esperando la confirmación del pago…'), findsOneWidget);

      ahora = inicio.add(const Duration(minutes: 11));
      await tester.pump(const Duration(seconds: 5));
      await mktSettle(tester);

      expect(find.text('Esperando la confirmación del pago…'), findsNothing);
      expect(find.textContaining('Aún no recibimos la confirmación'),
          findsOneWidget);
      // Vuelve el botón de pagar.
      expect(find.textContaining('Pagar \$'), findsOneWidget);
    });

    testWidgets('una respuesta que llega con la pantalla ya cerrada se ignora',
        (tester) async {
      final gate = Completer<String>();
      when(() => repo.getPaymentStatus('o1')).thenAnswer((_) => gate.future);
      await abrir(tester);
      await pagar(tester);
      await tester.pump(const Duration(seconds: 5)); // consulta en vuelo

      await tester.pumpWidget(const SizedBox()); // se cierra la pantalla
      gate.complete('completado');
      await tester.pump();

      expect(find.textContaining('ruta:'), findsNothing);
    });
  });
}
