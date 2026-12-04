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

  Widget get error =>
      _widget.errorWidget!(_context, _widget.imageUrl, Exception('sin red'));

  /// Dibuja [w] aparte, con el tema de la app, para inspeccionarlo.
  Future<void> mostrar(Widget w) => tester.pumpWidget(MaterialApp(
        theme: AppTheme.light,
        home: Scaffold(body: SizedBox(width: 200, height: 200, child: w)),
      ));
}
