import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/events/domain/event_model.dart';
import 'package:narino_cultura/features/events/domain/event_suggestion.dart';
import 'package:narino_cultura/features/events/presentation/providers/events_provider.dart';
import 'package:narino_cultura/features/events/presentation/screens/publish_event_screen.dart';

import '../../../support/cobd_eventos.dart';
import '../../../support/cobd_harness.dart';
import '../../../support/desmontable.dart';
import '../../../support/profile_fake_image_picker.dart';

void main() {
  late CobdRepoEventos repo;

  // 1 de mayo de 2031, de 19:00 a 21:30: dos horas y media, una duración que no está entre los botones.
  final inicio = DateTime(2031, 5, 1, 19);
  EventModel enRevision({DateTime? fecha, DateTime? fin}) => cobdEvento(
        id: 'e1',
        nombre: 'Noche de Sones',
        tipo: 'concierto',
        lugar: 'Teatro Imperial',
        descripcion: 'Música del Pacífico',
        flyerUrl: 'https://cdn.test/afiche.jpg',
        ticketUrl: 'https://entradas.test/sones',
        fecha: fecha ?? inicio,
        fechaFin: fin ?? (fecha ?? inicio).add(const Duration(minutes: 150)),
        publicado: false,
        organizadorId: 'u-1',
      );

  /// Abre el formulario de edición desde una pantalla anterior, para ver a dónde vuelve al guardar.
  Future<void> abrir(WidgetTester tester, EventModel evento,
      {ValueNotifier<bool>? visible}) async {
    cobdPantalla(tester, alto: 2400);
    await tester.pumpWidget(cobdApp(
      Builder(
        builder: (c) => Scaffold(
          body: TextButton(
              onPressed: () => c.push('/editar'), child: const Text('INICIO')),
        ),
      ),
      rutas: [
        GoRoute(
          path: '/editar',
          builder: (_, __) => desmontable(
              visible ?? ValueNotifier(true), PublishEventScreen(evento: evento)),
        ),
      ],
      overrides: [
        eventsRepositoryProvider.overrideWithValue(repo),
        leerBytesFotoProvider.overrideWithValue(
            (foto) async => Uint8List.fromList(List.filled(64, 7))),
        currentUserRoleProvider.overrideWith((ref) async => 'artista'),
      ],
    ));
    await tester.tap(find.text('INICIO'));
    await tester.pumpAndSettle();
  }

  Future<void> guardar(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Guardar cambios'));
    await tester.tap(find.text('Guardar cambios'));
    await tester.pumpAndSettle();
  }

  setUp(() => repo = CobdRepoEventos());

  testWidgets('arranca con el evento guardado y sin el aviso de borrador',
      (tester) async {
    await abrir(tester, enRevision());

    expect(find.text('Editar evento'), findsOneWidget);
    expect(find.text('Guardar cambios'), findsOneWidget);
    expect(find.textContaining('Tu evento se guardará como borrador'),
        findsNothing);
    expect(find.widgetWithText(TextFormField, 'Noche de Sones'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Teatro Imperial'), findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'Música del Pacífico'),
        findsOneWidget);
    expect(find.widgetWithText(TextFormField, 'https://entradas.test/sones'),
        findsOneWidget);
    expect(
        tester
            .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Concierto'))
            .selected,
        isTrue);
    expect(find.text('1/5/2031 · 19:00'), findsOneWidget);
    // La imagen no se precarga: sin enlace nuevo, el evento conserva la suya
    expect(
        tester
            .widget<TextFormField>(
                find.widgetWithText(TextFormField, 'Enlace de la imagen'))
            .controller!
            .text,
        isEmpty);
    expect(find.textContaining('el evento conserva su imagen'), findsOneWidget);
  });

  testWidgets('sin cambios lo dice y no llama al servidor', (tester) async {
    await abrir(tester, enRevision());
    await guardar(tester);

    expect(find.text('No cambiaste nada.'), findsOneWidget);
    expect(repo.ediciones, isEmpty);
    expect(find.text('Editar evento'), findsOneWidget);
  });

  testWidgets('manda solo lo que cambió y vuelve a la pantalla anterior',
      (tester) async {
    await abrir(tester, enRevision());
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Noche de Sones'), '  Noche de Marimba ');
    await guardar(tester);

    // La duración de 2 h 30 min se conserva: el fin no se manda
    expect(repo.ediciones.single.id, 'e1');
    expect(repo.ediciones.single.cambios, {'title': 'Noche de Marimba'});
    expect(repo.ediciones.single.flyerBytes, isNull);
    expect(find.text('Guardamos los cambios del evento.'), findsOneWidget);
    expect(find.text('INICIO'), findsOneWidget);
    expect(find.text('Editar evento'), findsNothing);
  });

  testWidgets('elegir otra duración manda solo el fin nuevo, en UTC',
      (tester) async {
    await abrir(tester, enRevision());
    await tester.ensureVisible(find.widgetWithText(ChoiceChip, '3 h'));
    await tester.tap(find.widgetWithText(ChoiceChip, '3 h'));
    await tester.pump();
    await guardar(tester);

    expect(repo.ediciones.single.cambios, {
      'end_date': inicio.add(const Duration(hours: 3)).toUtc().toIso8601String(),
    });
  });

  testWidgets('abrir el calendario y dejar la misma fecha no cuenta como cambio',
      (tester) async {
    await abrir(tester, enRevision());
    await tester.tap(find.text('1/5/2031 · 19:00'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await guardar(tester);

    expect(find.text('No cambiaste nada.'), findsOneWidget);
  });

  testWidgets('un evento con la fecha ya pasada abre el calendario en hoy',
      (tester) async {
    final ayer = DateTime.now().subtract(const Duration(days: 1));
    final fecha = DateTime(ayer.year, ayer.month, ayer.day, 19);
    await abrir(tester, enRevision(fecha: fecha));
    await tester.tap(find.textContaining(' · 19:00'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    await guardar(tester);

    final hoy = DateTime.now();
    final nuevoInicio = DateTime(hoy.year, hoy.month, hoy.day, 19);
    expect(repo.ediciones.single.cambios, {
      'start_date': nuevoInicio.toUtc().toIso8601String(),
      'end_date':
          nuevoInicio.add(const Duration(minutes: 150)).toUtc().toIso8601String(),
    });
  });

  testWidgets('si el servidor rechaza, muestra el motivo y se queda',
      (tester) async {
    repo.errorCambio = 'Solo puedes editar tus eventos mientras están en revisión.';
    await abrir(tester, enRevision());
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Teatro Imperial'), 'Casa de la Cultura');
    await guardar(tester);

    expect(find.text('Solo puedes editar tus eventos mientras están en revisión.'),
        findsOneWidget);
    expect(find.text('Editar evento'), findsOneWidget);
  });

  testWidgets('si se sale mientras guarda, no pasa nada', (tester) async {
    final puerta = Completer<void>();
    repo.puertaInscripcion = puerta.future;
    final visible = ValueNotifier(true);
    await abrir(tester, enRevision(), visible: visible);
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Teatro Imperial'), 'Casa de la Cultura');
    await tester.ensureVisible(find.text('Guardar cambios'));
    await tester.tap(find.text('Guardar cambios'));
    await tester.pump();

    visible.value = false;
    await tester.pump();
    puerta.complete();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(repo.ediciones, hasLength(1));
  });

  testWidgets(
      'leer otro afiche pregunta antes de reemplazar lo guardado y sube la foto nueva',
      (tester) async {
    installProfileFakeImagePicker(imagePath: '/fotos/afiche.png');
    repo.sugerencia = EventSuggestion(
      leidoConIa: true,
      titulo: 'Noche de Marimba',
      tipo: 'taller',
      inicio: DateTime(2031, 6, 2, 18),
      fin: DateTime(2031, 6, 2, 21),
    );
    await abrir(tester, enRevision());
    await tester.ensureVisible(find.text('Leer afiche con IA'));
    await tester.tap(find.text('Leer afiche con IA'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Elegir de la galería'));
    // Sin pumpAndSettle mientras lee: la barra de progreso no se asienta
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 150));
    }
    await tester.pumpAndSettle();

    expect(find.text('¿Reemplazar lo que ya escribiste?'), findsOneWidget);
    expect(
        find.textContaining(
            'el nombre, el tipo, la fecha y la duración'),
        findsOneWidget);
    await tester.tap(find.text('Reemplazar'));
    await tester.pumpAndSettle();
    await guardar(tester);

    final edicion = repo.ediciones.single;
    expect(edicion.cambios, {
      'title': 'Noche de Marimba',
      'event_type': 'TALLER',
      'start_date': DateTime(2031, 6, 2, 18).toUtc().toIso8601String(),
      'end_date': DateTime(2031, 6, 2, 21).toUtc().toIso8601String(),
    });
    expect(edicion.flyerBytes, 64);
    expect(edicion.flyerNombre, XFile('/fotos/afiche.png').name);
  });
}
