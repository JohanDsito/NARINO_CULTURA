import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/events/presentation/providers/events_provider.dart';
import 'package:narino_cultura/features/events/presentation/screens/publish_event_screen.dart';

import '../../../support/cobd_eventos.dart';
import '../../../support/cobd_harness.dart';
import '../../../support/desmontable.dart';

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
}
