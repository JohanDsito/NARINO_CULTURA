// Las pantallas se construyen sin `const` a propósito: así la línea del constructor queda ejecutada (cobertura).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/marketplace/data/marketplace_repository.dart';
import 'package:narino_cultura/features/marketplace/domain/order_model.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/cart_provider.dart';
import 'package:narino_cultura/features/marketplace/presentation/screens/checkout_screen.dart';
import 'package:narino_cultura/features/shipping/data/shipping_repository.dart';
import 'package:narino_cultura/features/shipping/domain/cotizacion_model.dart';
import 'package:narino_cultura/features/shipping/domain/direccion_model.dart';
import 'package:narino_cultura/features/shipping/presentation/screens/entrega_screen.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';

import '../marketplace/support/mkt_factories.dart';
import 'shipping_data_test.dart' show direccionJson, grupoJson;
import 'support/repo_falso.dart';

/// La tienda: crea la orden (o falla, o espera) y devuelve la orden por pagar.
class _Tienda extends MarketplaceRepository {
  Object? errorCrear;
  Completer<void>? puerta;
  final pedidos = <Map<String, dynamic>>[];
  OrderModel orden = mktOrder(envios: []);

  @override
  Future<OrderModel> createOrder(Map<String, dynamic> entrega) async {
    pedidos.add(entrega);
    if (puerta != null) await puerta!.future;
    if (errorCrear != null) throw errorCrear!;
    return OrderModel.fromJson(const {'id': 'o9'});
  }

  @override
  Future<OrderModel> getOrderDetail(String id) async => orden;
}

