import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/shared/widgets/design/nc_brand.dart';
import 'package:narino_cultura/shared/widgets/design/nc_glass_header.dart';
import 'package:narino_cultura/shared/widgets/design/nc_pressable.dart';
import 'package:narino_cultura/shared/widgets/design/nc_serpentina.dart';

import '../../../support/covb_app.dart';

Widget _app(Widget w, {ThemeData? theme}) =>
    covbApp(Scaffold(body: Center(child: w)), theme: theme ?? AppTheme.light);

NcBrand _marca(String? subtitulo) => NcBrand(subtitle: subtitulo);

NcGlassHeader _header(Widget? leading, Widget? title, List<Widget> acciones) =>
    NcGlassHeader(leading: leading, title: title, actions: acciones);

void main() {
  group('NcBrand', () {
    testWidgets('muestra el nombre y, si se pide, el subtítulo',
        (tester) async {
      await tester.pumpWidget(_app(_marca('Cultura viva')));
      expect(find.text('Nariño Cultura'), findsOneWidget);
      expect(find.text('Cultura viva'), findsOneWidget);
    });

    testWidgets('sin subtítulo solo muestra el nombre', (tester) async {
      await tester.pumpWidget(_app(NcBrand(key: UniqueKey())));
      expect(find.text('Nariño Cultura'), findsOneWidget);
      expect(find.text('Cultura viva'), findsNothing);
    });
  });

  testWidgets('NcSerpentina dibuja una franja del tamaño pedido',
      (tester) async {
    await tester
        .pumpWidget(_app(NcSerpentina(width: 80, height: 6, key: UniqueKey())));
    expect(tester.getSize(find.byType(NcSerpentina)), const Size(80, 6));
  });

  group('NcGlassHeader', () {
    testWidgets('con contenido a la izquierda y título muestra ambos y las '
        'acciones', (tester) async {
      await tester.pumpWidget(covbApp(
        Scaffold(
          appBar: _header(const Icon(Icons.arrow_back), const Text('Mis obras'),
              const [Icon(Icons.search), Icon(Icons.share)]),
        ),
        theme: AppTheme.light,
      ));
      expect(find.byIcon(Icons.arrow_back), findsOneWidget);
      expect(find.text('Mis obras'), findsOneWidget);
      expect(find.byIcon(Icons.search), findsOneWidget);
      expect(find.byIcon(Icons.share), findsOneWidget);
      expect(find.byType(NcBrand), findsNothing);
    });

    testWidgets('sin título muestra la marca', (tester) async {
      await tester.pumpWidget(covbApp(
        Scaffold(appBar: NcGlassHeader(key: UniqueKey())),
        theme: AppTheme.light,
      ));
      expect(find.byType(NcBrand), findsOneWidget);
    });
  });

  group('NcPressable', () {
    double escala(WidgetTester tester) =>
        tester.widget<AnimatedScale>(find.byType(AnimatedScale)).scale;

    testWidgets('se encoge al tocar y vuelve al soltar', (tester) async {
      var toques = 0;
      await tester.pumpWidget(_app(NcPressable(
        pressedScale: 0.9,
        onTap: () => toques++,
        child: const SizedBox(width: 80, height: 40),
      )));
      final gesto = await tester.startGesture(
          tester.getCenter(find.byType(NcPressable)));
      await tester.pump();
      expect(escala(tester), 0.9);
      await gesto.up();
      await tester.pump();
      expect(escala(tester), 1);
      expect(toques, 1);
    });

    testWidgets('si el toque se cancela vuelve a su tamaño sin tocar',
        (tester) async {
      var toques = 0;
      await tester.pumpWidget(_app(NcPressable(
        pressedScale: 0.9,
        onTap: () => toques++,
        child: const SizedBox(width: 80, height: 40),
      )));
      final gesto = await tester.startGesture(
          tester.getCenter(find.byType(NcPressable)));
      await tester.pump();
      expect(escala(tester), 0.9);
      await gesto.cancel();
      await tester.pump();
      expect(escala(tester), 1);
      expect(toques, 0);
    });
  });
}
