import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/features/profile/domain/profile_model.dart';
import 'package:narino_cultura/features/profile/presentation/screens/edit_profile_screen/edit_profile_header.dart';
import 'package:narino_cultura/features/profile/presentation/screens/following_screen/following_tile.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';

/// Un PNG de 1 × 1, para no depender de la red.
final _png = MemoryImage(Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52, 0x00, 0x00, 0x00, 0x01,
  0x00, 0x00, 0x00, 0x01, 0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4, 0x89, 0x00, 0x00, 0x00, 0x0D, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0xF8, 0xCF, 0xC0, 0xF0, 0x1F, 0x00, 0x05, 0x00, 0x01, 0xFF, 0x89, 0x99, 0x3D, 0x1D, 0x00, 0x00,
  0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
]));

Widget _app(Widget hijo) => MaterialApp(theme: AppTheme.light, home: Scaffold(body: Center(child: hijo)));

void main() {
  group('NcFotoAmpliable (V-0034)', () {
    testWidgets('sin foto no hace nada ni se anuncia como botón', (tester) async {
      await tester.pumpWidget(_app(const NcFotoAmpliable(imagen: null, nombre: 'Ana', child: Text('A'))));
      await tester.tap(find.text('A'));
      await tester.pumpAndSettle();
      expect(find.byType(NcVisorFoto), findsNothing);
      expect(find.bySemanticsLabel('Ver foto de perfil de Ana'), findsNothing);
    });

    testWidgets('con foto se anuncia y abre el visor, que se cierra con la X', (tester) async {
      await tester.pumpWidget(_app(NcFotoAmpliable(imagen: _png, nombre: 'Ana', child: const Text('A'))));
      expect(find.bySemanticsLabel('Ver foto de perfil de Ana'), findsOneWidget);
      await tester.tap(find.text('A'));
      await tester.pumpAndSettle();
      expect(find.byType(NcVisorFoto), findsOneWidget);
      expect(find.bySemanticsLabel('Foto de perfil de Ana'), findsOneWidget);
      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();
      expect(find.byType(NcVisorFoto), findsNothing);
    });
  });

  group('NcVisorFoto', () {
    Future<void> abrir(WidgetTester tester) async {
      await tester.pumpWidget(_app(Builder(
        builder: (context) => TextButton(
          onPressed: () => NcVisorFoto.abrir(context, imagen: _png, nombre: 'Ana'),
          child: const Text('abrir'),
        ),
      )));
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
    }

    double escala(WidgetTester tester) =>
        tester.widget<InteractiveViewer>(find.byType(InteractiveViewer)).transformationController!.value.getMaxScaleOnAxis();

    testWidgets('doble toque amplía y otro doble toque vuelve', (tester) async {
      await abrir(tester);
      final centro = tester.getCenter(find.byType(InteractiveViewer));
      await tester.tapAt(centro);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(centro);
      await tester.pumpAndSettle();
      expect(escala(tester), closeTo(2.5, 0.01));
      await tester.tapAt(centro);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(centro);
      await tester.pumpAndSettle();
      expect(escala(tester), closeTo(1, 0.01));
    });

    testWidgets('deslizar poco hacia abajo no cierra; deslizar más, sí', (tester) async {
      await abrir(tester);
      await tester.drag(find.byType(InteractiveViewer), const Offset(0, 60));
      await tester.pumpAndSettle();
      expect(find.byType(NcVisorFoto), findsOneWidget);
      await tester.drag(find.byType(InteractiveViewer), const Offset(0, 300));
      await tester.pumpAndSettle();
      expect(find.byType(NcVisorFoto), findsNothing);
    });

    testWidgets('ampliada, deslizar mueve la foto y no cierra el visor', (tester) async {
      await abrir(tester);
      final centro = tester.getCenter(find.byType(InteractiveViewer));
      await tester.tapAt(centro);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(centro);
      await tester.pumpAndSettle();
      await tester.drag(find.byType(InteractiveViewer), const Offset(0, 300));
      await tester.pumpAndSettle();
      expect(find.byType(NcVisorFoto), findsOneWidget);
    });
  });

  group('donde está la foto', () {
    testWidgets('en el directorio, la tarjeta abre el perfil y la foto la abre en grande', (tester) async {
      final perfil = ProfileModel.fromJson({
        'slug': 'ana',
        'artistic_name': 'Ana',
        'discipline': 'Pintura',
        'profile_image_url': 'https://cdn.example.com/ana.jpg',
      });
      final router = GoRouter(routes: [
        GoRoute(path: '/', builder: (_, __) => Scaffold(body: FollowingTile(perfil: perfil))),
        GoRoute(path: '/artistas/:id', builder: (_, s) => Text('perfil ${s.pathParameters['id']}')),
      ]);
      await tester.pumpWidget(MaterialApp.router(theme: AppTheme.light, routerConfig: router));
      expect(find.bySemanticsLabel('Ver foto de perfil de Ana'), findsOneWidget);
      expect(find.bySemanticsLabel('Ana, Pintura'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Ver foto de perfil de Ana'));
      await tester.pumpAndSettle();
      expect(find.byType(NcVisorFoto), findsOneWidget);
      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ana'));
      await tester.pumpAndSettle();
      expect(find.text('perfil ana'), findsOneWidget);
    });

    testWidgets('en «Editar perfil», la cámara cambia la foto y la foto se abre en grande; sin foto, tocarla la cambia',
        (tester) async {
      var cambios = 0;
      final nombre = TextEditingController(text: 'Ana');
      addTearDown(nombre.dispose);
      Future<void> pintar(String? url) => tester.pumpWidget(_app(EditProfileHeader(
            nombre: nombre,
            disciplina: 'Pintura',
            foto: null,
            fotoUrl: url,
            onFoto: () => cambios++,
          )));

      await pintar('https://cdn.example.com/ana.jpg');
      await tester.tap(find.byIcon(Icons.photo_camera_rounded));
      expect(cambios, 1);
      await tester.tap(find.bySemanticsLabel('Ver foto de perfil de Ana'));
      await tester.pumpAndSettle();
      expect(find.byType(NcVisorFoto), findsOneWidget);
      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();

      await pintar(null);
      expect(find.bySemanticsLabel('Ver foto de perfil de Ana'), findsNothing);
      await tester.tap(find.text('A'));
      expect(cambios, 2);
    });
  });
}
