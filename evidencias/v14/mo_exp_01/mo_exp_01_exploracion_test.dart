// MO-EXP-01 (evidencia V-0017/V-0018, no se sube al repo): navegación libre por todos los módulos, sin guion.
// Una exploración al azar con semilla fija (repetible): en cada paso cambia de pestaña, toca algo de la pantalla o
// vuelve atrás. Después de cada paso anota la ruta y cualquier problema: una excepción, la pantalla roja de error o
// una carga que no termina en 15 s. No toca lo que saca de la app (enlaces externos, cámara, galería, pago) ni lo que
// la cierra o borra (cerrar sesión, eliminar).

import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';

import 'package:narino_cultura/bootstrap.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';

import 'support/api_de_prueba.dart';
import 'support/app_de_prueba.dart';
import 'support/entorno_pruebas.dart';
import 'support/espera.dart';

const _email = String.fromEnvironment('TEST_EMAIL');
const _password = String.fromEnvironment('TEST_PASSWORD');
const _semilla = int.fromEnvironment('SEMILLA', defaultValue: 20261201);
const _pasos = int.fromEnvironment('PASOS', defaultValue: 120);

const _pestanas = ['Inicio', 'Catálogo', 'Tienda', 'Subastas', 'Eventos', 'Perfil'];

/// Lo que no se toca: sale de la app, la cierra o borra datos.
const _prohibido = [
  'cerrar sesión', 'eliminar', 'borrar', 'pagar', 'wompi', 'comprar entradas', 'compartir', 'instagram', 'facebook',
  'tiktok', 'youtube', 'spotify', 'soundcloud', 'sitio web', 'abrir en', 'enlace', 'cámara', 'galería', 'foto',
  'video', 'llamar', 'correo', 'whatsapp', 'mapa', 'cómo llegar', 'cancelar subasta', 'cambiar contraseña',
  'política', 'términos',
];

String _textoDe(Element e) {
  final partes = <String>[];
  void visitar(Element el) {
    final w = el.widget;
    if (w is Text) partes.add(w.data ?? w.textSpan?.toPlainText() ?? '');
    if (w is Tooltip) partes.add(w.message ?? '');
    if (w is Semantics) partes.add(w.properties.label ?? '');
    if (w is Icon) partes.add(w.semanticLabel ?? '');
    el.visitChildren(visitar);
  }

  visitar(e);
  return partes.join(' ').toLowerCase();
}

