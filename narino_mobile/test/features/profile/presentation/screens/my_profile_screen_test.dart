import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/marketplace/presentation/providers/favorites_provider.dart';
import 'package:narino_cultura/features/profile/presentation/providers/profile_provider.dart';
import 'package:narino_cultura/features/profile/presentation/screens/my_profile_screen.dart';

import '../../../../support/test_helpers.dart';
import '../../../../support/pautas_accesibilidad.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';

void main() {
  setUpAll(ensureApiClientInitialized);

  // MO-WT-09
  testWidgets(
      'MyProfileScreen muestra las opciones principales del menú (rol artista)',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      wrap(
        const MyProfileScreen(),
        overrides: [
          myProfileProvider.overrideWith((_) => NoOpProfileNotifier()),
          favoritesProvider.overrideWith((_) => NoOpFavoritesNotifier()),
          currentUserRoleProvider.overrideWith((ref) async => 'artista'),
        ],
      ),
    );
    await tester.pumpAndSettle();

    // "Mis obras" y "Mis ventas" solo se muestran para artista/admin; el portafolio ya no existe.
    expect(find.text('Mis obras'), findsOneWidget);
    expect(find.text('Mis ventas'), findsOneWidget);
    expect(find.text('Mi portafolio'), findsNothing);
    // La lista se construye de forma perezosa: se desplaza hasta la opción.
    await tester.scrollUntilVisible(find.text('Siguiendo'), 200);
    expect(find.text('Siguiendo'), findsOneWidget);
  });

  // MO-WT-10
  testWidgets('MyProfileScreen muestra las opciones de favoritos y compras',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      wrap(
        const MyProfileScreen(),
        overrides: [
          myProfileProvider.overrideWith((_) => NoOpProfileNotifier()),
          favoritesProvider.overrideWith((_) => NoOpFavoritesNotifier()),
          currentUserRoleProvider.overrideWith((ref) async => null),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Mis favoritos'), findsOneWidget);
    expect(find.text('Mis compras'), findsOneWidget);
  });

  // RNF09 (a): perfil de artista, sobre el fondo del shell
  testWidgets('cumple las pautas de accesibilidad en claro y oscuro', (tester) async {
    await expectPautasAccesibilidad(tester, (tema) async {
      await tester.pumpWidget(wrap(
        NcFondoCarnaval(child: MyProfileScreen(key: UniqueKey())),
        theme: tema,
        overrides: [
          myProfileProvider.overrideWith((_) => NoOpProfileNotifier()),
          favoritesProvider.overrideWith((_) => NoOpFavoritesNotifier()),
          currentUserRoleProvider.overrideWith((ref) async => 'artista'),
        ],
      ));
      await tester.pumpAndSettle();
    });
  });
}
