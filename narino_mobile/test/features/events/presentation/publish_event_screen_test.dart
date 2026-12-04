import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/events/domain/error_afiche.dart';
import 'package:narino_cultura/features/events/domain/event_suggestion.dart';
import 'package:narino_cultura/features/events/presentation/providers/events_provider.dart';
import 'package:narino_cultura/features/events/presentation/screens/publish_event_screen.dart';

import '../../../support/cobd_eventos.dart';
import '../../../support/cobd_harness.dart';
import '../../../support/desmontable.dart';
import '../../../support/profile_fake_image_picker.dart';
import 'package:narino_cultura/core/constants/limites.dart';
import '../../../support/largo_campo.dart';

void main() {
  late CobdRepoEventos repo;

  Future<void> abrir(WidgetTester tester,
      {String? rol = 'artista', ValueNotifier<bool>? visible}) async {
    cobdPantalla(tester, alto: 2200);
    await tester.pumpWidget(cobdApp(
      desmontable(visible ?? ValueNotifier(true), const PublishEventScreen()),
      destinos: ['/events'],
      overrides: [
        eventsRepositoryProvider.overrideWithValue(repo),
        leerBytesFotoProvider
            .overrideWithValue((foto) async => Uint8List.fromList(List.filled(64, 7))),
        currentUserRoleProvider.overrideWith((ref) async => rol),
      ],
    ));
    await tester.pumpAndSettle();
  }

  /// Elige fecha (hoy) y hora (19:00 por defecto) con los diálogos nativos.
  Future<void> elegirFecha(WidgetTester tester) async {
    await tester.tap(find.text('Elegir fecha y hora'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
  }

  Future<void> llenar(WidgetTester tester) async {
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Nombre del evento'), 'Noche de Sones');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Lugar'), 'Teatro Imperial');
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Descripción (opcional)'),
        'Música del Pacífico');
  }

  setUp(() => repo = CobdRepoEventos());

  testWidgets('MO-EXP-02: publicar evento corta en los mismos límites que la web', (tester) async {
    await abrir(tester);
    expect(largoDelCampo(tester, 'Nombre del evento'), Limites.nombreEvento);
    expect(largoDelCampo(tester, 'Lugar'), Limites.lugarEvento);
    expect(largoDelCampo(tester, 'Descripción (opcional)'), Limites.descripcionEvento);
    expect(largoDelCampo(tester, 'Enlace para comprar entradas'), Limites.enlaceEntradas);
  });

  testWidgets('un artista ve que su evento quedará como borrador',
      (tester) async {
    await abrir(tester, rol: 'artista');
    expect(find.textContaining('Tu evento se guardará como borrador'),
        findsOneWidget);
    expect(find.text('Guardar borrador'), findsOneWidget);
    expect(find.text('Publicar en la agenda'), findsNothing);
  });

  testWidgets('un gestor publica directo y no ve el aviso de borrador',
      (tester) async {
    await abrir(tester, rol: 'gestor');
    expect(find.textContaining('Tu evento se guardará como borrador'),
        findsNothing);
    expect(find.text('Publicar en la agenda'), findsOneWidget);
  });

  testWidgets('enviar vacío marca los campos obligatorios y no llama al '
      'servidor', (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Guardar borrador'));
    await tester.pumpAndSettle();

    expect(find.text('Ponle un nombre al evento'), findsOneWidget);
    expect(find.text('Indica dónde será'), findsOneWidget);
    expect(find.text('Elige cuándo empieza'), findsOneWidget);
    expect(repo.publicados, isEmpty);
  });

  testWidgets('con datos válidos pero sin fecha pide elegir cuándo empieza',
      (tester) async {
    await abrir(tester);
    await llenar(tester);
    await tester.tap(find.text('Guardar borrador'));
    await tester.pumpAndSettle();

    expect(find.text('Elige cuándo empieza'), findsOneWidget);
    expect(find.text('Ponle un nombre al evento'), findsNothing);
    expect(repo.publicados, isEmpty);
  });

  testWidgets('un artista guarda su borrador y vuelve a la agenda',
      (tester) async {
    await abrir(tester, rol: 'artista');
    await llenar(tester);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Taller'));
    await tester.pump();
    await elegirFecha(tester);
    await tester.tap(find.widgetWithText(ChoiceChip, '3 h'));
    await tester.pump();
    expect(find.text('Termina a las 22:00'), findsOneWidget);

    await tester.tap(find.text('Guardar borrador'));
    await tester.pumpAndSettle();

    final p = repo.publicados.single;
    expect(p['nombre'], 'Noche de Sones');
    expect(p['tipo'], 'taller');
    expect(p['lugar'], 'Teatro Imperial');
    expect(p['descripcion'], 'Música del Pacífico');
    expect(p['isPublished'], isFalse);
    expect(p['duracion'], const Duration(hours: 3));
    final ahora = DateTime.now();
    expect((p['fecha'] as String).startsWith(
        '${ahora.year.toString().padLeft(4, '0')}-'
        '${ahora.month.toString().padLeft(2, '0')}-'
        '${ahora.day.toString().padLeft(2, '0')}T19:00'), isTrue);
    expect(find.text('DESTINO /events'), findsOneWidget);
    expect(
        find.textContaining('Evento guardado como borrador'), findsOneWidget);
  });

  testWidgets('un gestor publica el evento en la agenda', (tester) async {
    await abrir(tester, rol: 'gestor');
    await llenar(tester);
    await elegirFecha(tester);
    await tester.tap(find.text('Publicar en la agenda'));
    await tester.pumpAndSettle();

    expect(repo.publicados.single['isPublished'], isTrue);
    expect(find.text('¡Tu evento ya está en la agenda!'), findsOneWidget);
  });

  testWidgets('si se sale mientras publica, no pasa nada', (tester) async {
    final puerta = Completer<void>();
    repo.puertaInscripcion = puerta.future;
    final visible = ValueNotifier(true);
    await abrir(tester, rol: 'gestor', visible: visible);
    await llenar(tester);
    await elegirFecha(tester);
    await tester.tap(find.text('Publicar en la agenda'));
    await tester.pump();

    visible.value = false;
    await tester.pump();
    puerta.complete();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('si el servidor rechaza, muestra el error y se queda',
      (tester) async {
    repo.error = 'Solo artistas y gestores culturales pueden publicar eventos.';
    await abrir(tester);
    await llenar(tester);
    await elegirFecha(tester);
    await tester.tap(find.text('Guardar borrador'));
    await tester.pumpAndSettle();

    expect(find.text(repo.error! as String), findsOneWidget);
    expect(find.text('DESTINO /events'), findsNothing);
    expect(find.text('Nuevo evento'), findsOneWidget);
  });

  testWidgets('una duración larga avisa que termina al día siguiente',
      (tester) async {
    await abrir(tester);
    await elegirFecha(tester);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Todo el día'));
    await tester.pump();
    expect(find.textContaining('del día siguiente'), findsOneWidget);
  });

  testWidgets('cancelar el selector de fecha o de hora no fija la fecha',
      (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Elegir fecha y hora'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Elegir fecha y hora'), findsOneWidget);

    await tester.tap(find.text('Elegir fecha y hora'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Elegir fecha y hora'), findsOneWidget);
  });

  testWidgets('el enlace del flyer debe ser una URL con esquema',
      (tester) async {
    await abrir(tester);
    await llenar(tester);
    await elegirFecha(tester);
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Enlace de la imagen'), 'flyer');
    await tester.tap(find.text('Guardar borrador'));
    await tester.pumpAndSettle();
    expect(find.text('Debe empezar por https://'), findsOneWidget);
    expect(repo.publicados, isEmpty);

    await tester.enterText(find.widgetWithText(TextFormField, 'Enlace de la imagen'),
        'https://cdn.test/flyer.png');
    await tester.pump();
    expect(find.byType(AspectRatio), findsWidgets);
    await tester.tap(find.text('Guardar borrador'));
    await tester.pumpAndSettle();
    expect(repo.publicados.single['imageUrl'], 'https://cdn.test/flyer.png');
  });

  testWidgets('el botón cerrar sale del formulario', (tester) async {
    cobdPantalla(tester, alto: 2200);
    await tester.pumpWidget(cobdApp(
      Builder(
        builder: (c) => Scaffold(
          body: TextButton(
              onPressed: () => c.push('/nuevo'), child: const Text('abrir')),
        ),
      ),
      rutas: [
        GoRoute(path: '/nuevo', builder: (_, __) => const PublishEventScreen())
      ],
      overrides: [
        eventsRepositoryProvider.overrideWithValue(repo),
        currentUserRoleProvider.overrideWith((ref) async => 'artista'),
      ],
    ));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
    expect(find.text('Nuevo evento'), findsOneWidget);

    await tester.tap(find.byTooltip('Cerrar'));
    await tester.pumpAndSettle();
    expect(find.text('Nuevo evento'), findsNothing);
    expect(find.text('abrir'), findsOneWidget);
  });

  group('entradas', () {
    Finder campoEntradas() =>
        find.widgetWithText(TextFormField, 'Enlace para comprar entradas');

    testWidgets('el enlace de entradas se envía con el evento', (tester) async {
      await abrir(tester, rol: 'gestor');
      await llenar(tester);
      await tester.enterText(campoEntradas(), ' https://entradas.test/noche ');
      await elegirFecha(tester);
      await tester.tap(find.text('Publicar en la agenda'));
      await tester.pumpAndSettle();

      expect(repo.publicados.single['ticketUrl'], 'https://entradas.test/noche');
    });

    testWidgets('sin enlace se envía vacío', (tester) async {
      await abrir(tester, rol: 'gestor');
      await llenar(tester);
      await elegirFecha(tester);
      await tester.tap(find.text('Publicar en la agenda'));
      await tester.pumpAndSettle();

      expect(repo.publicados.single['ticketUrl'], '');
    });

    testWidgets('solo acepta enlaces http o https con dominio', (tester) async {
      await abrir(tester, rol: 'gestor');
      await llenar(tester);
      await elegirFecha(tester);

      for (final malo in ['entradas', 'ftp://entradas.test/x', 'https://']) {
        await tester.enterText(campoEntradas(), malo);
        await tester.tap(find.text('Publicar en la agenda'));
        await tester.pumpAndSettle();
        expect(find.text('Debe empezar por https://'), findsOneWidget,
            reason: malo);
        expect(repo.publicados, isEmpty);
      }

      await tester.enterText(campoEntradas(), 'http://entradas.test/x');
      await tester.tap(find.text('Publicar en la agenda'));
      await tester.pumpAndSettle();
      expect(repo.publicados.single['ticketUrl'], 'http://entradas.test/x');
    });
  });

  group('leer afiche con IA', () {
    const rutaFoto = '/fotos/afiche.png';

    final lecturaCompleta = EventSuggestion(
      leidoConIa: true,
      titulo: 'Noche de Marimba',
      descripcion: 'Con invitados del Pacífico',
      tipo: 'taller',
      lugar: 'Teatro Imperial',
      inicio: DateTime(2031, 5, 1, 19),
      fin: DateTime(2031, 5, 1, 22, 10),
    );

    /// Toca el botón, elige "galería" y deja que termine la lectura del archivo.
    Future<void> leer(WidgetTester tester) async {
      await tester.ensureVisible(find.text('Leer afiche con IA'));
      await tester.tap(find.text('Leer afiche con IA'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Elegir de la galería'));
      // Sin pumpAndSettle: al empezar a leer aparece una barra que no termina.
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 150));
      }
      await tester.pump();
      await tester.pump();
    }

    testWidgets('llena el formulario con lo que leyó y avisa que se revise',
        (tester) async {
      installProfileFakeImagePicker(imagePath: rutaFoto);
      repo.sugerencia = lecturaCompleta;
      await abrir(tester, rol: 'gestor');
      await leer(tester);

      // Se envía el nombre del archivo, no su ruta. XFile lo saca con el separador del sistema (en Linux y en el
      // teléfono, "afiche.png"; en Windows la ruta de prueba no tiene "\\"), así que se compara con lo mismo.
      expect(repo.afiches.single, (bytes: 64, nombre: XFile(rutaFoto).name));
      expect(find.widgetWithText(TextFormField, 'Noche de Marimba'),
          findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Teatro Imperial'),
          findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Con invitados del Pacífico'),
          findsOneWidget);
      expect(find.text('1/5/2031 · 19:00'), findsOneWidget);
      expect(find.text('Termina a las 22:00'), findsOneWidget);
      expect(
          tester
              .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Taller'))
              .selected,
          isTrue);
      expect(find.textContaining('Revisa los datos antes de guardar'),
          findsOneWidget);
      expect(find.textContaining('No encontramos la fecha'), findsNothing);

      // La persona revisa y guarda: lo que se envía es lo del formulario.
      await tester.tap(find.text('Publicar en la agenda'));
      await tester.pumpAndSettle();
      final p = repo.publicados.single;
      expect(p['nombre'], 'Noche de Marimba');
      expect(p['lugar'], 'Teatro Imperial');
      expect(p['tipo'], 'taller');
      expect(p['duracion'], const Duration(hours: 3));
    });

    testWidgets('lo que la IA no encuentra se deja como estaba y se avisa',
        (tester) async {
      installProfileFakeImagePicker(imagePath: rutaFoto);
      repo.sugerencia = const EventSuggestion(leidoConIa: true, titulo: 'Solo título');
      await abrir(tester, rol: 'gestor');
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Lugar'), 'Mi lugar');
      await leer(tester);

      expect(find.widgetWithText(TextFormField, 'Solo título'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Mi lugar'), findsOneWidget);
      expect(find.text('Elegir fecha y hora'), findsOneWidget);
      expect(find.textContaining('No encontramos la fecha'), findsOneWidget);
    });

    testWidgets('una fecha de fin inválida deja la duración de siempre',
        (tester) async {
      installProfileFakeImagePicker(imagePath: rutaFoto);
      repo.sugerencia = EventSuggestion(
          leidoConIa: true,
          inicio: DateTime(2031, 5, 1, 19),
          fin: DateTime(2031, 5, 1, 18));
      await abrir(tester, rol: 'gestor');
      await leer(tester);
      expect(find.text('Termina a las 21:00'), findsOneWidget);
    });

    testWidgets('sin IA disponible no llena nada y pide completar a mano',
        (tester) async {
      installProfileFakeImagePicker(imagePath: rutaFoto);
      repo.sugerencia = const EventSuggestion(leidoConIa: false, titulo: 'Evento cultural');
      await abrir(tester, rol: 'gestor');
      await leer(tester);

      expect(find.textContaining('Ahora no podemos leer afiches'),
          findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Evento cultural'), findsNothing);
    });

    testWidgets('mientras lee muestra el progreso y bloquea el botón',
        (tester) async {
      installProfileFakeImagePicker(imagePath: rutaFoto);
      final puerta = Completer<void>();
      repo
        ..sugerencia = lecturaCompleta
        ..puertaAfiche = puerta.future;
      await abrir(tester, rol: 'gestor');
      await leer(tester);

      expect(find.text('Leyendo el afiche…'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      puerta.complete();
      await tester.pumpAndSettle();
      expect(find.text('Leer afiche con IA'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    for (final motivo in [
      'El afiche debe ser una imagen JPEG, PNG, WebP o HEIC.',
      'El afiche no puede pesar más de 5 MB.',
      'Hiciste demasiados intentos. Espera unos minutos e intenta de nuevo.',
      'El servidor tuvo un problema. Intenta de nuevo en unos minutos.',
    ]) {
      testWidgets('si falla muestra el motivo: $motivo', (tester) async {
        installProfileFakeImagePicker(imagePath: rutaFoto);
        repo.errorAfiche = ErrorAfiche(motivo);
        await abrir(tester, rol: 'gestor');
        await leer(tester);

        expect(find.text(motivo), findsOneWidget);
        expect(find.byType(LinearProgressIndicator), findsNothing);
        expect(find.text('Leer afiche con IA'), findsOneWidget);
      });
    }

    testWidgets('tras un error se puede volver a intentar', (tester) async {
      installProfileFakeImagePicker(imagePath: rutaFoto);
      repo.errorAfiche = const ErrorAfiche('El servidor tuvo un problema.');
      await abrir(tester, rol: 'gestor');
      await leer(tester);
      expect(find.text('El servidor tuvo un problema.'), findsOneWidget);

      repo
        ..errorAfiche = null
        ..sugerencia = lecturaCompleta;
      await leer(tester);
      expect(find.text('El servidor tuvo un problema.'), findsNothing);
      expect(find.widgetWithText(TextFormField, 'Noche de Marimba'),
          findsOneWidget);
    });

    testWidgets('cerrar la hoja de origen sin elegir no hace nada',
        (tester) async {
      final llamadas = installProfileFakeImagePicker(imagePath: rutaFoto);
      await abrir(tester, rol: 'gestor');
      await tester.ensureVisible(find.text('Leer afiche con IA'));
      await tester.tap(find.text('Leer afiche con IA'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      expect(llamadas, isEmpty);
      expect(repo.afiches, isEmpty);
      expect(find.text('Leer afiche con IA'), findsOneWidget);
    });

    testWidgets('si la persona cancela la galería no se lee nada',
        (tester) async {
      installProfileFakeImagePicker(imagePath: null);
      await abrir(tester, rol: 'gestor');
      await leer(tester);

      expect(repo.afiches, isEmpty);
      expect(find.byType(LinearProgressIndicator), findsNothing);
    });

    Finder campo(String etiqueta) =>
        find.widgetWithText(TextFormField, etiqueta);
    const tituloDialogo = '¿Reemplazar lo que ya escribiste?';

    testWidgets(
        'si ya escribiste algo distinto pregunta; "Conservar lo mío" lo deja y '
        'solo llena lo vacío', (tester) async {
      installProfileFakeImagePicker(imagePath: rutaFoto);
      repo.sugerencia = lecturaCompleta;
      await abrir(tester, rol: 'gestor');
      await tester.enterText(campo('Nombre del evento'), 'Mi concierto');
      await leer(tester);
      await tester.pumpAndSettle();

      expect(find.text(tituloDialogo), findsOneWidget);
      expect(
          find.text('El afiche trae otros datos para el nombre. Si no los '
              'reemplazas, solo llenamos lo que está vacío.'),
          findsOneWidget);
      await tester.tap(find.text('Conservar lo mío'));
      await tester.pumpAndSettle();

      expect(find.text(tituloDialogo), findsNothing);
      expect(find.widgetWithText(TextFormField, 'Mi concierto'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Noche de Marimba'), findsNothing);
      expect(find.widgetWithText(TextFormField, 'Teatro Imperial'), findsOneWidget);
      expect(
          find.text('Llenamos lo que estaba vacío con lo que leímos del afiche '
              'y conservamos lo que ya escribiste. Revisa los datos antes de '
              'guardar.'),
          findsOneWidget);
    });

    testWidgets('"Reemplazar" cambia lo escrito por lo que leyó', (tester) async {
      installProfileFakeImagePicker(imagePath: rutaFoto);
      repo.sugerencia = lecturaCompleta;
      await abrir(tester, rol: 'gestor');
      await tester.enterText(campo('Nombre del evento'), 'Mi concierto');
      await leer(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reemplazar'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(TextFormField, 'Noche de Marimba'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Mi concierto'), findsNothing);
      expect(
          find.text('Llenamos el formulario con lo que leímos del afiche. '
              'Revisa los datos antes de guardar.'),
          findsOneWidget);
    });

    testWidgets('si lo escrito es lo mismo que leyó, no pregunta', (tester) async {
      installProfileFakeImagePicker(imagePath: rutaFoto);
      repo.sugerencia = lecturaCompleta;
      await abrir(tester, rol: 'gestor');
      await tester.enterText(campo('Nombre del evento'), '  Noche de Marimba ');
      await leer(tester);
      await tester.pumpAndSettle();

      expect(find.text(tituloDialogo), findsNothing);
      expect(find.widgetWithText(TextFormField, 'Teatro Imperial'), findsOneWidget);
    });

    testWidgets(
        'una segunda lectura distinta pregunta por todo lo que ya estaba lleno '
        'y "Conservar lo mío" no cambia nada', (tester) async {
      installProfileFakeImagePicker(imagePath: rutaFoto);
      repo.sugerencia = lecturaCompleta;
      await abrir(tester, rol: 'gestor');
      await leer(tester);
      await tester.pumpAndSettle();
      expect(find.text(tituloDialogo), findsNothing);

      repo.sugerencia = EventSuggestion(
        leidoConIa: true,
        titulo: 'Otro título',
        descripcion: 'Otra descripción',
        tipo: 'concierto',
        lugar: 'Otro lugar',
        inicio: DateTime(2031, 6, 2, 20),
        fin: DateTime(2031, 6, 2, 21),
      );
      await leer(tester);
      await tester.pumpAndSettle();
      expect(
          find.text('El afiche trae otros datos para el nombre, el lugar, la '
              'descripción, el tipo, la fecha y la duración. Si no los '
              'reemplazas, solo llenamos lo que está vacío.'),
          findsOneWidget);
      await tester.tap(find.text('Conservar lo mío'));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(TextFormField, 'Noche de Marimba'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Teatro Imperial'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Otro título'), findsNothing);
      expect(find.widgetWithText(TextFormField, 'Otro lugar'), findsNothing);
    });

    testWidgets('si se sale de la pantalla con la pregunta abierta, no pasa nada',
        (tester) async {
      installProfileFakeImagePicker(imagePath: rutaFoto);
      final visible = ValueNotifier(true);
      repo.sugerencia = lecturaCompleta;
      await abrir(tester, rol: 'gestor', visible: visible);
      await tester.enterText(campo('Nombre del evento'), 'Mi concierto');
      await leer(tester);
      await tester.pumpAndSettle();
      expect(find.text(tituloDialogo), findsOneWidget);

      visible.value = false;
      await tester.pump();
      await tester.tap(find.text('Reemplazar'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets(
        'sin enlace de imagen, la foto del afiche se sube como imagen del evento',
        (tester) async {
      installProfileFakeImagePicker(imagePath: rutaFoto);
      repo.sugerencia = lecturaCompleta;
      await abrir(tester, rol: 'gestor');
      await leer(tester);
      await tester.pumpAndSettle();
      const aviso = 'La foto del afiche será la imagen del evento. Si pones un '
          'enlace de imagen, se usa el enlace.';
      expect(find.text(aviso), findsOneWidget);

      await tester.ensureVisible(find.text('Publicar en la agenda'));
      await tester.tap(find.text('Publicar en la agenda'));
      await tester.pumpAndSettle();

      final p = repo.publicados.single;
      expect(p['flyerBytes'], 64);
      expect(p['flyerNombre'], XFile(rutaFoto).name);
      expect(p['imageUrl'], '');
    });

    testWidgets('con un enlace de imagen, se usa el enlace y no la foto',
        (tester) async {
      installProfileFakeImagePicker(imagePath: rutaFoto);
      repo.sugerencia = lecturaCompleta;
      await abrir(tester, rol: 'gestor');
      await leer(tester);
      await tester.pumpAndSettle();
      await tester.enterText(
          find.widgetWithText(TextFormField, 'Enlace de la imagen'),
          'https://img.test/a.jpg');
      await tester.pump();
      expect(find.textContaining('La foto del afiche será la imagen'), findsNothing);

      await tester.ensureVisible(find.text('Publicar en la agenda'));
      await tester.tap(find.text('Publicar en la agenda'));
      await tester.pumpAndSettle();

      final p = repo.publicados.single;
      expect(p['imageUrl'], 'https://img.test/a.jpg');
      expect(p['flyerBytes'], isNull);
      expect(p['flyerNombre'], isNull);
    });

    testWidgets('si la lectura falla no se guarda la foto', (tester) async {
      installProfileFakeImagePicker(imagePath: rutaFoto);
      repo.errorAfiche = const ErrorAfiche('El afiche no puede pesar más de 5 MB.');
      await abrir(tester, rol: 'gestor');
      await leer(tester);
      await tester.pumpAndSettle();
      expect(find.textContaining('La foto del afiche será la imagen'), findsNothing);
    });

    testWidgets('un error que no es del afiche muestra un mensaje claro, no el técnico',
        (tester) async {
      installProfileFakeImagePicker(imagePath: rutaFoto);
      repo.errorAfiche = StateError('FileSystemException: no se pudo abrir');
      await abrir(tester, rol: 'gestor');
      await leer(tester);
      expect(find.text('No pudimos leer la foto del afiche. Intenta con otra.'),
          findsOneWidget);
      expect(find.textContaining('FileSystemException'), findsNothing);
      expect(find.text('Leer afiche con IA'), findsOneWidget);
    });

    testWidgets('si se sale de la pantalla mientras se lee, no pasa nada',
        (tester) async {
      installProfileFakeImagePicker(imagePath: rutaFoto);
      // Sin error, con el error del afiche y con un error cualquiera (p. ej. leer la foto)
      for (final falla in <Object?>[null, const ErrorAfiche('Sin conexión.'), StateError('disco')]) {
        final puerta = Completer<void>();
        final visible = ValueNotifier(true);
        repo
          ..sugerencia = lecturaCompleta
          ..errorAfiche = falla
          ..puertaAfiche = puerta.future;
        await abrir(tester, rol: 'gestor', visible: visible);
        await leer(tester);

        visible.value = false;
        await tester.pump();
        puerta.complete();
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('si se sale con la hoja abierta, elegir origen no lee nada',
        (tester) async {
      installProfileFakeImagePicker(imagePath: rutaFoto);
      final visible = ValueNotifier(true);
      repo.sugerencia = lecturaCompleta;
      await abrir(tester, rol: 'gestor', visible: visible);
      await tester.ensureVisible(find.text('Leer afiche con IA'));
      await tester.tap(find.text('Leer afiche con IA'));
      await tester.pumpAndSettle();
      visible.value = false;
      await tester.pump();
      await tester.tap(find.text('Elegir de la galería'));
      await tester.pumpAndSettle();
      expect(repo.afiches, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('si se sale mientras la galería está abierta, no se lee',
        (tester) async {
      final galeria = Completer<String?>();
      const canal = MethodChannel('plugins.flutter.io/image_picker');
      tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(canal, (call) => galeria.future);
      addTearDown(() => tester.binding.defaultBinaryMessenger
          .setMockMethodCallHandler(canal, null));
      final visible = ValueNotifier(true);
      repo.sugerencia = lecturaCompleta;
      await abrir(tester, rol: 'gestor', visible: visible);
      await tester.ensureVisible(find.text('Leer afiche con IA'));
      await tester.tap(find.text('Leer afiche con IA'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Elegir de la galería'));
      await tester.pump();
      await tester.pump();

      visible.value = false;
      await tester.pump();
      galeria.complete(rutaFoto);
      await tester.pumpAndSettle();
      expect(repo.afiches, isEmpty);
      expect(tester.takeException(), isNull);
    });
  });
}
