import 'dart:convert';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';

/// Lo que una `CachedNetworkImage` ya montada muestra mientras descarga
/// ([placeholder]) y si la descarga falla ([error]).
///
/// La descarga real no se espera (sin red ni plugins en `flutter test`): se
/// pide a la imagen que construya cada respaldo y se comprueba qué dibuja.
class RespaldosDeImagen {
  RespaldosDeImagen(this.tester, [Finder? imagen])
      : _finder = imagen ?? find.byType(CachedNetworkImage).first;

  final WidgetTester tester;
  final Finder _finder;

  CachedNetworkImage get _widget => tester.widget<CachedNetworkImage>(_finder);
  BuildContext get _context => tester.element(_finder);

  Widget get placeholder => _widget.placeholder!(_context, _widget.imageUrl);

  /// Lo que se dibuja cuando la imagen ya llegó (un PNG de 1 × 1).
  Widget get cargada => _widget.imageBuilder!(_context, MemoryImage(base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==')));

  Widget get error =>
      _widget.errorWidget!(_context, _widget.imageUrl, Exception('sin red'));

  /// Dibuja [w] aparte, con el tema de la app, para inspeccionarlo.
  Future<void> mostrar(Widget w) => tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: SizedBox(width: 200, height: 200, child: w)),
      ));

  /// La foto se ve completa, sin recortar, sobre el fondo de la tarjeta (1.15.3).
  static void esperarFotoCompleta(WidgetTester tester) {
    final caja = tester.widget<DecoratedBox>(find.byWidgetPredicate(
        (w) => w is DecoratedBox && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).image != null));
    final deco = caja.decoration as BoxDecoration;
    expect(deco.image!.fit, BoxFit.contain);
    expect(deco.color, isNotNull);
  }

  /// La foto entera ([BoxFit.contain]) sobre la misma foto ampliada y desenfocada ([NcFotoCompleta], 7-dic).
  static void esperarFotoCompletaDesenfocada(WidgetTester tester) {
    final fits = tester
        .widgetList<DecoratedBox>(find.byWidgetPredicate(
            (w) => w is DecoratedBox && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).image != null))
        .map((c) => (c.decoration as BoxDecoration).image!.fit)
        .toList();
    expect(fits, [BoxFit.cover, BoxFit.contain]);
    expect(find.byType(ImageFiltered), findsOneWidget);
  }
}
