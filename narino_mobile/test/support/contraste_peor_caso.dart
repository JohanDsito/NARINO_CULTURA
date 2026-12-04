import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// RNF09 (a): contraste del texto en el **peor caso**, medido con el color real del texto.
///
/// Por qué no basta `textContrastGuideline` de Flutter: adivina los dos colores a partir de los píxeles del rectángulo
/// del texto (el más frecuente es el fondo). Sobre el fondo con orbes difuminados de la app compara dos tonos del
/// fondo entre sí y da fallas que no existen. Medido en las pantallas reales (RNF09, evidencias v14): el contador
/// del catálogo en oscuro, 1,14 según Flutter y 6,14 en los píxeles; el subtítulo del login en oscuro, 1,16 y 6,27.
///
/// Esta pauta:
/// - toma el color del texto de su estilo (el que se pinta), con la opacidad de los `Opacity` que lo envuelven, y lo
///   mezcla con el fondo;
/// - no mide el texto de un componente inactivo (bajo una `Semantics(enabled: false)`, como los días de otro mes del
///   calendario): WCAG 1.4.3 lo exceptúa;
/// - no mide los íconos (Flutter los dibuja como texto, pero son contenido no textual, WCAG 1.4.11) ni el texto que
///   se pinta con un degradado (`ShaderMask`): su color visible no es el del estilo;
/// - toma el fondo de un anillo de píxeles a 2 px por fuera de cada línea de texto, donde no hay letras (ni de este
///   texto ni de otro que esté pegado, como un precio justo debajo de su etiqueta);
/// - exige 4,5:1 (3:1 si es texto grande: 18 o más, o 14 o más en negrita). Falla si más del 5 % de los píxeles del
///   anillo quedan por debajo: un texto sobre el orbe tiene todo el anillo bajo, mientras que unos pocos píxeles del
///   borde suavizado de una forma vecina (las esquinas de la línea que asoman fuera de un círculo) no lo hacen fallar.
///   Reporta el percentil 5 del contraste.
class ContrastePeorCaso extends AccessibilityGuideline {
  const ContrastePeorCaso();

  static const _margen = 2.0;
  static const _percentil = 0.05;

  @override
  String get description => 'Contraste del texto en el peor caso (WCAG 1.4.3)';

