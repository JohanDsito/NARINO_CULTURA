import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:narino_cultura/features/portfolio/presentation/providers/portfolio_provider.dart';
import 'package:narino_cultura/features/portfolio/presentation/screens/my_portfolio_screen.dart';

import '../../support/cobd_harness.dart';
import '../../support/cobd_portafolio.dart';
import '../../support/desmontable.dart';
import '../../support/firmas_archivo.dart';
import '../../support/profile_fake_image_picker.dart';
import 'package:narino_cultura/core/constants/limites.dart';
import '../../support/largo_campo.dart';

void main() {
  late CobdRepoPortafolio repo;
  const mb = 1024 * 1024;
  final mural = cobdElemento();
  final taller = cobdElemento(
      id: 'p2', esVideo: true, titulo: 'Taller en vivo', descripcion: '', url: 'https://img.test/t.mp4');

  Future<void> abrir(WidgetTester tester,
      {int bytes = 64, List<int>? firma, Future<void>? puertaBytes, ValueNotifier<bool>? visible}) async {
    cobdPantalla(tester, alto: 1600);
    await tester.pumpWidget(cobdApp(
      // Con una llave nueva el constructor se ejecuta en la prueba (const no lo ejecuta)
      desmontable(visible ?? ValueNotifier(true), MyPortfolioScreen(key: UniqueKey())),
      overrides: [
        portfolioRepositoryProvider.overrideWithValue(repo),
        leerBytesArchivoProvider.overrideWithValue((archivo) async {
          if (puertaBytes != null) await puertaBytes;
          // Como un archivo real, empieza con la firma de su formato (la app la revisa)
          return archivoCon(firma ?? (archivo.path.endsWith('.mp4') ? firmaMp4 : firmaPng), bytes);
        }),
      ],
    ));
    await tester.pumpAndSettle();
  }

  Future<void> agregar(WidgetTester tester, {required String tipo, required String origen}) async {
    await tester.tap(find.text('Agregar foto o video'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, tipo));
    await tester.pumpAndSettle();
    await tester.tap(find.text(origen));
    await tester.pumpAndSettle();
  }

  Future<void> llenarYGuardar(WidgetTester tester, String titulo, {String descripcion = ''}) async {
    await tester.enterText(find.widgetWithText(TextFormField, 'Título'), titulo);
    await tester.enterText(find.widgetWithText(TextFormField, 'Descripción (opcional)'), descripcion);
    await tester.tap(find.text('Guardar'));
    await tester.pumpAndSettle();
  }

  Future<void> menu(WidgetTester tester, String titulo, String opcion) async {
    await tester.tap(find.byTooltip('Opciones de «$titulo»'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(opcion));
    await tester.pumpAndSettle();
  }

  IconButton boton(WidgetTester tester, String tooltip) =>
      tester.widget<IconButton>(find.ancestor(of: find.byTooltip(tooltip), matching: find.byType(IconButton)));

  setUp(() => repo = CobdRepoPortafolio(mios: [mural, taller]));

  testWidgets('muestra cada elemento con su tipo y solo deja mover lo que se puede', (tester) async {
    await abrir(tester);
    expect(find.text('Fotos y videos'), findsOneWidget);
    expect(find.text('Mural del Carnaval'), findsOneWidget);
    expect(find.text('Foto'), findsOneWidget);
    expect(find.text('Video'), findsOneWidget);
    expect(find.text('Pasto, 2025'), findsOneWidget);
    expect(boton(tester, 'Subir «Mural del Carnaval»').onPressed, isNull);
    expect(boton(tester, 'Bajar «Mural del Carnaval»').onPressed, isNotNull);
    expect(boton(tester, 'Bajar «Taller en vivo»').onPressed, isNull);
  });

  testWidgets('sin elementos lo explica', (tester) async {
    repo.mios = [];
    await abrir(tester);
    expect(find.text('Todavía no has subido fotos ni videos'), findsOneWidget);
  });

  testWidgets('si no carga, lo dice y Reintentar vuelve a pedir la lista', (tester) async {
    repo.errorLista = 'Sin conexión.';
    await abrir(tester);
    expect(find.text('No pudimos cargar tus fotos y videos'), findsOneWidget);
    repo.errorLista = null;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();
    expect(find.text('Mural del Carnaval'), findsOneWidget);
  });

  testWidgets('MO-EXP-02: los datos de un elemento del portafolio corta en los mismos límites que la web', (tester) async {
    installProfileFakeImagePicker(imagePath: '/fotos/retrato.png');
    await abrir(tester);
    await agregar(tester, tipo: 'Foto', origen: 'Elegir de la galería');
    expect(largoDelCampo(tester, 'Título'), Limites.tituloPortafolio);
    expect(largoDelCampo(tester, 'Descripción (opcional)'), Limites.descripcionPortafolio);
  });

  group('agregar', () {
    testWidgets('una foto de la galería, con su título y descripción', (tester) async {
      installProfileFakeImagePicker(imagePath: '/fotos/retrato.png');
      await abrir(tester);
      await agregar(tester, tipo: 'Foto', origen: 'Elegir de la galería');
      expect(find.text('Datos del elemento'), findsOneWidget);

      await llenarYGuardar(tester, '  ', descripcion: 'x');
      expect(find.text('Escribe un título.'), findsOneWidget);
      await llenarYGuardar(tester, ' Retrato ', descripcion: ' Óleo ');

      expect(repo.subidas.single,
          (bytes: 64, nombre: XFile('/fotos/retrato.png').name, titulo: 'Retrato', descripcion: 'Óleo'));
      expect(find.text('Agregamos «Retrato» a tus fotos y videos.'), findsOneWidget);
    });

    testWidgets('un video grabado con la cámara', (tester) async {
      final llamadas = installProfileFakeImagePicker(videoPath: '/videos/taller.mp4');
      await abrir(tester);
      await agregar(tester, tipo: 'Video', origen: 'Grabar un video');
      await llenarYGuardar(tester, 'Taller');

      expect(llamadas.single.method, 'pickVideo');
      expect(repo.subidas.single.nombre, XFile('/videos/taller.mp4').name);
    });

    testWidgets('una foto que pesa más de 10 MB se rechaza antes de subir', (tester) async {
      installProfileFakeImagePicker(imagePath: '/fotos/enorme.png');
      await abrir(tester, bytes: 10 * mb + 1);
      await agregar(tester, tipo: 'Foto', origen: 'Elegir de la galería');

      expect(find.text('La imagen no puede pesar más de 10 MB.'), findsOneWidget);
      expect(find.text('Datos del elemento'), findsNothing);
      expect(repo.subidas, isEmpty);
    });

    testWidgets('un archivo que no es foto ni video, aunque se llame .png, se rechaza antes de subir', (tester) async {
      installProfileFakeImagePicker(imagePath: '/fotos/animada.png');
      await abrir(tester, firma: firmaGif);
      await agregar(tester, tipo: 'Foto', origen: 'Elegir de la galería');

      expect(find.text(Limites.subidaMensajeTipoPortafolio), findsOneWidget);
      expect(find.text('Datos del elemento'), findsNothing);
      expect(repo.subidas, isEmpty);
    });

    testWidgets('cerrar cualquiera de los pasos no sube nada', (tester) async {
      installProfileFakeImagePicker(imagePath: null);
      await abrir(tester);
      // 1. Se cierra la hoja del tipo
      await tester.tap(find.text('Agregar foto o video'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      // 2. Se cierra la hoja del origen
      await tester.tap(find.text('Agregar foto o video'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'Foto'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      // 3. Se cancela la galería
      await agregar(tester, tipo: 'Foto', origen: 'Elegir de la galería');
      expect(find.text('Datos del elemento'), findsNothing);
      // 4. Se cancela el diálogo de datos
      installProfileFakeImagePicker(imagePath: '/fotos/a.png');
      await agregar(tester, tipo: 'Foto', origen: 'Elegir de la galería');
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      expect(repo.subidas, isEmpty);
    });

    testWidgets('si el servidor rechaza, muestra su motivo', (tester) async {
      installProfileFakeImagePicker(imagePath: '/fotos/a.png');
      repo.error = 'Tu portafolio admite hasta 30 elementos.';
      await abrir(tester);
      await agregar(tester, tipo: 'Foto', origen: 'Elegir de la galería');
      await llenarYGuardar(tester, 'Uno más');

      expect(find.text('Tu portafolio admite hasta 30 elementos.'), findsOneWidget);
    });

    testWidgets('si se sale mientras lee el archivo, no pasa nada', (tester) async {
      installProfileFakeImagePicker(imagePath: '/fotos/a.png');
      final puerta = Completer<void>();
      final visible = ValueNotifier(true);
      await abrir(tester, puertaBytes: puerta.future, visible: visible);
      await agregar(tester, tipo: 'Foto', origen: 'Elegir de la galería');

      visible.value = false;
      await tester.pump();
      puerta.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Datos del elemento'), findsNothing);
    });
  });

  group('editar y borrar', () {
    testWidgets('editar arranca con los datos y guarda los nuevos', (tester) async {
      await abrir(tester);
      await menu(tester, 'Mural del Carnaval', 'Editar');
      expect(find.widgetWithText(TextFormField, 'Mural del Carnaval'), findsOneWidget);
      await llenarYGuardar(tester, 'Mural restaurado');

      expect(repo.ediciones.single, (id: 'p1', titulo: 'Mural restaurado', descripcion: ''));
      expect(find.text('Guardamos los cambios.'), findsOneWidget);
    });

    testWidgets('cancelar la edición no cambia nada', (tester) async {
      await abrir(tester);
      await menu(tester, 'Mural del Carnaval', 'Editar');
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(repo.ediciones, isEmpty);
    });

    testWidgets('borrar pide confirmación; "Mantenerlo" no borra y "Sí, borrar" sí', (tester) async {
      await abrir(tester);
      await menu(tester, 'Taller en vivo', 'Borrar');
      expect(find.text('«Taller en vivo» dejará de aparecer en tu perfil. No se puede deshacer.'), findsOneWidget);
      await tester.tap(find.text('Mantenerlo'));
      await tester.pumpAndSettle();
      expect(repo.borrados, isEmpty);

      await menu(tester, 'Taller en vivo', 'Borrar');
      await tester.tap(find.text('Sí, borrar'));
      await tester.pumpAndSettle();
      expect(repo.borrados, ['p2']);
      expect(find.text('Borramos «Taller en vivo».'), findsOneWidget);
    });
  });

  group('ordenar', () {
    testWidgets('bajar el primero manda el orden nuevo', (tester) async {
      await abrir(tester);
      await tester.tap(find.byTooltip('Bajar «Mural del Carnaval»'));
      await tester.pumpAndSettle();
      expect(repo.ordenes.single, ['p2', 'p1']);
      expect(find.text('Guardamos el orden.'), findsOneWidget);
    });

    testWidgets('subir el último también', (tester) async {
      await abrir(tester);
      await tester.tap(find.byTooltip('Subir «Taller en vivo»'));
      await tester.pumpAndSettle();
      expect(repo.ordenes.single, ['p2', 'p1']);
    });

    testWidgets('mientras guarda, no se puede mover nada; si se sale, no pasa nada', (tester) async {
      final puerta = Completer<void>();
      repo.puerta = puerta.future;
      final visible = ValueNotifier(true);
      await abrir(tester, visible: visible);
      await tester.tap(find.byTooltip('Bajar «Mural del Carnaval»'));
      await tester.pump();

      expect(boton(tester, 'Bajar «Mural del Carnaval»').onPressed, isNull);
      expect(boton(tester, 'Subir «Taller en vivo»').onPressed, isNull);

      visible.value = false;
      await tester.pump();
      puerta.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(repo.ordenes, hasLength(1));
    });
  });
}
