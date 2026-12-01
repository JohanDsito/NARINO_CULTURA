// MO-EXP-03 (evidencia V-0017, no se sube al repo): interrupciones reales durante el flujo de compra. La prueba
// anuncia cada momento y el PC (evidencias/v14/mo_exp_03/interrupciones.sh) aprieta Inicio por adb, deja la app
// minimizada 30 s y la vuelve a traer, o gira el teléfono a horizontal y lo regresa.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:narino_cultura/bootstrap.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen.dart';
import 'package:narino_cultura/features/marketplace/presentation/screens/cart_screen.dart';
import 'package:narino_cultura/features/marketplace/presentation/screens/checkout_screen.dart';
import 'package:narino_cultura/features/marketplace/presentation/screens/marketplace_screen.dart';

import 'support/api_de_prueba.dart';
import 'support/app_de_prueba.dart';
import 'support/datos_demo.dart';
import 'support/entorno_pruebas.dart';
import 'support/espera.dart';

const _email = String.fromEnvironment('TEST_EMAIL');
const _password = String.fromEnvironment('TEST_PASSWORD');

void main() {
  EntornoPruebas.exigirEntornoSeguro();
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await prepararArranque();
    await ApiDePrueba.iniciarSesion(_email, _password);
    await ApiDePrueba.limpiarCarritoYFavoritos();
    await ApiDePrueba.agregarAlCarrito(await ApiDePrueba.idDeObra(DatosDemo.obraVolcan));
  });

  testWidgets('MO-EXP-03: minimizar en el carrito y girar en el pago', (tester) async {
    await AppDePrueba.abrir(tester, find.byType(HomeScreen));
    await AppDePrueba.irA(tester, 'Tienda', find.byType(MarketplaceScreen));
    await AppDePrueba.tocar(tester,
        find.descendant(of: find.byType(MarketplaceScreen), matching: find.byTooltip('Carrito')));
    await Espera.hasta(tester, find.text(DatosDemo.obraVolcan));

    // 1. Minimizar 30 s con el carrito abierto
    debugPrint('MO-EXP-03 ACCION minimizar');
    await Espera.durante(tester, const Duration(seconds: 45));
    expect(find.byType(CartScreen), findsOneWidget);
    expect(find.text(DatosDemo.obraVolcan), findsOneWidget);
    expect(find.text('Continuar al pago'), findsOneWidget);
    debugPrint('MO-EXP-03 tras minimizar: el carrito conserva la obra');

    // 2. Pasar al pago y girar el teléfono
    await AppDePrueba.tocar(tester, find.text('Continuar al pago'));
    await Espera.hasta(tester, find.byType(CheckoutScreen), tope: const Duration(seconds: 30));
    await Espera.hasta(tester, find.text('Resumen del pedido'));
    debugPrint('MO-EXP-03 ACCION rotar');
    await Espera.durante(tester, const Duration(seconds: 20));
    expect(find.byType(CheckoutScreen), findsOneWidget);
    expect(find.text('Resumen del pedido'), findsOneWidget);
    expect(find.textContaining(DatosDemo.obraVolcan), findsWidgets);
    debugPrint('MO-EXP-03 tras girar: el pago conserva el resumen y la obra');
  });
}
