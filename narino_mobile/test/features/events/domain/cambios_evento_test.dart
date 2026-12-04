import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/events/domain/cambios_evento.dart';

import '../../../support/cobd_eventos.dart';

void main() {
  final inicio = DateTime.utc(2030, 3, 14, 0, 30); // 13 de marzo, 19:30 en Bogotá
  final original = cobdEvento(
    nombre: 'Noche de Sones',
    tipo: 'concierto',
    lugar: 'Teatro Imperial',
    descripcion: 'Música del Pacífico',
    flyerUrl: 'https://cdn.test/afiche.jpg',
    ticketUrl: 'https://entradas.test/sones',
    fecha: inicio,
    fechaFin: inicio.add(const Duration(minutes: 150)),
  );

  Map<String, String> cambios({
    String nombre = 'Noche de Sones',
    String tipo = 'concierto',
    String lugar = 'Teatro Imperial',
    String descripcion = 'Música del Pacífico',
    String imagenUrl = '',
    String entradasUrl = 'https://entradas.test/sones',
    DateTime? desde,
    Duration duracion = const Duration(minutes: 150),
  }) =>
      cambiosDelEvento(
        original,
        nombre: nombre,
        tipo: tipo,
        lugar: lugar,
        descripcion: descripcion,
        imagenUrl: imagenUrl,
        entradasUrl: entradasUrl,
        inicio: desde ?? inicio.toLocal(),
        duracion: duracion,
      );

  test('sin cambios no manda nada, aunque la fecha llegue en hora local', () {
    expect(cambios(), isEmpty);
  });

  test('manda solo los textos que cambiaron, con los nombres del backend', () {
    expect(cambios(nombre: 'Noche de Marimba', lugar: 'Casa de la Cultura'), {
      'title': 'Noche de Marimba',
      'location': 'Casa de la Cultura',
    });
  });

  test('el tipo va en mayúsculas', () {
    expect(cambios(tipo: 'taller'), {'event_type': 'TALLER'});
  });

  test('la descripción y las entradas se pueden vaciar', () {
    expect(cambios(descripcion: '', entradasUrl: ''),
        {'description': '', 'ticket_url': ''});
  });

  test('un evento sin descripción ni entradas no cuenta los campos vacíos como cambio', () {
    final sinTextos = cobdEvento(fecha: inicio, fechaFin: inicio.add(const Duration(hours: 2)));
    expect(
        cambiosDelEvento(
          sinTextos,
          nombre: sinTextos.nombre,
          tipo: sinTextos.tipo,
          lugar: sinTextos.lugar,
          descripcion: '',
          imagenUrl: '',
          entradasUrl: '',
          inicio: inicio,
          duracion: const Duration(hours: 2),
        ),
        isEmpty);
  });

  test('la imagen solo cambia con un enlace nuevo: vacío o el mismo no la tocan', () {
    expect(cambios(imagenUrl: ''), isEmpty);
    expect(cambios(imagenUrl: 'https://cdn.test/afiche.jpg'), isEmpty);
    expect(cambios(imagenUrl: 'https://cdn.test/otro.jpg'),
        {'image_url': 'https://cdn.test/otro.jpg'});
  });

  test('mover el inicio manda inicio y fin en UTC, con la misma duración', () {
    final nuevo = DateTime(2030, 3, 20, 18);
    expect(cambios(desde: nuevo), {
      'start_date': nuevo.toUtc().toIso8601String(),
      'end_date': nuevo.add(const Duration(minutes: 150)).toUtc().toIso8601String(),
    });
  });

  test('cambiar solo la duración manda solo el fin', () {
    expect(cambios(duracion: const Duration(hours: 3)), {
      'end_date': inicio.add(const Duration(hours: 3)).toIso8601String(),
    });
  });

  test('sin fecha de fin guardada, el fin de referencia es 2 horas después', () {
    final sinFin = cobdEvento(fecha: inicio);
    expect(
        cambiosDelEvento(
          sinFin,
          nombre: sinFin.nombre,
          tipo: sinFin.tipo,
          lugar: sinFin.lugar,
          descripcion: '',
          imagenUrl: '',
          entradasUrl: '',
          inicio: inicio,
          duracion: const Duration(hours: 2),
        ),
        isEmpty);
  });

  test('duracionDe: hasta el fin guardado o 2 horas', () {
    expect(duracionDe(original), const Duration(minutes: 150));
    expect(duracionDe(cobdEvento(fecha: inicio)), const Duration(hours: 2));
  });
}
