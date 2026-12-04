import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/session_expiry.dart';
import 'package:narino_cultura/features/auth/presentation/screens/login_screen.dart';

import '../../../../support/pautas_accesibilidad.dart';
import '../../../../support/test_helpers.dart';

void main() {
  setUpAll(ensureApiClientInitialized);

  // MO-WT-01
  testWidgets('LoginScreen renderiza con correo y contraseña',
      (WidgetTester tester) async {
    await tester.pumpWidget(wrap(const LoginScreen()));

    expect(find.text('Correo electrónico'), findsOneWidget);
    expect(find.text('Contraseña'), findsOneWidget);
    // Título y botón dicen "Iniciar sesión" (glosario de textos del producto).
    expect(find.text('Iniciar sesión'), findsNWidgets(2));
  });

  // MO-SEG-04: al llegar por sesión expirada se explica por qué.
  testWidgets('muestra "Tu sesión expiró" solo si la sesión expiró',
      (WidgetTester tester) async {
    SessionExpiry.expire();
    await tester.pumpWidget(wrap(const LoginScreen()));
    expect(find.textContaining('Tu sesión expiró'), findsOneWidget);

    // Volver al login después (p. ej. tras cerrar sesión) ya no lo muestra.
    // Clave nueva: monta otra pantalla sin const, así el constructor se ejecuta en la prueba.
    await tester.pumpWidget(wrap(LoginScreen(key: UniqueKey())));
    expect(find.textContaining('Tu sesión expiró'), findsNothing);
  });

  // RNF09 (a)
  testWidgets('cumple las pautas de accesibilidad en claro y oscuro',
      (WidgetTester tester) async {
    await expectPautasAccesibilidad(tester, (tema) async {
      await tester.pumpWidget(wrap(LoginScreen(key: UniqueKey()), theme: tema));
      await tester.pumpAndSettle();
    });
  });
}
