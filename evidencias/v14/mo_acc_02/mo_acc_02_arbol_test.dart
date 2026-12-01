// MO-ACC-02 (evidencia V-0017/V-0018, no se sube al repo): deja la app quieta en cada pantalla principal para que el
// PC capture con `uiautomator dump` el árbol de accesibilidad que lee TalkBack.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:narino_cultura/bootstrap.dart';
import 'package:narino_cultura/core/utils/storage_utils.dart';
import 'package:narino_cultura/features/auctions/presentation/screens/auction_detail_screen.dart';
import 'package:narino_cultura/features/auctions/presentation/screens/auctions_screen.dart';
import 'package:narino_cultura/features/auth/presentation/screens/login_screen.dart';
import 'package:narino_cultura/features/auth/presentation/screens/register_screen.dart';
import 'package:narino_cultura/features/events/presentation/screens/event_detail_screen.dart';
import 'package:narino_cultura/features/events/presentation/screens/events_screen.dart';
import 'package:narino_cultura/features/events/presentation/widgets/eventos_ui.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen.dart';
import 'package:narino_cultura/features/marketplace/presentation/screens/marketplace_screen.dart';
import 'package:narino_cultura/features/notifications/presentation/screens/notifications_screen.dart';
import 'package:narino_cultura/features/profile/presentation/screens/my_profile_screen.dart';

import 'support/api_de_prueba.dart';
import 'support/app_de_prueba.dart';
import 'support/datos_demo.dart';
import 'support/entorno_pruebas.dart';
import 'support/espera.dart';

const _email = String.fromEnvironment('TEST_EMAIL');
const _password = String.fromEnvironment('TEST_PASSWORD');

Future<void> _quieta(WidgetTester tester, String pantalla) async {
  debugPrint('MO-ACC-02 PANTALLA $pantalla');
  await Espera.durante(tester, const Duration(seconds: 12));
}

void main() {
  EntornoPruebas.exigirEntornoSeguro();
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(prepararArranque);

  testWidgets('MO-ACC-02: login y registro (sin sesión)', (tester) async {
    final semantica = tester.ensureSemantics();
    await StorageUtils.clearTokens();
    await AppDePrueba.abrir(tester, find.byType(LoginScreen));
    await _quieta(tester, 'login');
    await AppDePrueba.tocar(tester, find.text('Regístrate'));
    await Espera.hasta(tester, find.byType(RegisterScreen));
    await Espera.hastaQueNo(tester, find.byType(LoginScreen));
    await _quieta(tester, 'registro');
    semantica.dispose();
  });

  testWidgets('MO-ACC-02: pantallas con sesión', (tester) async {
    final semantica = tester.ensureSemantics();
    await ApiDePrueba.iniciarSesion(_email, _password);
    await ApiDePrueba.limpiarCarritoYFavoritos();
    await ApiDePrueba.agregarAlCarrito(await ApiDePrueba.idDeObra(DatosDemo.obraVolcan));
    await AppDePrueba.abrir(tester, find.byType(HomeScreen));

    await AppDePrueba.irA(tester, 'Tienda', find.byType(MarketplaceScreen));
    await _quieta(tester, 'tienda');
    await AppDePrueba.tocar(tester,
        find.descendant(of: find.byType(MarketplaceScreen), matching: find.byTooltip('Carrito')));
    await Espera.hasta(tester, find.text(DatosDemo.obraVolcan));
    await _quieta(tester, 'carrito');
    await tester.binding.handlePopRoute();
    await Espera.hasta(tester, find.byType(MarketplaceScreen));

    await AppDePrueba.irA(tester, 'Subastas', find.byType(AuctionsScreen));
    await Espera.hasta(tester, find.text(DatosDemo.obraSubasta));
    await _quieta(tester, 'subastas');
    await AppDePrueba.tocar(tester, find.text(DatosDemo.obraSubasta));
    await Espera.hasta(tester, find.byType(AuctionDetailScreen));
    await _quieta(tester, 'sala_subasta');
    await tester.binding.handlePopRoute();
    await Espera.hasta(tester, find.byType(AuctionsScreen));

    semantica.dispose();
  });

  testWidgets('MO-ACC-02: eventos, perfil y notificaciones', (tester) async {
    final semantica = tester.ensureSemantics();
    await ApiDePrueba.iniciarSesion(_email, _password);
    await AppDePrueba.abrir(tester, find.byType(HomeScreen));
    await AppDePrueba.irA(tester, 'Eventos', find.byType(EventsScreen));
    await _quieta(tester, 'eventos');
    await AppDePrueba.tocar(tester, find.byTooltip('Ver como lista'));
    final evento = find.ancestor(of: find.text(DatosDemo.evento), matching: find.byType(EventoCard));
    await Espera.hasta(tester, evento);
    await AppDePrueba.tocar(tester, evento);
    await Espera.hasta(tester, find.byType(EventDetailScreen));
    await _quieta(tester, 'evento_detalle');
    await tester.binding.handlePopRoute();
    await Espera.hasta(tester, find.byType(EventsScreen));

    await AppDePrueba.irA(tester, 'Perfil', find.byType(MyProfileScreen));
    await Espera.hasta(tester, find.text('Mis compras'));
    await _quieta(tester, 'perfil');

    await AppDePrueba.irA(tester, 'Inicio', find.byType(HomeScreen));
    await AppDePrueba.tocar(tester, find.byTooltip('Notificaciones'));
    await Espera.hasta(tester, find.byType(NotificationsScreen));
    await _quieta(tester, 'notificaciones');
    semantica.dispose();
  });
}
