import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:narino_cultura/shared/widgets/dialogs/confirmar_accion.dart';
import 'package:narino_cultura/shared/widgets/dialogs/elegir_origen_foto.dart';

import '../../../support/covb_app.dart';

void main() {
  group('confirmarAccion', () {
    Future<void> abrir(
      WidgetTester tester, {
      bool peligro = false,
      String cancelar = 'Cancelar',
    }) async {
      await tester.pumpWidget(covbApp(Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => confirmarAccion(
              context,
              titulo: '¿Seguro?',
              mensaje: 'No se puede deshacer.',
              confirmar: 'Sí, borrar',
              cancelar: cancelar,
              peligro: peligro,
            ),
            child: const Text('abrir'),
          ),
        ),
      )));
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
    }

    testWidgets('muestra título, mensaje y ambos botones', (tester) async {
      await abrir(tester);
      expect(find.text('¿Seguro?'), findsOneWidget);
      expect(find.text('No se puede deshacer.'), findsOneWidget);
      expect(find.text('Sí, borrar'), findsOneWidget);
      expect(find.text('Cancelar'), findsOneWidget);
    });

    testWidgets('confirmar devuelve true (botón de texto)', (tester) async {
      bool? r;
      await tester.pumpWidget(covbApp(Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => r = await confirmarAccion(context,
                titulo: 't', mensaje: 'm', confirmar: 'Aceptar'),
            child: const Text('abrir'),
          ),
        ),
      )));
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      expect(find.byType(FilledButton), findsNothing);
      await tester.tap(find.text('Aceptar'));
      await tester.pumpAndSettle();
      expect(r, isTrue);
    });

    testWidgets('con peligro el botón de confirmar es relleno', (tester) async {
      await abrir(tester, peligro: true);
      expect(find.widgetWithText(FilledButton, 'Sí, borrar'), findsOneWidget);
    });

    testWidgets('cancelar devuelve false y admite otro texto', (tester) async {
      bool? r;
      await tester.pumpWidget(covbApp(Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => r = await confirmarAccion(context,
                titulo: 't',
                mensaje: 'm',
                confirmar: 'Sí',
                cancelar: 'Mejor no',
                peligro: true),
            child: const Text('abrir'),
          ),
        ),
      )));
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mejor no'));
      await tester.pumpAndSettle();
      expect(r, isFalse);
    });

    testWidgets('cerrar tocando fuera cuenta como false', (tester) async {
      bool? r;
      await tester.pumpWidget(covbApp(Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async => r = await confirmarAccion(context,
                titulo: 't', mensaje: 'm', confirmar: 'Sí'),
            child: const Text('abrir'),
          ),
        ),
      )));
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(r, isFalse);
    });
  });

  group('elegirOrigenFoto', () {
    Future<void> abrir(WidgetTester tester, void Function(ImageSource?) alCerrar,
        {bool video = false, String? aviso}) async {
      await tester.pumpWidget(covbApp(Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                alCerrar(await elegirOrigenFoto(context, video: video, aviso: aviso)),
            child: const Text('abrir'),
          ),
        ),
      )));
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
    }

    testWidgets('para un video, la cámara dice "Grabar un video"', (tester) async {
      ImageSource? r;
      await abrir(tester, (v) => r = v, video: true);
      expect(find.text('Tomar una foto'), findsNothing);
      await tester.tap(find.text('Grabar un video'));
      await tester.pumpAndSettle();
      expect(r, ImageSource.camera);
    });

    testWidgets('con aviso, dice arriba qué formatos y qué peso se pueden subir', (tester) async {
      await abrir(tester, (_) {}, aviso: 'JPEG, PNG, WebP o HEIC, de hasta 10 MB.');
      expect(find.text('JPEG, PNG, WebP o HEIC, de hasta 10 MB.'), findsOneWidget);
    });

    testWidgets('galería devuelve ImageSource.gallery', (tester) async {
      ImageSource? r;
      await abrir(tester, (v) => r = v);
      await tester.tap(find.text('Elegir de la galería'));
      await tester.pumpAndSettle();
      expect(r, ImageSource.gallery);
    });

    testWidgets('cámara devuelve ImageSource.camera', (tester) async {
      ImageSource? r;
      await abrir(tester, (v) => r = v);
      await tester.tap(find.text('Tomar una foto'));
      await tester.pumpAndSettle();
      expect(r, ImageSource.camera);
    });

    testWidgets('cerrar sin elegir devuelve null', (tester) async {
      ImageSource? r = ImageSource.camera;
      await abrir(tester, (v) => r = v);
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(r, isNull);
    });
  });
}
