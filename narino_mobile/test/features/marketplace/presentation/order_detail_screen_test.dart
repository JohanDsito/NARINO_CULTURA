// Las pantallas se construyen sin `const` a propósito: así la línea del
// constructor queda ejecutada (cobertura) y no solo evaluada en compilación.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/core/utils/glosario.dart';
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
    expect(find.text('Pagado'), findsOneWidget);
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

    expect(find.text('Pendiente'), findsOneWidget);
    await tester.tap(find.text('Completar pago'));
    await mktSettle(tester);

    expect(find.text('ruta:/marketplace/checkout?orderId=o1'), findsOneWidget);
  });

  testWidgets('V-0037: sin la entrega elegida, el pago empieza por elegirla', (tester) async {
    when(() => repo.getOrderDetail('o1')).thenAnswer((_) async => mktOrder(envios: []));
    await abrir(tester);

    expect(find.text('Entrega'), findsNothing);
    await tester.tap(find.text(TextosEntrega.eligeComoRecibir));
    await mktSettle(tester);

    expect(find.text('ruta:/marketplace/checkout?orderId=o1'), findsOneWidget);
  });

  testWidgets('V-0037: muestra la entrega de cada artista', (tester) async {
    when(() => repo.getOrderDetail('o1')).thenAnswer((_) async => mktOrder(envios: [
          mktEnvio(),
          mktEnvio(id: 's2', metodo: 'ENVIO', costo: 1200000, estado: 'ENVIADO'),
        ]));
    await abrir(tester);

    expect(find.text('Entrega'), findsOneWidget);
    expect(find.text('Por despachar'), findsOneWidget);
    expect(find.text('Enviado'), findsOneWidget);
  });

  testWidgets('V-0037 (I): una compra de prueba del piloto solo dice que no se entrega nada', (tester) async {
    when(() => repo.getOrderDetail('o1')).thenAnswer((_) async => mktOrder(estado: 'pagado', dePrueba: true));
    await abrir(tester);

    expect(find.text('Entrega'), findsOneWidget);
    expect(find.text('Obra de prueba del piloto: no se entrega nada.'), findsOneWidget);
    expect(find.text('María Torres'), findsWidgets);
    expect(find.text('Por despachar'), findsNothing);
    expect(find.textContaining('Recoger en persona'), findsNothing);
    expect(find.text('Recibí mi obra'), findsNothing);
    expect(find.text('Tengo un problema'), findsNothing);
  });

  testWidgets('#511: una orden pendiente con plazo dice hasta cuándo pagar; cancelada, no',
      (tester) async {
    final plazo = DateTime(2026, 12, 4, 9, 5);
    when(() => repo.getOrderDetail('o1')).thenAnswer(
        (_) async => mktOrder(subasta: true, pagarAntesDe: plazo));
    await abrir(tester);
    expect(find.text('Paga antes del 4 dic 2026, 09:05.'), findsOneWidget);
  });

  testWidgets('#511: la orden rechazada (cancelada) ya no muestra el plazo',
      (tester) async {
    when(() => repo.getOrderDetail('o1')).thenAnswer((_) async => mktOrder(
        estado: 'fallido', subasta: true, pagarAntesDe: DateTime(2026, 12, 4)));
    await abrir(tester);
    expect(find.textContaining('Paga antes del'), findsNothing);
  });

  for (final c in {
    'fallido': 'Cancelado',
    'reembolsado': 'Reembolsado',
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

    expect(find.text('Pagado'), findsOneWidget);
  });

  group('#508: oferta al segundo postor', () {
    testWidgets('una orden normal no la menciona ni ofrece rechazarla', (tester) async {
      when(() => repo.getOrderDetail('o1')).thenAnswer((_) async => mktOrder());
      await abrir(tester);
      expect(find.text(Glosario.ofertaPorTuPuja), findsNothing);
      expect(find.text(Glosario.noMeInteresa), findsNothing);
    });

    testWidgets('ya pagada o cancelada, deja de mostrarse como oferta', (tester) async {
      when(() => repo.getOrderDetail('o1'))
          .thenAnswer((_) async => mktOrder(estado: 'fallido', segundaOferta: true));
      await abrir(tester);
      expect(find.text('Cancelado'), findsOneWidget);
      expect(find.text(Glosario.ofertaPorTuPuja), findsNothing);
      expect(find.text(Glosario.noMeInteresa), findsNothing);
    });

    testWidgets('pendiente: insignia, «Completar pago» y «No me interesa»; cancelar no rechaza',
        (tester) async {
      when(() => repo.getOrderDetail('o1'))
          .thenAnswer((_) async => mktOrder(segundaOferta: true));
      await abrir(tester);

      expect(find.text(Glosario.ofertaPorTuPuja), findsOneWidget);
      expect(find.text('Completar pago'), findsOneWidget);
      await tester.tap(find.text(Glosario.noMeInteresa));
      await mktSettle(tester);
      expect(find.text(Glosario.rechazarOfertaTitulo), findsOneWidget);
      expect(find.text(Glosario.rechazarOfertaTexto), findsOneWidget);

      await tester.tap(find.text('Cancelar'));
      await mktSettle(tester);
      verifyNever(() => repo.declineOffer(any()));
    });

    testWidgets('confirmar rechaza la oferta, avisa y recarga la orden', (tester) async {
      var cancelada = false;
      when(() => repo.getOrderDetail('o1')).thenAnswer((_) async =>
          mktOrder(estado: cancelada ? 'fallido' : 'pendiente', segundaOferta: true));
      when(() => repo.declineOffer('o1')).thenAnswer((_) async => cancelada = true);
      await abrir(tester);

      await tester.tap(find.text(Glosario.noMeInteresa));
      await mktSettle(tester);
      await tester.tap(find.widgetWithText(FilledButton, Glosario.noMeInteresa));
      await mktSettle(tester);

      verify(() => repo.declineOffer('o1')).called(1);
      expect(find.text(Glosario.ofertaRechazada), findsOneWidget);
      expect(find.text('Cancelado'), findsOneWidget);
      expect(find.text(Glosario.noMeInteresa), findsNothing);
    });

    testWidgets('si el servidor no deja rechazarla, muestra su mensaje y se puede reintentar',
        (tester) async {
      when(() => repo.getOrderDetail('o1'))
          .thenAnswer((_) async => mktOrder(segundaOferta: true));
      when(() => repo.declineOffer('o1')).thenThrow('Esta oferta ya no está vigente.');
      await abrir(tester);

      await tester.tap(find.text(Glosario.noMeInteresa));
      await mktSettle(tester);
      await tester.tap(find.widgetWithText(FilledButton, Glosario.noMeInteresa));
      await mktSettle(tester);

      expect(find.text('Esta oferta ya no está vigente.'), findsOneWidget);
      await tester.tap(find.text(Glosario.noMeInteresa));
      await mktSettle(tester);
      expect(find.text(Glosario.rechazarOfertaTitulo), findsOneWidget);
    });

    testWidgets('si sale de la pantalla mientras se rechaza, el aviso del error igual llega',
        (tester) async {
      final respuesta = Completer<void>();
      when(() => repo.getOrderDetail('o1'))
          .thenAnswer((_) async => mktOrder(segundaOferta: true));
      when(() => repo.declineOffer('o1')).thenAnswer((_) => respuesta.future);
      await mktPumpApp(tester, const OrderDetailScreen(orderId: 'o1'),
          pushed: true, overrides: [marketplaceRepositoryProvider.overrideWithValue(repo)]);

      await tester.tap(find.text(Glosario.noMeInteresa));
      await mktSettle(tester);
      await tester.tap(find.widgetWithText(FilledButton, Glosario.noMeInteresa));
      await tester.pump();
      GoRouter.of(tester.element(find.byType(OrderDetailScreen))).pop();
      await mktSettle(tester);
      respuesta.completeError('Sin conexión');
      await mktSettle(tester);

      expect(tester.takeException(), isNull);
      expect(find.text('inicio'), findsOneWidget);
      expect(find.text('Sin conexión'), findsOneWidget);
    });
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
