import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:narino_cultura/features/events/domain/events_state.dart';
import 'package:narino_cultura/features/events/presentation/providers/events_provider.dart';

import '../../../support/cobd_eventos.dart';

void main() {
  late CobdRepoEventos repo;
  late ProviderContainer container;

  EventsNotifier notifier() => container.read(eventsProvider.notifier);
  EventsState state() => container.read(eventsProvider);

  setUp(() {
    repo = CobdRepoEventos(eventos: [cobdEvento(id: '1'), cobdEvento(id: '2')]);
    container = ProviderContainer(
        overrides: [eventsRepositoryProvider.overrideWithValue(repo)]);
    addTearDown(container.dispose);
  });

  test('eventsRepositoryProvider crea un repositorio real por defecto', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(eventsRepositoryProvider), isNotNull);
  });

  group('loadEvents', () {
    test('carga y guarda los eventos con estado success', () async {
      await notifier().loadEvents();
      expect(state().status, EventsStatus.success);
      expect(state().events.map((e) => e.id), ['1', '2']);
      expect(repo.consultas.single, (tipo: null, pasados: true));
    });

    test('pasa a loading mientras espera y limpia el error anterior', () async {
      repo.error = 'falló';
      await notifier().loadEvents();
      expect(state().hasError, isTrue);

      repo.error = null;
      final f = notifier().loadEvents();
      expect(state().status, EventsStatus.loading);
      expect(state().errorMessage, isNull);
      await f;
      expect(state().status, EventsStatus.success);
    });

    test('silencioso: no muestra la carga y si falla deja los eventos que había', () async {
      await notifier().loadEvents();
      final f = notifier().loadEvents(silencioso: true);
      expect(state().status, EventsStatus.success);
      await f;
      expect(state().events.map((e) => e.id), ['1', '2']);

      repo.error = 'Sin conexión';
      await notifier().loadEvents(silencioso: true);
      expect(state().status, EventsStatus.success);
      expect(state().events.map((e) => e.id), ['1', '2']);
      expect(state().errorMessage, isNull);
    });

    test('un error deja status error con el mensaje', () async {
      repo.error = 'Sin conexión';
      await notifier().loadEvents();
      expect(state().status, EventsStatus.error);
      expect(state().errorMessage, 'Sin conexión');
    });
  });

  test('setTipoFiltro filtra y recarga; null quita el filtro', () async {
    notifier().setTipoFiltro('taller');
    await Future<void>.delayed(Duration.zero);
    expect(state().tipoFiltro, 'taller');
    expect(repo.consultas.last.tipo, 'taller');

    notifier().setTipoFiltro(null);
    await Future<void>.delayed(Duration.zero);
    expect(state().tipoFiltro, isNull);
    expect(repo.consultas.last.tipo, isNull);
  });

  test('setFiltroArtista filtra localmente sin pedir al servidor', () async {
    await notifier().loadEvents();
    final llamadas = repo.consultas.length;

    notifier().setFiltroArtista('Feria');
    expect(state().filtroArtista, 'Feria');
    expect(repo.consultas.length, llamadas);

    notifier().setFiltroArtista('');
    expect(state().filtroArtista, isNull);
  });

  test('setMostrarPasados recarga solo si cambia el valor', () async {
    notifier().setMostrarPasados(true); // ya era true
    expect(repo.consultas, isEmpty);

    notifier().setMostrarPasados(false);
    await Future<void>.delayed(Duration.zero);
    expect(state().mostrarPasados, isFalse);
    expect(repo.consultas.single.pasados, isFalse);
  });

  test('togglePasados invierte la bandera y recarga', () async {
    notifier().togglePasados();
    await Future<void>.delayed(Duration.zero);
    expect(state().mostrarPasados, isFalse);
    notifier().togglePasados();
    await Future<void>.delayed(Duration.zero);
    expect(state().mostrarPasados, isTrue);
    expect(repo.consultas, hasLength(2));
  });

  group('publishEvent', () {
    test('agrega el evento nuevo al principio y devuelve true', () async {
      await notifier().loadEvents();
      final ok = await notifier().publishEvent(
        nombre: 'Nuevo',
        tipo: 'concierto',
        fecha: '2030-01-01T10:00:00',
        lugar: 'Pasto',
        isPublished: true,
        ticketUrl: 'https://entradas.test/x',
        duracion: const Duration(hours: 3),
      );
      expect(ok, isTrue);
      expect(state().events.first.nombre, 'Nuevo');
      expect(state().events, hasLength(3));
      expect(repo.publicados.single['isPublished'], isTrue);
      expect(repo.publicados.single['ticketUrl'], 'https://entradas.test/x');
      expect(repo.publicados.single['duracion'], const Duration(hours: 3));
    });

    test('si falla devuelve false y deja el mensaje de error', () async {
      repo.error = 'Solo gestores';
      final ok = await notifier().publishEvent(
          nombre: 'x', tipo: 'otro', fecha: '2030-01-01', lugar: 'y');
      expect(ok, isFalse);
      expect(state().errorMessage, 'Solo gestores');
      expect(state().events, isEmpty);
    });
  });

  group('actualizarEvento', () {
    test('guarda los cambios y vuelve a cargar la agenda con su filtro',
        () async {
      notifier().setTipoFiltro('taller');
      await Future<void>.delayed(Duration.zero);
      repo.consultas.clear();
      final ok = await notifier().actualizarEvento('2', {'event_type': 'FERIA'},
          flyerBytes: [1, 2], flyerNombre: 'a.png');
      await Future<void>.delayed(Duration.zero);
      expect(ok, isTrue);
      expect(repo.consultas.single.tipo, 'taller');
      expect(state().status, EventsStatus.success);
      expect(repo.ediciones.single.cambios, {'event_type': 'FERIA'});
      expect(repo.ediciones.single.flyerBytes, 2);
      expect(repo.ediciones.single.flyerNombre, 'a.png');
    });

    test('si falla devuelve false y deja el mensaje de error', () async {
      await notifier().loadEvents();
      repo.errorCambio = 'Solo puedes editar tus eventos mientras están en revisión.';
      repo.consultas.clear();
      final ok = await notifier().actualizarEvento('2', {'title': 'X'});
      expect(ok, isFalse);
      expect(state().errorMessage,
          'Solo puedes editar tus eventos mientras están en revisión.');
      expect(repo.consultas, isEmpty);
    });
  });

  group('borrarEvento', () {
    test('lo quita de la agenda y devuelve true', () async {
      await notifier().loadEvents();
      final ok = await notifier().borrarEvento('1');
      expect(ok, isTrue);
      expect(state().events.map((e) => e.id), ['2']);
      expect(repo.borrados, ['1']);
    });

    test('si falla devuelve false, deja el mensaje y no quita nada', () async {
      await notifier().loadEvents();
      repo.errorCambio = 'Este evento ya no existe.';
      final ok = await notifier().borrarEvento('1');
      expect(ok, isFalse);
      expect(state().errorMessage, 'Este evento ya no existe.');
      expect(state().events, hasLength(2));
    });
  });

  group('eventDetailProvider', () {
    test('pide el detalle al repositorio', () async {
      repo.detalle = cobdEvento(id: '9', nombre: 'Detalle');
      final e = await container.read(eventDetailProvider('9').future);
      expect(e.nombre, 'Detalle');
    });

    test('propaga el error', () async {
      repo.error = 'boom';
      await expectLater(
          container.read(eventDetailProvider('9').future), throwsA('boom'));
    });
  });

  test('el lector de fotos por defecto devuelve los bytes de la foto', () async {
    final leer = container.read(leerBytesFotoProvider);
    final bytes = await leer(XFile.fromData(Uint8List.fromList([1, 2, 3])));
    expect(bytes, [1, 2, 3]);
  });
}
