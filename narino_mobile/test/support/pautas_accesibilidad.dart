import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';

import 'contraste_peor_caso.dart';

/// RNF09 (a): la pantalla que monta [montar] cumple las pautas de accesibilidad de Flutter en tema claro y oscuro:
/// - `androidTapTargetGuideline`: cada control tocable mide al menos 48×48;
/// - `labeledTapTargetGuideline`: cada control tocable tiene un nombre que lee TalkBack;
/// - `ContrastePeorCaso`: el texto llega a 4,5:1 (3:1 si es grande) contra el peor píxel de su fondo. Reemplaza a
///   `textContrastGuideline`, que da falsas fallas sobre los orbes del fondo (ver `contraste_peor_caso.dart`).
///
/// [montar] recibe el tema, monta la pantalla con su arnés y espera a que tenga sus datos. Si algo falla, el mensaje
/// trae todas las pautas que fallaron en los dos temas, no solo la primera.
Future<void> expectPautasAccesibilidad(
  WidgetTester tester,
  Future<void> Function(ThemeData tema) montar,
) async {
  final semantica = tester.ensureSemantics();
  final fallas = <String>[];
  for (final (nombre, tema) in [('claro', AppTheme.light), ('oscuro', AppTheme.dark)]) {
    await tester.pumpWidget(const SizedBox()); // descarta la pantalla anterior
    await montar(tema);
    for (final pauta in [androidTapTargetGuideline, labeledTapTargetGuideline, const ContrastePeorCaso()]) {
      final resultado = await pauta.evaluate(tester);
      if (!resultado.passed) fallas.add('[$nombre] ${pauta.description}:\n${resultado.reason}');
    }
  }
  semantica.dispose();
  expect(fallas, isEmpty, reason: fallas.join('\n\n'));
}