  @override
  Future<Evaluation> evaluate(WidgetTester tester) async {
    final vista = tester.binding.renderViews.first;
    final capa = vista.debugLayer! as OffsetLayer;
    final escala = 1 / tester.view.devicePixelRatio;
    final ui.Image imagen = (await tester.binding.runAsync(
        () => capa.toImage(vista.paintBounds, pixelRatio: escala)))!;
    final ByteData bytes = (await tester.binding.runAsync(
        () async => (await imagen.toByteData())!))!;
    final ancho = imagen.width, alto = imagen.height;

    Color? pixel(double x, double y) {
      final px = x.round(), py = y.round();
      if (px < 0 || py < 0 || px >= ancho || py >= alto) return null;
      final i = (py * ancho + px) * 4;
      return Color.fromARGB(255, bytes.getUint8(i), bytes.getUint8(i + 1), bytes.getUint8(i + 2));
    }

    // Las cajas de todas las líneas de texto, para no tomar como fondo las letras de un texto vecino
    final parrafos = [
      for (final e in find.byType(RichText).evaluate())
        if (e.renderObject case final RenderParagraph p when p.attached && p.hasSize) (e, p),
    ];
    List<Rect> cajasDe(RenderParagraph p) => [
          for (final c in p.getBoxesForSelection(
              TextSelection(baseOffset: 0, extentOffset: p.text.toPlainText(includeSemanticsLabels: false).length)))
            Rect.fromPoints(p.localToGlobal(c.toRect().topLeft), p.localToGlobal(c.toRect().bottomRight)),
        ];
    final todas = {for (final (_, p) in parrafos) p: cajasDe(p)};

    var resultado = const Evaluation.pass();
    for (final (elemento, parrafo) in parrafos) {
      if (elemento.findAncestorWidgetOfExactType<Icon>() != null) continue;
      if (_inactivo(elemento)) continue;
      final opacidad = _opacidadVisible(parrafo);
      if (opacidad == null || opacidad == 0) continue;
      final estilo = parrafo.text.style;
      final color = estilo?.color?.withValues(alpha: (estilo.color!.a * opacidad));
      final textoPlano = parrafo.text.toPlainText(includeSemanticsLabels: false);
      if (color == null || color.a == 0 || textoPlano.trim().isEmpty) continue;

      final cajas = todas[parrafo]!;
      if (cajas.isEmpty) continue;
      final ajenas = [
        for (final MapEntry(:key, :value) in todas.entries)
          if (key != parrafo) ...value.map((r) => r.inflate(1)),
      ];
      Color? fondo(double x, double y) =>
          ajenas.any((r) => r.contains(Offset(x, y))) ? null : pixel(x, y);
      final muestras = <Color>[];
      for (var i = 0; i < cajas.length; i++) {
        final rect = cajas[i];
        // Fuera de la vista: no se ve, no cuenta
        if (rect.right < 0 || rect.bottom < 0 || rect.left >= ancho || rect.top >= alto) continue;
        final bordes = <double>[
          if (i == 0) rect.top - _margen,
          if (i == cajas.length - 1) rect.bottom + _margen,
        ];
        for (var x = rect.left; x <= rect.right; x++) {
          for (final y in bordes) {
            if (fondo(x, y) case final c?) muestras.add(c);
          }
        }
        for (var y = rect.top; y <= rect.bottom; y++) {
          for (final x in [rect.left - _margen, rect.right + _margen]) {
            if (fondo(x, y) case final c?) muestras.add(c);
          }
        }
      }
      if (muestras.isEmpty) continue;

      final tamano = estilo!.fontSize ?? 14;
      final negrita = (estilo.fontWeight ?? FontWeight.normal).value >= 700;
      final grande = tamano >= 18 || (tamano >= 14 && negrita);
      final minimo = grande ? 3.0 : 4.5;
      final medidas = [
        for (final fondo in muestras) (contraste(Color.alphaBlend(color, fondo), fondo), fondo),
      ]..sort((a, b) => a.$1.compareTo(b.$1));
      final (peor, fondoPeor) = medidas[(medidas.length * _percentil).floor()];
      if (peor < minimo) {
        resultado += Evaluation.fail(
            '«${textoPlano.length > 40 ? '${textoPlano.substring(0, 40)}…' : textoPlano}» '
            '(${tamano.toStringAsFixed(0)} px${negrita ? ', negrita' : ''}): '
            '${peor.toStringAsFixed(2)}:1 con fondo ${_hex(fondoPeor)}, mínimo $minimo:1\n');
      }
    }
    return resultado;
  }

  /// Opacidad con la que se ve [objeto] (producto de los `Opacity` que lo envuelven), o `null` si lo pinta un
  /// `ShaderMask`: entonces su color visible no se puede saber por el estilo.
  static double? _opacidadVisible(RenderObject objeto) {
    var opacidad = 1.0;
    for (RenderObject? r = objeto.parent; r != null; r = r.parent) {
      if (r is RenderShaderMask) return null;
      if (r is RenderOpacity) opacidad *= r.opacity;
      if (r is RenderAnimatedOpacity) opacidad *= r.opacity.value;
    }
    return opacidad;
  }

  /// `true` si [elemento] está dentro de un componente marcado como inactivo en la semántica.
  static bool _inactivo(Element elemento) {
    var inactivo = false;
    elemento.visitAncestorElements((a) {
      final w = a.widget;
      if (w is Semantics && w.properties.enabled == false) inactivo = true;
      return !inactivo;
    });
    return inactivo;
  }

  /// Razón de contraste WCAG entre dos colores opacos.
  static double contraste(Color a, Color b) {
    final la = a.computeLuminance(), lb = b.computeLuminance();
    return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
  }

  static String _hex(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';
}
