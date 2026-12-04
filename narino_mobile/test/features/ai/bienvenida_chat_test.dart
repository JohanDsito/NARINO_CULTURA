import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/features/ai/presentation/screens/chatbot_screen/bienvenida_chat.dart';

import '../../support/covb_app.dart';

void main() {
  Future<List<String>> abrir(WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final preguntas = <String>[];
    await tester.pumpWidget(covbApp(
      Scaffold(body: BienvenidaChat(onSugerencia: preguntas.add)),
      theme: AppTheme.light,
    ));
    return preguntas;
  }

  testWidgets('tocar una sugerencia envía su pregunta', (tester) async {
    final preguntas = await abrir(tester);

    await tester.tap(find.text('El Carnaval'));
    await tester.pump();

    expect(
        preguntas, ['Cuéntame la historia del Carnaval de Negros y Blancos.']);
  });

  testWidgets('con el lector de pantalla también envía la pregunta',
      (tester) async {
    final semantica = tester.ensureSemantics();
    final preguntas = await abrir(tester);

    tester.semantics.tap(find.semantics
        .byLabel('Preguntar: Recomiéndame bandas de música andina de Nariño.'));
    await tester.pump();

    expect(preguntas, ['Recomiéndame bandas de música andina de Nariño.']);
    semantica.dispose();
  });
}