void main() {
  EntornoPruebas.exigirEntornoSeguro();
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await prepararArranque();
    await ApiDePrueba.iniciarSesion(_email, _password);
  });

  testWidgets('MO-EXP-01: navegación libre al azar por todos los módulos', (tester) async {
    final azar = Random(_semilla);
    final problemas = <String>[];
    final rutas = <String, int>{};
    var toques = 0, cambiosDePestana = 0, atras = 0;

    await AppDePrueba.abrir(tester, find.byType(HomeScreen));
    debugPrint('MO-EXP-01 semilla $_semilla, $_pasos pasos');

    String ruta() {
      final ctx = tester.element(find.byType(NcTabBar).hitTestable().evaluate().isNotEmpty
          ? find.byType(NcTabBar).first
          : find.byType(Scaffold).last);
      // La ruta que informa el router incluye las pantallas abiertas encima (push), no solo la pestaña
      return GoRouter.of(ctx).routeInformationProvider.value.uri.toString();
    }

    Future<void> revisar(int paso, String accion) async {
      // Deja cargar; una carga de más de 15 s es un problema
      await Espera.durante(tester, const Duration(milliseconds: 1200));
      final cargando = find.byWidgetPredicate((w) => w is CircularProgressIndicator || w is LinearProgressIndicator);
      var espera = 0;
      while (cargando.hitTestable().evaluate().isNotEmpty && espera < 15) {
        await Espera.durante(tester, const Duration(seconds: 1));
        espera++;
      }
      final r = ruta();
      rutas[r] = (rutas[r] ?? 0) + 1;
      final excepcion = tester.takeException();
      if (excepcion != null) problemas.add('paso $paso ($accion, $r): excepción $excepcion');
      if (find.byType(ErrorWidget).evaluate().isNotEmpty) problemas.add('paso $paso ($accion, $r): pantalla de error');
      if (espera >= 15) problemas.add('paso $paso ($accion, $r): sigue cargando a los 15 s');
      debugPrint('MO-EXP-01 paso $paso: $accion → $r');
    }

    // Cada 20 pasos se visita la siguiente pestaña de un orden al azar: así se recorren los seis módulos
    final orden = [..._pestanas]..shuffle(azar);
    for (var paso = 1; paso <= _pasos; paso++) {
      if (paso % 20 == 1) {
        // Volver hasta la barra de pestañas
        for (var i = 0; i < 6 && find.byType(NcTabBar).hitTestable().evaluate().isEmpty; i++) {
          await tester.binding.handlePopRoute();
          await Espera.durante(tester, const Duration(milliseconds: 600));
        }
        final p = orden[(paso ~/ 20) % orden.length];
        await tester.tap(find.descendant(of: find.byType(NcTabBar), matching: find.text(p)));
        cambiosDePestana++;
        await revisar(paso, 'pestaña «$p» (recorrido)');
        continue;
      }
      final dado = azar.nextInt(10);
      final enPestanas = find.byType(NcTabBar).hitTestable().evaluate().isNotEmpty;
      if (dado < 2 && enPestanas) {
        final p = _pestanas[azar.nextInt(_pestanas.length)];
        await tester.tap(find.descendant(of: find.byType(NcTabBar), matching: find.text(p)));
        cambiosDePestana++;
        await revisar(paso, 'pestaña «$p»');
        continue;
      }
      if (dado < 4 || !enPestanas && dado < 6) {
        final ctx = tester.element(find.byType(Scaffold).last);
        if (Navigator.of(ctx).canPop()) {
          await tester.binding.handlePopRoute();
          atras++;
          await revisar(paso, 'atrás');
          continue;
        }
      }
      // Tocar algo de la pantalla, menos la barra de pestañas y lo prohibido
      final tocables = find
          .byWidgetPredicate((w) =>
              (w is InkWell && w.onTap != null) ||
              (w is NcPressable && w.onTap != null) ||
              (w is ButtonStyleButton && w.onPressed != null) ||
              (w is IconButton && w.onPressed != null))
          .hitTestable()
          .evaluate()
          .where((e) {
        var dentroDeLaBarra = false;
        e.visitAncestorElements((a) {
          if (a.widget is NcTabBar) dentroDeLaBarra = true;
          return !dentroDeLaBarra;
        });
        if (dentroDeLaBarra) return false;
        final texto = _textoDe(e);
        return !_prohibido.any(texto.contains);
      }).toList();
      if (tocables.isEmpty) {
        await revisar(paso, 'nada que tocar');
        continue;
      }
      final elegido = tocables[azar.nextInt(tocables.length)];
      final etiqueta = _textoDe(elegido).trim();
      final centro = tester.getCenter(find.byElementPredicate((e) => identical(e, elegido)));
      await tester.tapAt(centro);
      toques++;
      await revisar(paso, 'tocar «${etiqueta.isEmpty ? elegido.widget.runtimeType : etiqueta.split(' ').take(6).join(' ')}»');
    }

    debugPrint('MO-EXP-01 resumen: $toques toques, $cambiosDePestana cambios de pestaña, $atras veces atrás');
    debugPrint('MO-EXP-01 rutas visitadas (${rutas.length}): '
        '${(rutas.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).map((e) => '${e.key}×${e.value}').join(', ')}');
    debugPrint('MO-EXP-01 problemas (${problemas.length}):');
    for (final p in problemas) {
      debugPrint('MO-EXP-01 PROBLEMA $p');
    }
    expect(problemas, isEmpty);
  });
}
