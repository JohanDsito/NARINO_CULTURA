import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_model.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_state.dart';
import 'package:narino_cultura/features/artworks/presentation/providers/artwork_provider.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen/filtros_sheet.dart';

import '../../../../support/covb_app.dart';
import '../../../../support/covb_artwork_notifier.dart';

void main() {
  late CovbArtworkNotifier notifier;

  Future<void> abrir(WidgetTester tester, ArtworkState state) async {
    notifier = CovbArtworkNotifier(state);
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(covbApp(
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              builder: (_) => FiltrosSheet(state: state),
            ),
            child: const Text('abrir'),
          ),
        ),
      ),
      overrides: [
        artworkProvider.overrideWith((_) => notifier),
        categoriesProvider.overrideWith((ref) async => const [
              CategoryModel(id: 1, name: 'Pintura', slug: 'p'),
              CategoryModel(id: 2, name: 'Escultura', slug: 'e'),
            ]),
      ],
    ));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
  }

  testWidgets('sin filtros activos no ofrece Limpiar', (tester) async {
    await abrir(tester, const ArtworkState());
    expect(find.text('Filtros'), findsOneWidget);
    expect(find.text('Limpiar'), findsNothing);
    expect(find.text('Más recientes'), findsOneWidget);
    expect(find.text('Pintura'), findsOneWidget);
  });

  testWidgets('Ver resultados sin cambios aplica los valores por defecto',
      (tester) async {
    await abrir(tester, const ArtworkState());
    await tester.tap(find.text('Ver resultados'));
    await tester.pumpAndSettle();
    expect(notifier.llamadas, ['aplicarFiltros:null|null|null|null|fecha']);
    expect(find.text('Ver resultados'), findsNothing, reason: 'se cerró');
  });

  testWidgets('elegir orden, categoría, técnica y precios los aplica',
      (tester) async {
    await abrir(tester, const ArtworkState());
    await tester.tap(find.text('Menor precio'));
    await tester.tap(find.text('Escultura'));
    await tester.pump();

    await tester.tap(find.byType(DropdownButtonFormField<String?>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tamo').last);
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Mínimo'), '1000');
    await tester.enterText(find.widgetWithText(TextField, 'Máximo'), '5000');
    await tester.tap(find.text('Ver resultados'));
    await tester.pumpAndSettle();

    expect(
        notifier.llamadas, ['aplicarFiltros:2|Tamo|1000.0|5000.0|precio_asc']);
  });

  testWidgets('elegir Todas quita la categoría', (tester) async {
    await abrir(tester, const ArtworkState(categoriaFiltro: '1'));
    await tester.tap(find.text('Todas'));
    await tester.pump();
    await tester.tap(find.text('Ver resultados'));
    await tester.pumpAndSettle();
    expect(notifier.llamadas.single, startsWith('aplicarFiltros:null|'));
  });

  testWidgets('precarga los filtros vigentes y Limpiar los quita',
      (tester) async {
    await abrir(
      tester,
      const ArtworkState(
        categoriaFiltro: '1',
        tecnicaFiltro: 'Óleo',
        precioMinFiltro: 2000,
        precioMaxFiltro: 9000,
        ordenarPor: 'precio_desc',
      ),
    );
    expect(find.widgetWithText(TextField, '2000'), findsOneWidget);
    expect(find.widgetWithText(TextField, '9000'), findsOneWidget);
    expect(find.text('Óleo'), findsOneWidget);
    await tester.tap(find.text('Limpiar'));
    await tester.pumpAndSettle();
    expect(notifier.llamadas, ['limpiarFiltrosPanel']);
  });

  testWidgets('un mínimo mayor que el máximo muestra error y no aplica',
      (tester) async {
    await abrir(tester, const ArtworkState());
    await tester.enterText(find.widgetWithText(TextField, 'Mínimo'), '9000');
    await tester.enterText(find.widgetWithText(TextField, 'Máximo'), '100');
    await tester.tap(find.text('Ver resultados'));
    await tester.pump();
    expect(find.text('El mínimo no puede ser mayor que el máximo'),
        findsOneWidget);
    expect(notifier.llamadas, isEmpty);

    // Al corregir, el error desaparece.
    await tester.enterText(find.widgetWithText(TextField, 'Máximo'), '90000');
    await tester.pump();
    expect(
        find.text('El mínimo no puede ser mayor que el máximo'), findsNothing);
  });

  testWidgets('solo acepta dígitos en los campos de precio', (tester) async {
    await abrir(tester, const ArtworkState());
    await tester.enterText(find.widgetWithText(TextField, 'Mínimo'), '12ab3');
    await tester.pump();
    expect(find.widgetWithText(TextField, '123'), findsOneWidget);
  });
}