void main() {
  late RepoFalso repo;
  late _Tienda tienda;
  setUp(() {
    repo = RepoFalso();
    tienda = _Tienda();
  });

  List<Override> overrides() => [...conRepo(repo), marketplaceRepositoryProvider.overrideWithValue(tienda)];
  NcPrimaryButton boton(WidgetTester tester) => tester.widget<NcPrimaryButton>(find.byType(NcPrimaryButton));

  group('Entrega del carrito', () {
    Future<dynamic> abrir(WidgetTester tester, {DireccionModel? nueva}) =>
        montar(tester, EntregaScreen(key: UniqueKey()), overrides: overrides(), nueva: nueva);

    testWidgets('cotiza con la principal; con la entrega elegida crea la orden con el total que vio', (tester) async {
      await abrir(tester);
      expect(repo.cotizadas, ['d1']);
      expect(find.text('Calle 18 # 25-30, Centro · Pasto, Nariño'), findsOneWidget);
      expect(find.text('Ana'), findsOneWidget);
      expect(find.text('Volcán · despacha en hasta 3 días hábiles'), findsOneWidget);
      expect(find.text('\$12.000 · Mismo municipio del artista'), findsOneWidget);
      expect(find.text('Gratis'), findsOneWidget);
      expect(find.text('Elige cómo recibir las obras de cada artista.'), findsOneWidget);
      expect(find.text('Continuar al pago'), findsOneWidget);
      expect(boton(tester).onPressed, isNull);

      await tester.tap(find.text('Envío por transportadora'));
      await asentar(tester);
      expect(find.text('\$100.000'), findsOneWidget);
      expect(find.text('\$12.000'), findsOneWidget);
      expect(find.text('\$112.000'), findsOneWidget);
      await tester.tap(find.text('Pagar \$112.000'));
      await asentar(tester);
      expect(tienda.pedidos.single, {
        'address_id': 'd1',
        'deliveries': [
          {'artist_id': 'ar1', 'method': 'ENVIO'},
        ],
        'expected_total': '112000.00',
      });
      expect(find.text('ruta:/marketplace/checkout?orderId=o9'), findsOneWidget);
    });

    testWidgets('si todo se recoge, no manda dirección y el envío es gratis', (tester) async {
      await abrir(tester);
      await tester.tap(find.text('Recoger en persona'));
      await asentar(tester);
      expect(find.text('Gratis'), findsNWidgets(2));
      await tester.tap(find.text('Pagar \$100.000'));
      await asentar(tester);
      expect(tienda.pedidos.single['address_id'], isNull);
    });

    testWidgets('si todo es de prueba del piloto no pide dirección: se recoge en el punto de prueba', (tester) async {
      repo.cotizacion = CotizacionModel.fromJson({
        'groups': [grupoJson(prueba: true, envio: false)],
      });
      await abrir(tester);
      expect(find.text('¿A dónde te la enviamos?'), findsNothing);
      expect(find.text('Agregar dirección'), findsNothing);
      // Ni plazo ni dónde recogerla: la obra de prueba no se entrega
      expect(find.text('Obra de prueba del piloto: no se entrega nada.'), findsOneWidget);
      expect(find.text('Volcán'), findsOneWidget);
      await tester.tap(find.text('Pagar \$100.000'));
      await asentar(tester);
      expect(tienda.pedidos.single['address_id'], isNull);
    });

    testWidgets('si el total cambió lo dice y vuelve a cotizar; otro error muestra su mensaje', (tester) async {
      tienda.errorCrear = const TotalCambiado(11500000);
      await abrir(tester);
      await tester.tap(find.text('Envío por transportadora'));
      await asentar(tester);
      await tester.tap(find.text('Pagar \$112.000'));
      await asentar(tester);
      expect(find.text('El total cambió a \$115.000. Revísalo y vuelve a pagar.'), findsOneWidget);
      expect(repo.cotizadas, ['d1', 'd1']);

      tienda.errorCrear = 'La obra «Volcán» ya no está disponible.';
      await tester.tap(find.text('Envío por transportadora'));
      await asentar(tester);
      await tester.tap(find.text('Pagar \$112.000'));
      await asentar(tester);
      expect(find.text('La obra «Volcán» ya no está disponible.'), findsOneWidget);
      expect(find.text('Pagar \$112.000'), findsOneWidget);
    });

    testWidgets('sin direcciones cotiza sin ninguna y la que agrega pasa a ser la del envío', (tester) async {
      repo.direcciones = [];
      repo.cotizacion = CotizacionModel.fromJson({
        'groups': [grupoJson(envio: false)],
      });
      await abrir(tester, nueva: DireccionModel.fromJson({...direccionJson, 'id': 'd9'}));
      expect(repo.cotizadas, [null]);
      expect(find.text('Para recibirla por transportadora, agrega una dirección.'), findsOneWidget);
      expect(find.text('Elige una dirección para ver el envío.'), findsOneWidget);
      // Solo se puede recoger: queda elegido solo
      expect(find.text('Pagar \$100.000'), findsOneWidget);
      await tester.tap(find.text('Agregar dirección'));
      await asentar(tester);
      expect(find.text('formulario:nueva'), findsOneWidget);
      await tester.tap(find.text('Volver con la dirección'));
      await asentar(tester);
      expect(repo.cotizadas, [null, 'd9']);
    });

    testWidgets('volver del formulario sin guardar no cambia nada', (tester) async {
      await abrir(tester);
      await tester.tap(find.text('Agregar dirección'));
      await asentar(tester);
      await tester.tap(find.text('Volver con la dirección'));
      await asentar(tester);
      expect(repo.cotizadas, ['d1']);
    });

    testWidgets('cambiar de dirección vuelve a cotizar', (tester) async {
      repo.direcciones = [
        DireccionModel.fromJson(direccionJson),
        DireccionModel.fromJson({...direccionJson, 'id': 'd2', 'address_line': 'Carrera 6 # 12-40'}),
      ];
      await abrir(tester);
      await tester.tap(find.text('Calle 18 # 25-30, Centro · Pasto, Nariño'));
      await asentar(tester);
      await tester.tap(find.text('Carrera 6 # 12-40, Centro · Pasto, Nariño').last);
      await asentar(tester);
      expect(repo.cotizadas, ['d1', 'd2']);
    });

    testWidgets('si no cargan las direcciones o la cotización, lo dice y deja reintentar', (tester) async {
      repo.errorDirecciones = 'Sin conexión con el servidor.';
      await abrir(tester);
      expect(find.text('No pudimos cotizar la entrega'), findsOneWidget);
      repo
        ..errorDirecciones = null
        ..errorCotizar = 'Sin conexión con el servidor.';
      await tester.tap(find.text('Reintentar'));
      await asentar(tester);
      expect(find.text('No pudimos cotizar la entrega'), findsOneWidget);
      repo.errorCotizar = null;
      await tester.tap(find.text('Reintentar'));
      await asentar(tester);
      expect(find.text('Ana'), findsOneWidget);
    });

    testWidgets('mientras crea la orden no deja cambiar nada; salir a mitad no rompe', (tester) async {
      tienda
        ..puerta = Completer<void>()
        ..errorCrear = const TotalCambiado(11500000);
      final router = await abrir(tester);
      await tester.tap(find.text('Recoger en persona'));
      await asentar(tester);
      await tester.tap(find.text('Pagar \$100.000'));
      await tester.pump();
      expect(boton(tester).onPressed, isNull);
      expect(tester.widget<TextButton>(find.widgetWithText(TextButton, 'Agregar dirección')).onPressed, isNull);
      router.pop();
      await asentar(tester);
      tienda.puerta!.complete();
      await asentar(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('dos toques seguidos crean una sola orden', (tester) async {
      tienda.puerta = Completer<void>();
      await abrir(tester);
      await tester.tap(find.text('Recoger en persona'));
      await asentar(tester);
      // Sin redibujar entre los dos: el segundo toque llega al mismo botón
      await tester.tap(find.text('Pagar \$100.000'));
      await tester.tap(find.text('Pagar \$100.000'));
      tienda.puerta!.complete();
      await asentar(tester);
      expect(tienda.pedidos, hasLength(1));
    });

    testWidgets('salir antes de que se cree la orden no navega', (tester) async {
      tienda.puerta = Completer<void>();
      final router = await abrir(tester);
      await tester.tap(find.text('Recoger en persona'));
      await asentar(tester);
      await tester.tap(find.text('Pagar \$100.000'));
      await tester.pump();
      router.pop();
      await asentar(tester);
      tienda.puerta!.complete();
      await asentar(tester);
      expect(find.text('inicio'), findsOneWidget);
    });
  });

  group('Entrega de una orden por pagar', () {
    Future<dynamic> abrir(WidgetTester tester) =>
        montar(tester, CheckoutScreen(key: UniqueKey(), orderId: tienda.orden.id), overrides: overrides());

    testWidgets('sin entrega se abre sola, no deja pagar y al guardarla se puede', (tester) async {
      await abrir(tester);
      expect(find.text('Elige cómo recibir tu obra'), findsOneWidget);
      expect(find.text('Cancelar'), findsNothing);
      expect(tester.widget<NcPrimaryButton>(find.widgetWithText(NcPrimaryButton, 'Pagar \$640.000')).onPressed,
          isNull);
      await tester.tap(find.text('Recoger en persona'));
      await asentar(tester);
      tienda.orden = mktOrder();
      await tester.tap(find.text('Guardar la entrega'));
      await asentar(tester);
      expect(repo.fijadas.single, {
        'orden': tienda.orden.id,
        'direccion': null,
        'entregas': [
          {'artist_id': 'ar1', 'method': 'RECOGER'},
        ],
        'total': 10000000,
      });
      expect(find.text('Guardamos la entrega. Ya puedes pagar.'), findsOneWidget);
      expect(find.text('Elige cómo recibir tu obra'), findsNothing);
      expect(find.text('Envío'), findsOneWidget);
      expect(tester.widget<NcPrimaryButton>(find.widgetWithText(NcPrimaryButton, 'Pagar \$640.000')).onPressed,
          isNotNull);
    });

    testWidgets('si es de prueba del piloto no pide dirección', (tester) async {
      repo.cotizacion = CotizacionModel.fromJson({
        'groups': [grupoJson(prueba: true, envio: false)],
      });
      await abrir(tester);
      expect(find.text('Elige cómo recibir tu obra'), findsOneWidget);
      expect(find.text('Agregar dirección'), findsNothing);
    });

    testWidgets('una subasta con entrega la cambia solo si lo pide, con lo que tenía ya marcado', (tester) async {
      tienda.orden = mktOrder(subasta: true, envios: [mktEnvio(metodo: 'ENVIO', costo: 1200000)]);
      repo.cotizacion = CotizacionModel.fromJson({
        'groups': [grupoJson(seleccion: 'ENVIO')],
      });
      await abrir(tester);
      expect(find.text('\$12.000'), findsOneWidget, reason: 'la línea del envío');
      await tester.tap(find.text('Cambiar la entrega'));
      await asentar(tester);
      expect(find.text('Guardar la entrega'), findsOneWidget);
      expect(find.text('\$112.000'), findsOneWidget, reason: 'propone la que ya tiene');
      await tester.tap(find.text('Cancelar'));
      await asentar(tester);
      expect(find.text('Guardar la entrega'), findsNothing);

      await tester.tap(find.text('Cambiar la entrega'));
      await asentar(tester);
      await tester.tap(find.text('Guardar la entrega'));
      await asentar(tester);
      expect(repo.fijadas.single['direccion'], 'd1');
      expect(find.text('Cambiar la entrega'), findsOneWidget);
    });

    testWidgets('si el total cambió lo dice y vuelve a cotizar; otro error muestra su mensaje', (tester) async {
      repo.errorFijar = const TotalCambiado(11500000);
      await abrir(tester);
      await tester.tap(find.text('Envío por transportadora'));
      await asentar(tester);
      await tester.tap(find.text('Guardar la entrega'));
      await asentar(tester);
      expect(find.text('El total cambió a \$115.000. Revísalo y vuelve a guardar.'), findsOneWidget);
      expect(repo.cotizadas, ['d1', 'd1']);

      repo.errorFijar = 'Esta orden ya no se puede cambiar.';
      await tester.tap(find.text('Guardar la entrega'));
      await asentar(tester);
      expect(find.text('Esta orden ya no se puede cambiar.'), findsOneWidget);
      expect(find.text('Guardar la entrega'), findsOneWidget);
    });

    testWidgets('cambiar de dirección vuelve a cotizar la orden', (tester) async {
      repo.direcciones = [
        DireccionModel.fromJson(direccionJson),
        DireccionModel.fromJson({...direccionJson, 'id': 'd2', 'address_line': 'Carrera 6 # 12-40'}),
      ];
      await abrir(tester);
      await tester.tap(find.text('Calle 18 # 25-30, Centro · Pasto, Nariño'));
      await asentar(tester);
      await tester.tap(find.text('Carrera 6 # 12-40, Centro · Pasto, Nariño').last);
      await asentar(tester);
      expect(repo.cotizadas, ['d1', 'd2']);
    });

    testWidgets('si no cargan las direcciones o la cotización, lo dice y deja reintentar', (tester) async {
      repo.errorDirecciones = 'Sin conexión con el servidor.';
      await abrir(tester);
      expect(find.text('No pudimos cotizar la entrega'), findsOneWidget);
      repo
        ..errorDirecciones = null
        ..errorCotizar = 'Sin conexión con el servidor.';
      await tester.tap(find.text('Reintentar'));
      await asentar(tester);
      expect(find.text('No pudimos cotizar la entrega'), findsOneWidget);
      repo.errorCotizar = null;
      await tester.tap(find.text('Reintentar'));
      await asentar(tester);
      expect(find.text('Guardar la entrega'), findsOneWidget);
    });

    testWidgets('dos toques seguidos guardan la entrega una sola vez', (tester) async {
      repo.puerta = Completer<void>();
      await abrir(tester);
      await tester.tap(find.text('Recoger en persona'));
      await asentar(tester);
      await tester.tap(find.text('Guardar la entrega'));
      await tester.tap(find.text('Guardar la entrega'));
      repo.puerta!.complete();
      await asentar(tester);
      expect(repo.fijadas, hasLength(1));
    });

    testWidgets('salir mientras guarda no rompe nada', (tester) async {
      repo.puerta = Completer<void>();
      final router = await abrir(tester);
      await tester.tap(find.text('Recoger en persona'));
      await asentar(tester);
      await tester.tap(find.text('Guardar la entrega'));
      await tester.pump();
      final guardando = tester.widget<NcPrimaryButton>(find.byWidgetPredicate((w) => w is NcPrimaryButton && w.loading));
      expect((guardando.label, guardando.onPressed), ('Guardar la entrega', null));
      expect(tester.widget<TextButton>(find.widgetWithText(TextButton, 'Agregar dirección')).onPressed, isNull);
      router.pop();
      await asentar(tester);
      repo.puerta!.complete();
      await asentar(tester);
      expect(repo.fijadas, hasLength(1));
      expect(tester.takeException(), isNull);
    });
  });
}
