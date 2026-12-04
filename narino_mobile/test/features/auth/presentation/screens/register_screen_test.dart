import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/auth/presentation/screens/register_screen.dart';

import '../../../../support/test_helpers.dart';
import 'package:narino_cultura/core/constants/limites.dart';
import '../../../../support/largo_campo.dart';
import 'package:flutter/material.dart';
import '../../../../support/pautas_accesibilidad.dart';

void main() {
  setUpAll(ensureApiClientInitialized);

  // MO-WT-02
  // El registro público siempre crea una cuenta de artista (role: 'ARTISTA'
  // fijo en register_screen.dart); no ofrece selector de rol. Cuentas de
  // comprador/gestor cultural se crean por otra vía.
  testWidgets('MO-EXP-02: el registro corta en los mismos límites que la web', (tester) async {
    await tester.pumpWidget(wrap(const RegisterScreen()));
    expect(largoDelCampo(tester, 'Nombre'), Limites.nombres);
    expect(largoDelCampo(tester, 'Apellido'), Limites.apellidos);
    expect(largoDelCampo(tester, 'Correo electrónico'), Limites.correo);
    expect(largoDelCampo(tester, 'Teléfono (opcional)'), Limites.telefono);
  });

  testWidgets('RegisterScreen renderiza el formulario de registro',
      (WidgetTester tester) async {
    await tester.pumpWidget(wrap(const RegisterScreen()));

    expect(find.text('Crear cuenta'), findsWidgets);
    expect(find.text('Nombre'), findsOneWidget);
    expect(find.text('Apellido'), findsOneWidget);
    expect(find.text('Correo electrónico'), findsOneWidget);
    expect(find.text('Teléfono (opcional)'), findsOneWidget);
  });

  // RNF09 (a)
  testWidgets('cumple las pautas de accesibilidad en claro y oscuro', (tester) async {
    await expectPautasAccesibilidad(tester, (tema) async {
      await tester.pumpWidget(wrap(RegisterScreen(key: UniqueKey()), theme: tema));
      await tester.pumpAndSettle();
    });
  });
}
