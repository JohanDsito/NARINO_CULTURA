import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/nc_theme.dart';
import 'package:narino_cultura/features/profile/presentation/screens/my_profile_screen/profile_option_tile.dart';
import 'package:narino_cultura/features/profile/presentation/screens/my_profile_screen/profile_activity_section.dart';

import '../../../../support/profile_pump.dart';
import '../../../../support/test_helpers.dart';

Widget _tile(BuildContext context,
        {int badge = 0,
        bool danger = false,
        VoidCallback? onTap}) =>
    ProfileOptionTile(
      icon: Icons.star,
      accent: context.nc.azulA,
      title: 'Titulo',
      subtitle: 'Subtitulo',
      badge: badge,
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
}
