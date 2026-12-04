import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/events/domain/event_model.dart';
import 'package:narino_cultura/features/events/presentation/providers/events_provider.dart';
import 'package:narino_cultura/features/events/presentation/screens/event_detail_screen.dart';
import 'package:narino_cultura/features/events/presentation/screens/event_detail_screen/event_detail_view.dart';

import '../../../support/cobd_canales.dart';
import '../../../support/cobd_eventos.dart';
import '../../../support/cobd_harness.dart';
import '../../../support/desmontable.dart';

void main() {
  late CobdRepoEventos repo;
  late CobdCanales canales;

  Future<void> abrirVista(WidgetTester tester, EventModel e,
      {String? rol = 'comprador'}) async {
    cobdPantalla(tester, alto: 2000);
    canales = CobdCanales(tester)..instalar();
    await tester.pumpWidget(cobdApp(
      EventDetailView(event: e),
      overrides: [
        eventsRepositoryProvider.overrideWithValue(repo),
        currentUserRoleProvider.overrideWith((ref) async => rol),
      ],
    ));
    await tester.pumpAndSettle();
  }

  setUp(() => repo = CobdRepoEventos());

  group('EventDetailScreen', () {
    Future<void> abrirPantalla(WidgetTester tester) async {
      cobdPantalla(tester, alto: 2000);
      await tester.pumpWidget(cobdApp(
        const EventDetailScreen(eventId: '5'),
        overrides: [
          eventsRepositoryProvider.overrideWithValue(repo),
          currentUserRoleProvider.overrideWith((ref) async => null),
        ],
      ));
    }

    testWidgets('mientras carga muestra el indicador y luego el evento',
        (tester) async {
      repo.detalle = cobdEvento(id: '5', nombre: 'Gran Concierto');
      await abrirPantalla(tester);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.text('Gran Concierto'), findsOneWidget);
      expect(find.byType(EventDetailView), findsOneWidget);
    });

    // Lo que se vio en el celular: el botón cambiaba, pero al salir y volver a entrar el evento salía de la copia
    // guardada en memoria, con el estado de antes.
    testWidgets('la inscripción se mantiene al salir del evento y volver a entrar; al cancelar, también',
        (tester) async {
      repo.detalle = cobdEvento(id: '5', nombre: 'Gran Concierto');
      cobdPantalla(tester, alto: 2000);
      canales = CobdCanales(tester)..instalar();
      await tester.pumpWidget(cobdApp(
        Builder(
            builder: (context) => TextButton(
                onPressed: () => context.push('/evento'), child: const Text('Abrir evento'))),
        rutas: [GoRoute(path: '/evento', builder: (_, __) => const EventDetailScreen(eventId: '5'))],
        overrides: [
          eventsRepositoryProvider.overrideWithValue(repo),
          currentUserRoleProvider.overrideWith((ref) async => 'comprador'),
        ],
      ));
      Future<void> entrar() async {
        await tester.tap(find.text('Abrir evento'));
        await tester.pumpAndSettle();
      }

      Future<void> salir() async {
        await tester.tap(find.byTooltip('Volver'));
        await tester.pumpAndSettle();
      }

      await entrar();
      await tester.tap(find.text('Inscribirme y recibir recordatorio'));
      repo.detalle = cobdEvento(id: '5', nombre: 'Gran Concierto', suscrito: true); // lo que ahora dice el servidor
      await tester.pumpAndSettle();
      await salir();
      await entrar();
      expect(find.text('Inscrito · Cancelar inscripción'), findsOneWidget);

      await tester.tap(find.text('Inscrito · Cancelar inscripción'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sí, cancelar'));
      repo.detalle = cobdEvento(id: '5', nombre: 'Gran Concierto');
      await tester.pumpAndSettle();
      await salir();
      await entrar();
      expect(find.text('Inscribirme y recibir recordatorio'), findsOneWidget);
    });

    testWidgets('si falla, explica y Reintentar vuelve a pedir el evento',
        (tester) async {
      repo.error = 'Evento no encontrado.';
      await abrirPantalla(tester);
      await tester.pumpAndSettle();

      expect(find.text('No pudimos abrir este evento'), findsOneWidget);
      expect(find.textContaining('Evento no encontrado.'), findsOneWidget);

      repo
        ..error = null
        ..detalle = cobdEvento(id: '5', nombre: 'Ya cargó');
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Ya cargó'), findsOneWidget);
    });
  });

  group('EventDetailView contenido', () {
    testWidgets('muestra nombre, cuándo, dónde, artistas y descripción',
        (tester) async {
      await abrirVista(
          tester,
          cobdEvento(
            nombre: 'Noche de Marimba',
            tipo: 'concierto',
            fecha: DateTime(2030, 3, 9, 19),
            fechaFin: DateTime(2030, 3, 9, 21),
            lugar: 'Teatro Imperial',
            artistas: ['Ana', 'Luis'],
            descripcion: '  Una noche especial.  ',
            destacado: true,
          ));

      expect(find.text('Noche de Marimba'), findsOneWidget);
      expect(find.text('CUÁNDO'), findsOneWidget);
      expect(find.text('sábado 9 de marzo · 19:00 – 21:00'), findsOneWidget);
      expect(find.text('Teatro Imperial'), findsOneWidget);
      expect(find.text('Abrir en el mapa'), findsOneWidget);
      expect(find.text('Ana, Luis'), findsOneWidget);
      expect(find.text('Sobre el evento'), findsOneWidget);
      expect(find.text('Una noche especial.'), findsOneWidget);
      expect(find.text('Concierto'), findsOneWidget);
      expect(find.text('Destacado'), findsOneWidget);
      expect(find.text('Ya pasó'), findsNothing);
      expect(find.text('Borrador'), findsNothing);
    });

    testWidgets('sin artistas, descripción ni coordenadas omite esas secciones',
        (tester) async {
      await abrirVista(tester, cobdEvento());

      expect(find.text('CON'), findsNothing);
      expect(find.text('Sobre el evento'), findsNothing);
      expect(find.text('© OpenStreetMap'), findsNothing);
    });

    testWidgets('#512: muestra quién organiza con lo que publicó; sin nombre no muestra el bloque', (tester) async {
      await abrirVista(
          tester,
          cobdEvento(
              organizador: const OrganizadorEvento(
                  nombre: 'Lucía Paz', enlaces: {'youtube': 'https://www.youtube.com/@lucia'})));
      expect(find.text('Organiza: Lucía Paz', findRichText: true), findsOneWidget);
      expect(find.text('YouTube'), findsOneWidget);

      await abrirVista(tester, cobdEvento(organizador: const OrganizadorEvento(nombre: '')));
      expect(find.textContaining('Organiza', findRichText: true), findsNothing);
    });

    testWidgets('con coordenadas muestra el mapa', (tester) async {
      await abrirVista(
          tester, cobdEvento(latitud: 1.2136, longitud: -77.2811));
      expect(find.text('© OpenStreetMap'), findsOneWidget);
    });

    testWidgets('etiqueta los eventos pasados y los borradores',
        (tester) async {
      await abrirVista(tester, cobdEvento(pasado: true, publicado: false));
      expect(find.text('Ya pasó'), findsOneWidget);
      expect(find.text('Borrador'), findsOneWidget);
    });

    testWidgets('el flyer se pide por red y, si falla, queda el respaldo',
        (tester) async {
      await abrirVista(
          tester, cobdEvento(flyerUrl: 'https://cdn.test/flyer.jpg'));
      expect(find.byIcon(Icons.celebration_outlined), findsNothing);
      expect(find.byType(EventDetailView), findsOneWidget);
    });

    testWidgets('el botón de la barra vuelve atrás', (tester) async {
      await abrirVista(tester, cobdEvento());
      expect(find.byTooltip('Volver'), findsOneWidget);
      await tester.tap(find.byTooltip('Volver'));
      await tester.pumpAndSettle();
      expect(find.byType(EventDetailView), findsOneWidget);
    });
  });

  group('EventDetailView acciones', () {
    testWidgets('copiar enlace deja la URL pública en el portapapeles',
        (tester) async {
      await abrirVista(tester, cobdEvento(id: 'abc'));
      await tester.tap(find.byTooltip('Copiar enlace'));
      await tester.pumpAndSettle();

      expect(canales.copiado, 'https://narinocultura.com/eventos/abc');
      expect(find.text('Enlace copiado'), findsOneWidget);
    });

    testWidgets('compartir envía nombre, fecha, lugar y enlace',
        (tester) async {
      await abrirVista(
          tester,
          cobdEvento(
              id: 'abc',
              nombre: 'Feria',
              fecha: DateTime(2030, 3, 9, 10),
              lugar: 'Plaza'));
      await tester.tap(find.byTooltip('Compartir'));
      await tester.pumpAndSettle();

      expect(canales.compartidos.single,
          contains('Feria — sábado 9 de marzo · 10:00 en Plaza.'));
      expect(canales.compartidos.single,
          contains('https://narinocultura.com/eventos/abc'));
    });

    testWidgets('"Abrir en el mapa" usa las coordenadas si las hay',
        (tester) async {
      await abrirVista(
          tester, cobdEvento(latitud: 1.5, longitud: -77.25));
      await tester.tap(find.text('Abrir en el mapa'));
      await tester.pumpAndSettle();

      expect(canales.abiertos.single,
          'https://www.google.com/maps/search/?api=1&query=1.5,-77.25');
    });

    testWidgets('sin coordenadas busca el lugar por nombre', (tester) async {
      await abrirVista(tester, cobdEvento(lugar: 'Teatro Imperial'));
      await tester.tap(find.text('Abrir en el mapa'));
      await tester.pumpAndSettle();

      expect(canales.abiertos.single, contains('query=Teatro%20Imperial'));
    });

    testWidgets('si no se puede abrir el mapa lo avisa', (tester) async {
      await abrirVista(tester, cobdEvento());
      canales.puedeAbrir = false;
      await tester.tap(find.text('Abrir en el mapa'));
      await tester.pumpAndSettle();

      expect(find.text('No se pudo abrir el mapa.'), findsOneWidget);
    });
  });

  group('EventDetailView entradas', () {
    testWidgets('con enlace muestra "Comprar entradas" y lo abre', (tester) async {
      await abrirVista(
          tester, cobdEvento(ticketUrl: 'https://entradas.test/feria?id=1'));
      expect(find.text('ENTRADAS'), findsOneWidget);
      expect(find.text('entradas.test'), findsOneWidget);

      await tester.tap(find.text('Comprar entradas'));
      await tester.pumpAndSettle();
      expect(canales.abiertos.single, 'https://entradas.test/feria?id=1');
    });

    testWidgets('si no se puede abrir el enlace lo avisa', (tester) async {
      await abrirVista(
          tester, cobdEvento(ticketUrl: 'https://entradas.test/feria'));
      canales.puedeAbrir = false;
      await tester.tap(find.text('Comprar entradas'));
      await tester.pumpAndSettle();
      expect(find.text('No se pudo abrir el enlace de las entradas.'),
          findsOneWidget);
    });

    testWidgets('un enlace que no es http(s) no se abre', (tester) async {
      for (final malo in [
        'intent://scan/#Intent;scheme=zxing;end',
        'javascript:alert(1)',
        'ftp://entradas.test/x',
        'http://[',
      ]) {
        await abrirVista(tester, cobdEvento(ticketUrl: malo));
        await tester.tap(find.text('Comprar entradas'));
        await tester.pumpAndSettle();
        expect(canales.abiertos, isEmpty, reason: malo);
        expect(find.text('El enlace de las entradas no es válido.'),
            findsOneWidget,
            reason: malo);
      }
    });

    testWidgets('un enlace ilegible se muestra completo', (tester) async {
      await abrirVista(tester, cobdEvento(ticketUrl: 'http://['));
      expect(find.text('http://['), findsOneWidget);
    });

    testWidgets('sin enlace o con el evento ya pasado no se ofrecen entradas',
        (tester) async {
      await abrirVista(tester, cobdEvento());
      expect(find.text('Comprar entradas'), findsNothing);

      await abrirVista(
          tester,
          cobdEvento(
              pasado: true, ticketUrl: 'https://entradas.test/feria'));
      expect(find.text('Comprar entradas'), findsNothing);
    });
  });

  group('EventDetailView inscripción', () {
    testWidgets('sin sesión no ofrece inscribirse', (tester) async {
      await abrirVista(tester, cobdEvento(), rol: null);
      expect(find.text('Inscribirme y recibir recordatorio'), findsNothing);
    });

    testWidgets('un evento pasado no ofrece inscribirse', (tester) async {
      await abrirVista(tester, cobdEvento(pasado: true));
      expect(find.text('Inscribirme y recibir recordatorio'), findsNothing);
    });

    testWidgets('inscribirse llama al servidor, vibra y cambia el botón',
        (tester) async {
      await abrirVista(tester, cobdEvento(id: '7'));
      await tester.tap(find.text('Inscribirme y recibir recordatorio'));
      await tester.pumpAndSettle();

      expect(repo.inscripciones, ['7']);
      expect(canales.vibraciones, 1);
      expect(find.text('¡Listo! Te avisaremos antes del evento.'),
          findsOneWidget);
      expect(find.text('Inscrito · Cancelar inscripción'), findsOneWidget);
    });

    testWidgets('si el servidor dice que ya estaba inscrita, lo refleja',
        (tester) async {
      repo.errorInscripcion = 'Ya estás inscrito en este evento.';
      await abrirVista(tester, cobdEvento());
      await tester.tap(find.text('Inscribirme y recibir recordatorio'));
      await tester.pumpAndSettle();

      expect(find.text('Ya estabas inscrito en este evento.'), findsOneWidget);
      expect(find.text('Inscrito · Cancelar inscripción'), findsOneWidget);
    });

    testWidgets('otro error al inscribirse muestra el mensaje y no cambia',
        (tester) async {
      repo.errorInscripcion = 'Inicia sesión para continuar.';
      await abrirVista(tester, cobdEvento());
      await tester.tap(find.text('Inscribirme y recibir recordatorio'));
      await tester.pumpAndSettle();

      expect(find.text('Inicia sesión para continuar.'), findsOneWidget);
      expect(find.text('Inscribirme y recibir recordatorio'), findsOneWidget);
      expect(canales.vibraciones, 0);
    });

    testWidgets('si se sale mientras se inscribe, no pasa nada',
        (tester) async {
      final puerta = Completer<void>();
      repo.puertaInscripcion = puerta.future;
      await abrirVista(tester, cobdEvento(id: '7'));
      await tester.tap(find.text('Inscribirme y recibir recordatorio'));
      await tester.pump();

      await tester.pumpWidget(const SizedBox());
      puerta.complete();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('si se sale mientras cancela la inscripción, no pasa nada',
        (tester) async {
      final puerta = Completer<void>();
      repo.puertaInscripcion = puerta.future;
      await abrirVista(tester, cobdEvento(id: '7', suscrito: true));
      await tester.tap(find.text('Inscrito · Cancelar inscripción'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sí, cancelar'));
      await tester.pump();

      await tester.pumpWidget(const SizedBox());
      puerta.complete();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('un evento donde ya está inscrita muestra cancelar',
        (tester) async {
      await abrirVista(tester, cobdEvento(id: '7', suscrito: true));
      expect(find.text('Inscrito · Cancelar inscripción'), findsOneWidget);
    });

    testWidgets('cancelar pide confirmación y desinscribe', (tester) async {
      await abrirVista(tester, cobdEvento(id: '7', suscrito: true));
      await tester.tap(find.text('Inscrito · Cancelar inscripción'));
      await tester.pumpAndSettle();

      expect(find.text('¿Cancelar tu inscripción?'), findsOneWidget);
      await tester.tap(find.text('Sí, cancelar'));
      await tester.pumpAndSettle();

      expect(repo.cancelaciones, ['7']);
      expect(find.text('Cancelaste tu inscripción.'), findsOneWidget);
      expect(find.text('Inscribirme y recibir recordatorio'), findsOneWidget);
    });

    testWidgets('"Mantenerla" no cancela nada', (tester) async {
      await abrirVista(tester, cobdEvento(id: '7', suscrito: true));
      await tester.tap(find.text('Inscrito · Cancelar inscripción'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Mantenerla'));
      await tester.pumpAndSettle();

      expect(repo.cancelaciones, isEmpty);
      expect(find.text('Inscrito · Cancelar inscripción'), findsOneWidget);
    });

    testWidgets('si ya no estaba inscrita, queda como no inscrita',
        (tester) async {
      repo.errorCancelacion = 'No estás inscrito en este evento.';
      await abrirVista(tester, cobdEvento(suscrito: true));
      await tester.tap(find.text('Inscrito · Cancelar inscripción'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sí, cancelar'));
      await tester.pumpAndSettle();

      expect(find.text('No estás inscrito en este evento.'), findsOneWidget);
      expect(find.text('Inscribirme y recibir recordatorio'), findsOneWidget);
    });

    testWidgets('otro error al cancelar mantiene la inscripción',
        (tester) async {
      repo.errorCancelacion = 'Sin conexión.';
      await abrirVista(tester, cobdEvento(suscrito: true));
      await tester.tap(find.text('Inscrito · Cancelar inscripción'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sí, cancelar'));
      await tester.pumpAndSettle();

      expect(find.text('Sin conexión.'), findsOneWidget);
      expect(find.text('Inscrito · Cancelar inscripción'), findsOneWidget);
    });
  });

  group('EventDetailView organizador', () {
    Future<void> abrirComo(WidgetTester tester, EventModel e,
        {String? miId = 'u-1', ValueNotifier<bool>? visible}) async {
      cobdPantalla(tester, alto: 2000);
      await tester.pumpWidget(cobdApp(
        desmontable(visible ?? ValueNotifier(true), EventDetailView(event: e)),
        destinos: ['/events', '/events/:id/edit'],
        overrides: [
          eventsRepositoryProvider.overrideWithValue(repo),
          currentUserRoleProvider.overrideWith((ref) async => 'artista'),
          currentUserIdProvider.overrideWith((ref) async => miId),
        ],
      ));
      await tester.pumpAndSettle();
    }

    testWidgets('quien no organiza el evento, o no tiene sesión, no ve las acciones',
        (tester) async {
      await abrirComo(tester, cobdEvento(organizadorId: 'otra'));
      expect(find.text('Borrar evento'), findsNothing);

      await abrirComo(tester, cobdEvento(), miId: null);
      expect(find.text('Borrar evento'), findsNothing);
    });

    testWidgets('en revisión puede editarlo o borrarlo', (tester) async {
      await abrirComo(
          tester, cobdEvento(organizadorId: 'u-1', publicado: false));
      expect(
          find.text(
              'Este evento es tuyo y está en revisión. Puedes editarlo o borrarlo.'),
          findsOneWidget);
      expect(find.text('Editar'), findsOneWidget);
      expect(find.text('Borrar evento'), findsOneWidget);
    });

    testWidgets('ya publicado puede borrarlo, pero no editarlo', (tester) async {
      await abrirComo(tester, cobdEvento(organizadorId: 'u-1'));
      expect(
          find.text('Este evento es tuyo. Ya está publicado: puedes borrarlo, '
              'pero ya no editarlo.'),
          findsOneWidget);
      expect(find.text('Editar'), findsNothing);
      expect(find.text('Borrar evento'), findsOneWidget);
    });

    testWidgets('Editar abre el formulario con el evento', (tester) async {
      await abrirComo(tester,
          cobdEvento(id: '9', organizadorId: 'u-1', publicado: false));
      await tester.tap(find.text('Editar'));
      await tester.pumpAndSettle();
      expect(find.text('DESTINO /events/9/edit'), findsOneWidget);
      expect(find.textContaining('EXTRA'), findsOneWidget);
    });

    testWidgets('Borrar pide confirmación y "Mantenerlo" no borra nada',
        (tester) async {
      await abrirComo(tester, cobdEvento(organizadorId: 'u-1'));
      await tester.tap(find.text('Borrar evento'));
      await tester.pumpAndSettle();
      expect(find.text('¿Borrar este evento?'), findsOneWidget);

      await tester.tap(find.text('Mantenerlo'));
      await tester.pumpAndSettle();
      expect(repo.borrados, isEmpty);
      expect(find.text('Borrar evento'), findsOneWidget);
    });

    testWidgets('al confirmar lo borra y vuelve a la agenda', (tester) async {
      await abrirComo(tester, cobdEvento(id: '9', organizadorId: 'u-1'));
      await tester.tap(find.text('Borrar evento'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sí, borrar'));
      await tester.pumpAndSettle();

      expect(repo.borrados, ['9']);
      expect(find.text('DESTINO /events'), findsOneWidget);
      expect(find.text('Evento borrado.'), findsOneWidget);
    });

    testWidgets('si no se puede borrar, lo dice y deja intentarlo otra vez',
        (tester) async {
      repo.errorCambio = 'Este evento ya no existe.';
      await abrirComo(tester, cobdEvento(organizadorId: 'u-1'));
      await tester.tap(find.text('Borrar evento'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sí, borrar'));
      await tester.pumpAndSettle();

      expect(find.text('Este evento ya no existe.'), findsOneWidget);
      expect(find.text('Borrar evento'), findsOneWidget);
      final boton = tester.widget<OutlinedButton>(find.ancestor(
          of: find.text('Borrar evento'), matching: find.byType(OutlinedButton)));
      expect(boton.onPressed, isNotNull);
    });

    testWidgets('mientras borra desactiva los botones; si se sale, no pasa nada',
        (tester) async {
      final puerta = Completer<void>();
      repo.puertaInscripcion = puerta.future;
      final visible = ValueNotifier(true);
      await abrirComo(tester, cobdEvento(organizadorId: 'u-1', publicado: false),
          visible: visible);
      await tester.tap(find.text('Borrar evento'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Sí, borrar'));
      await tester.pump();

      expect(find.text('Borrando…'), findsOneWidget);
      final editar = tester.widget<ElevatedButton>(find.ancestor(
          of: find.text('Editar'), matching: find.byType(ElevatedButton)));
      expect(editar.onPressed, isNull);

      visible.value = false;
      await tester.pump();
      puerta.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(repo.borrados, hasLength(1));
    });
  });
}
