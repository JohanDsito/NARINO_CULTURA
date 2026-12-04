import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/core/theme/nc_theme.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';

import '../../../support/covb_app.dart';

void main() {
  Future<({TextEditingController ctrl, List<String> cambios, List<int> borrados})> montar(
    WidgetTester tester, {
    Color? fillColor,
  }) async {
    final ctrl = TextEditingController();
    final cambios = <String>[];
    final borrados = <int>[];
    await tester.pumpWidget(covbApp(
      Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) => NcSearchField(
            controller: ctrl,
            onChanged: (v) => setState(() => cambios.add(v)),
            onClear: () => setState(() {
              ctrl.clear();
              borrados.add(1);
            }),
            hintText: 'Buscar obras',
            accent: context.nc.catalogo,
            fillColor: fillColor,
          ),
        ),
      ),
      theme: AppTheme.light,
    ));
    return (ctrl: ctrl, cambios: cambios, borrados: borrados);
  }

  InputDecoration decoracion(WidgetTester tester) => tester.widget<TextField>(find.byType(TextField)).decoration!;

  testWidgets('muestra la pista, avisa cada cambio y el botón para borrar solo aparece con texto', (tester) async {
    final m = await montar(tester);
    expect(find.text('Buscar obras'), findsOneWidget);
    expect(find.byTooltip('Borrar búsqueda'), findsNothing);

    await tester.enterText(find.byType(TextField), 'volcán');
    await tester.pump();
    expect(m.cambios, ['volcán']);
    expect(find.byTooltip('Borrar búsqueda'), findsOneWidget);

    await tester.tap(find.byTooltip('Borrar búsqueda'));
    await tester.pump();
    expect(m.borrados, [1]);
    expect(m.ctrl.text, isEmpty);
    expect(find.byTooltip('Borrar búsqueda'), findsNothing);
  });

  testWidgets('al enfocar el borde es del acento de la sección; el fondo solo si se pasa', (tester) async {
    await montar(tester);
    const nc = NcColors.light;
    final enfocado = decoracion(tester).focusedBorder! as OutlineInputBorder;
    expect(enfocado.borderSide.color, nc.catalogo.fill);
    expect(enfocado.borderSide.width, 1.5);
    expect((decoracion(tester).enabledBorder! as OutlineInputBorder).borderSide.color, nc.border);
    expect(decoracion(tester).fillColor, isNull);

    await montar(tester, fillColor: nc.bgGlass);
    expect(decoracion(tester).fillColor, nc.bgGlass);
  });
}
