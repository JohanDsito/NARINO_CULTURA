import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/features/artists/presentation/screens/artists_screen/artistas_buscador.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen/catalog_search_field.dart';
import 'package:narino_cultura/features/events/presentation/screens/events_screen/eventos_buscador.dart';
import 'package:narino_cultura/features/musicians/presentation/screens/musicians_screen/musicos_buscador.dart';

/// V-0034: el texto de ayuda de cada buscador cabe entero en un celular de 360 px, también con el texto grande de
/// accesibilidad (escala 1.3). Antes, Artistas mostraba «Buscar por nombre, disciplina, ciudad u ofi…».
void main() {
  final buscadores = <(String, Widget Function(TextEditingController))>[
    ('Buscar artistas', (c) => ArtistasBuscador(controller: c, onChanged: (_) {}, onClear: () {})),
    ('Buscar músicos', (c) => MusicosBuscador(controller: c, onChanged: (_) {}, onClear: () {})),
    ('Buscar obras', (c) => CatalogSearchField(controller: c, onChanged: (_) {}, onClear: () {})),
    ('Buscar eventos', (c) => EventosBuscador(controller: c, onChanged: (_) {}, onClear: () {})),
  ];

  for (final escala in [1.0, 1.3]) {
    for (final (ayuda, buscador) in buscadores) {
      testWidgets('«$ayuda» cabe en 360 px con la escala $escala', (tester) async {
        tester.view
          ..physicalSize = const Size(360, 800)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final controlador = TextEditingController();
        addTearDown(controlador.dispose);
        await tester.pumpWidget(MaterialApp(
          theme: AppTheme.light,
          home: MediaQuery(
            data: MediaQueryData(size: const Size(360, 800), textScaler: TextScaler.linear(escala)),
            // Los buscadores van con 16 px de margen a cada lado en sus pantallas
            child: Scaffold(body: Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: buscador(controlador))),
          ),
        ));
        final texto = tester.renderObject<RenderParagraph>(find.text(ayuda));
        expect(texto.didExceedMaxLines, isFalse, reason: '«$ayuda» se corta con la escala $escala');
      });
    }
  }
}
