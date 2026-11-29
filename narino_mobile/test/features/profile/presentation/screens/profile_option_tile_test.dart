import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/nc_theme.dart';
import 'package:narino_cultura/features/profile/presentation/screens/my_profile_screen/funciones_proximas.dart';
import 'package:narino_cultura/features/profile/presentation/screens/my_profile_screen/profile_option_tile.dart';
import 'package:narino_cultura/features/profile/presentation/screens/my_profile_screen/profile_activity_section.dart';

import '../../../../support/profile_pump.dart';
import '../../../../support/test_helpers.dart';

Widget _tile(BuildContext context,
        {int badge = 0,
        bool proximamente = false,
        bool danger = false,
        VoidCallback? onTap}) =>
    ProfileOptionTile(
      icon: Icons.star,
      accent: context.nc.azulA,
      title: 'Titulo',
      subtitle: 'Subtitulo',
      badge: badge,
      proximamente: proximamente,
      danger: danger,
      onTap: onTap ?? () {},
    );

void main() {
  testWidgets('sin extras muestra el chevron y responde al toque',
      (tester) async {
    var taps = 0;
    await tester.pumpWidget(wrap(Scaffold(
      body: Builder(builder: (c) => _tile(c, onTap: () => taps++)),
    )));

    expect(find.byIcon(Icons.chevron_right_rounded), findsOneWidget);
    await tester.tap(find.text('Titulo'));
    expect(taps, 1);
  });

  testWidgets('con insignia muestra el número en lugar del chevron',
      (tester) async {
    await tester.pumpWidget(wrap(Scaffold(
      body: Builder(builder: (c) => _tile(c, badge: 5)),
    )));

    expect(find.text('5'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right_rounded), findsNothing);
  });

  testWidgets('"próximamente" muestra "Pronto" y lo indica en semántica',
      (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(wrap(Scaffold(
      body: Builder(builder: (c) => _tile(c, proximamente: true, badge: 3)),
    )));

    expect(find.text('Pronto'), findsOneWidget);
    // Pronto tiene prioridad sobre la insignia.
    expect(find.text('3'), findsNothing);
    expect(find.bySemanticsLabel('Titulo. Subtitulo. Próximamente'),
        findsOneWidget);
    handle.dispose();
  });

  testWidgets('el modo peligro se dibuja', (tester) async {
    await tester.pumpWidget(wrap(Scaffold(
      body: Builder(builder: (c) => _tile(c, danger: true)),
    )));

    expect(find.text('Titulo'), findsOneWidget);
  });

  testWidgets('la sección de actividad muestra la insignia de favoritos',
      (tester) async {
    await pumpProfileRouted(tester, const Scaffold(
      body: SingleChildScrollView(child: ProfileActivitySection(favoritos: 4)),
    ));

    expect(find.text('4'), findsOneWidget);
  });

  testWidgets('avisarProximamente reemplaza el aviso anterior', (tester) async {
    await tester.pumpWidget(wrap(Scaffold(
      body: Builder(
        builder: (c) => Column(children: [
          TextButton(
              onPressed: () => avisarProximamente(c, 'Una función'),
              child: const Text('A')),
          TextButton(
              onPressed: () => avisarProximamente(c, 'Otra función'),
              child: const Text('B')),
        ]),
      ),
    )));

    await tester.tap(find.text('A'));
    await tester.pump();
    expect(find.textContaining('Una función estará disponible'),
        findsOneWidget);

    await tester.tap(find.text('B'));
    await tester.pump();
    expect(find.textContaining('Otra función estará disponible'),
        findsOneWidget);
    expect(find.textContaining('Una función estará'), findsNothing);
  });

  test('las funciones próximas son portafolio, correo y sesiones', () {
    expect(kFuncionesProximas, {'portafolio', 'correo', 'sesiones'});
  });
}
