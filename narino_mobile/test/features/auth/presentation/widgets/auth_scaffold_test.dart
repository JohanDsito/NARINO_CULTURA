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

  double fondo(WidgetTester tester) => tester
      .widget<CarnavalBackground>(find.byType(CarnavalBackground))
      .scrollOffset!
      .value;

  testWidgets('al desplazar la pantalla el fondo se mueve con ella',
      (tester) async {
    await abrir(tester, const SizedBox(height: 900, child: Text('largo')));
    expect(fondo(tester), 0);

    await tester.drag(find.byType(SingleChildScrollView), const Offset(0, -200));
    await tester.pump();

    expect(fondo(tester), 200);
  });

  testWidgets('el desplazamiento de una lista interna no mueve el fondo',
      (tester) async {
    await abrir(
      tester,
      SizedBox(
        height: 200,
        child: ListView(
          children: [for (var i = 0; i < 30; i++) Text('fila $i')],
        ),
      ),
    );

    await tester.drag(find.text('fila 1'), const Offset(0, -100));
    await tester.pump();

    expect(fondo(tester), 0);
  });
}
