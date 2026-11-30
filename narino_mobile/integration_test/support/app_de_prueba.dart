import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/app.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';

import 'espera.dart';

/// Monta la app en cada prueba sin volver a llamar a `main()`.
///
/// `prepararArranque()` corre una sola vez en `setUpAll` (inicializa
/// `ApiClient`, que no se puede inicializar dos veces). Cada prueba monta un
/// `ProviderScope` nuevo: el router y todo el estado empiezan limpios.
class AppDePrueba {
  AppDePrueba._();

  /// Monta la app y espera a que se vea [pantalla] (por ejemplo, la de login).
  static Future<void> abrir(WidgetTester tester, Finder pantalla) async {
    // La llave nueva obliga a crear un ProviderScope nuevo: con la misma, Flutter
    // reusaría el de la prueba anterior y su estado.
    await tester.pumpWidget(
      ProviderScope(key: UniqueKey(), child: const NarinoCulturaApp()),
    );
    await Espera.hasta(tester, pantalla);
  }

  /// Toca una pestaña de la barra inferior y espera a que se vea [pantalla].
  static Future<void> irA(
    WidgetTester tester,
    String pestana,
    Finder pantalla,
  ) async {
    await tester.tap(find.descendant(
      of: find.byType(NcTabBar),
      matching: find.text(pestana),
    ));
    await Espera.hasta(tester, pantalla);
  }

  /// Desplaza [pantalla] hasta que se construya [finder].
  /// Las listas y grillas solo construyen lo cercano a la vista: lo que está
  /// más abajo no existe en el árbol hasta desplazarse.
  /// Con [eje] `AxisDirection.right` desplaza una fila horizontal (los chips).
  static Future<void> desplazarHasta(
    WidgetTester tester,
    Finder finder,
    Finder pantalla, {
    AxisDirection eje = AxisDirection.down,
  }) async {
    await tester.scrollUntilVisible(
      finder,
      300,
      maxScrolls: 60,
      scrollable: find
          .descendant(
            of: pantalla,
            matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == eje,
            ),
          )
          .first,
    );
  }

  /// Lleva [finder] al centro de la vista si hace falta y lo toca.
  ///
  /// Al centro y no al borde: arriba lo taparía el encabezado de vidrio fijo y
  /// abajo la barra de pestañas, y el toque caería en ellos.
  static Future<void> tocar(WidgetTester tester, Finder finder) async {
    await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
    await tester.pump();
    await tester.tap(finder);
  }
}
