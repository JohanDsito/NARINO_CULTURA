import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/detail_action_bar.dart';
import 'package:narino_cultura/features/marketplace/domain/cart_item_model.dart';
import 'package:narino_cultura/features/marketplace/domain/marketplace_state.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/cart_provider.dart';

import '../../../../support/covb_app.dart';
import '../../../../support/covb_cart_notifier.dart';
import '../../../../support/test_helpers.dart';

void main() {
  late CovbCartNotifier cart;

  Future<void> abrir(
    WidgetTester tester, {
    String estado = 'disponible',
    double? precio = 1500,
    bool canManage = false,
    bool logueado = true,
    CartState carrito = const CartState(),
    bool agregarOk = true,
    String? errorAlAgregar,
  }) async {
    await tester.pumpWidget(const SizedBox()); // descarta el árbol anterior
    cart = CovbCartNotifier(inicial: carrito, agregarOk: agregarOk)
      ..errorAlAgregar = errorAlAgregar;
    await tester.pumpWidget(covbApp(
      Scaffold(
        body: DetailActionBar(
          artwork: testArtwork(id: '5', estado: estado, precio: precio),
          canManage: canManage,
          isLoggedIn: logueado,
        ),
      ),
      overrides: [cartProvider.overrideWith((_) => cart)],
    ));
    await tester.pump();
  }

  testWidgets('comprador con obra a la venta ve el precio y agrega al carrito',
      (tester) async {
    await abrir(tester);
    expect(find.text('Precio'), findsOneWidget);
    expect(find.text(r'$1.500'), findsOneWidget);
    await tester.tap(find.text('Agregar al carrito'));
    await tester.pump();
    await tester.pump();
    expect(cart.agregadas, ['5']);
    expect(find.text('¡Agregada a tu carrito!'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 750)); // entra el SnackBar
    await tester.tap(find.text('Ver carrito'));
    await tester.pumpAndSettle();
    expect(find.text('ruta: /marketplace/cart'), findsOneWidget);
  });

  testWidgets('MO-EXP-01: "Ver carrito" funciona aunque ya se haya salido de la obra',
      (tester) async {
    cart = CovbCartNotifier(inicial: const CartState(), agregarOk: true);
    final router = covbRouterApilado(Scaffold(
      appBar: AppBar(),
      body: DetailActionBar(
        artwork: testArtwork(id: '5', estado: 'disponible', precio: 1500),
        canManage: false,
        isLoggedIn: true,
      ),
    ));
    addTearDown(router.dispose);
    await tester.pumpWidget(covbApp(const SizedBox(),
        router: router, overrides: [cartProvider.overrideWith((_) => cart)]));
    router.push('/pantalla');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Agregar al carrito'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 750)); // entra el SnackBar

    // Se sale de la obra: la barra se cierra y el aviso sigue a la vista
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(DetailActionBar), findsNothing);

    await tester.tap(find.text('Ver carrito'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('ruta: /marketplace/cart'), findsOneWidget);
  });

  testWidgets('una obra inactiva no ofrece comprarla', (tester) async {
    await abrir(tester, estado: 'inactiva');
    expect(find.text('Agregar al carrito'), findsNothing);
    expect(find.text('Precio'), findsNothing);
  });

  testWidgets('si se sale mientras se agrega al carrito, no pasa nada',
      (tester) async {
    await abrir(tester);
    final puerta = Completer<void>();
    cart.puerta = puerta.future;
    await tester.tap(find.text('Agregar al carrito'));
    await tester.pump();

    await tester.pumpWidget(const SizedBox());
    puerta.complete();
    await tester.pump();

    expect(tester.takeException(), isNull);
  });

  testWidgets('si el servidor rechaza, muestra su mensaje', (tester) async {
    await abrir(tester,
        agregarOk: false, errorAlAgregar: 'Ya no está disponible');
    await tester.tap(find.text('Agregar al carrito'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Ya no está disponible'), findsOneWidget);
    expect(find.text('Ver carrito'), findsNothing);
  });

  testWidgets('si falla sin mensaje usa el texto genérico', (tester) async {
    await abrir(tester, agregarOk: false);
    await tester.tap(find.text('Agregar al carrito'));
    await tester.pump();
    await tester.pump();
    expect(find.text('No se pudo agregar al carrito.'), findsOneWidget);
  });

  testWidgets('si ya está en el carrito ofrece verlo', (tester) async {
    await abrir(
      tester,
      carrito: const CartState(items: [
        CartItemModel(
            id: 'c',
            obraId: '5',
            obraTitulo: 'x',
            artistaNombre: 'y',
            precio: 1500),
      ]),
    );
    expect(find.text('Agregar al carrito'), findsNothing);
    await tester.tap(find.text('Ya está en tu carrito · Ver'));
    await tester.pumpAndSettle();
    expect(find.text('ruta: /marketplace/cart'), findsOneWidget);
  });

  testWidgets('quien administra la obra ve Editar y no el precio',
      (tester) async {
    await abrir(tester, canManage: true);
    expect(find.text('Precio'), findsNothing);
    await tester.tap(find.text('Editar obra'));
    await tester.pumpAndSettle();
    expect(find.text('ruta: /artworks/5/edit'), findsOneWidget);
  });

  testWidgets('obra en subasta lleva a las subastas', (tester) async {
    await abrir(tester, estado: 'en_subasta');
    await tester.tap(find.text('Ir a subastas'));
    await tester.pumpAndSettle();
    expect(find.text('ruta: /auctions'), findsOneWidget);
  });

  testWidgets('obra vendida muestra el aviso', (tester) async {
    await abrir(tester, estado: 'vendida');
    expect(find.textContaining('ya encontró hogar'), findsOneWidget);
    expect(find.text('Agregar al carrito'), findsNothing);
  });

  testWidgets('sin sesión o sin precio no hay barra', (tester) async {
    await abrir(tester, logueado: false);
    expect(find.byType(ElevatedButton), findsNothing);
    expect(find.text('Precio'), findsNothing);
    await abrir(tester, precio: null);
    expect(find.text('Precio'), findsNothing);
    expect(find.text('Agregar al carrito'), findsNothing);
  });
}
