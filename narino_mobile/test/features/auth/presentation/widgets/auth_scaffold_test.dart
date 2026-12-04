import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/features/auth/presentation/widgets/auth_scaffold.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';

import '../../../../support/covb_app.dart';
import '../../../../support/pantalla_movil.dart';

void main() {
  Future<void> abrir(WidgetTester tester, Widget contenido) async {
    pantallaPequena(tester);
    await tester.pumpWidget(covbApp(
      AuthScaffold(
        kicker: 'Hola',
        title: 'Título',
        child: contenido,
      ),
      theme: AppTheme.light,
    ));
  }

  testWidgets('al desplazar la pantalla el fondo se queda quieto',
      (tester) async {
    await abrir(tester, const SizedBox(height: 900, child: Text('largo')));
    Offset orbe() => tester.getTopLeft(find
        .descendant(
            of: find.byType(CarnavalBackground),
            matching: find.byType(Container))
        .first);
    final antes = orbe();

    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -200));
    await tester.pump();

    expect(find.text('largo'), findsOneWidget);
    expect(orbe(), antes);
  });

  // `dato` evita que el analizador pida `const`: se construye sin `const` a propósito: así la línea del constructor queda ejecutada.
  String dato(String s) => s;

  testWidgets('AuthCardTitle muestra el título y, si hay, el subtítulo',
      (tester) async {
    await abrir(tester, AuthCardTitle(dato('Recuperar'), subtitle: dato('Dura 30 minutos')));
    expect(find.text('Recuperar'), findsOneWidget);
    expect(find.text('Dura 30 minutos'), findsOneWidget);

    await abrir(tester, AuthCardTitle(dato('Recuperar solo')));
    expect(find.text('Recuperar solo'), findsOneWidget);
    expect(find.text('Dura 30 minutos'), findsNothing);
  });
}
