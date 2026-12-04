import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/pilot/domain/pilot_questionnaire.dart';
import 'package:narino_cultura/features/pilot/domain/pilot_session.dart';
import 'package:narino_cultura/features/pilot/domain/pilot_task.dart';
import 'package:narino_cultura/features/pilot/presentation/providers/pilot_ui_state.dart';

import '../../support/pilot_falso.dart';

void main() {
  test('lee la prueba del backend con la tarea actual y su posición', () {
    final s = PilotSession.fromJson(sesionPilotoJson(actual: 'T4', estados: {'T1': 'terminada', 'T4': 'en_curso'}));
    expect((s.codigo, s.enlazada, s.terminada, s.maxAyudas), ('P01', false, false, 2));
    expect(s.tareaActual!.nombre, 'Seguir a un artista');
    expect(s.tareaActual!.enCurso, isTrue);
    expect(s.tareaActual!.inicio, DateTime.utc(2026, 12, 2, 14, 59));
    expect(s.numeroActual, 2);
    expect(s.ahora, DateTime.utc(2026, 12, 2, 15));
    expect((s.perfil, s.consentida, s.respondida), ('Creador', true, false));
  });

  test('al terminar no hay tarea actual', () {
    final s = PilotSession.fromJson(sesionPilotoJson(actual: null, terminada: true));
    expect(s.tareaActual, isNull);
    expect(s.terminada, isTrue);
  });

  test('con campos faltantes usa valores seguros', () {
    final s = PilotSession.fromJson({'tasks': [{'id': 'T1'}]});
    final t = s.tareas.single;
    expect((s.codigo, s.actual, s.maxAyudas, s.tareas.length), ('', null, 2, 1));
    expect((s.perfil, s.consentida, s.respondida), ('', false, false));
    expect((t.nombre, t.instruccion, t.maximo, t.estado, t.inicio, t.resultado, t.ayudas), ('', '', 0, 'pendiente', null, '', 0));
    expect(PilotSession.fromJson(const {}).tareas, isEmpty);
  });

  group('segundos de la tarea en curso', () {
    final enCurso = PilotSession.fromJson(sesionPilotoJson(estados: {'T1': 'en_curso'}));
    final llegada = DateTime(2026, 12, 2, 10);

    test('se miden con la hora del servidor, no con el reloj del celular', () {
      // El servidor dijo 15:00:00 y la tarea empezó 14:59:00; 10 s después en el celular van 70 s
      final estado = PilotUiState(codigo: 'ABC234', sesion: enCurso, recibida: llegada);
      expect(estado.segundosEnCurso(llegada.add(const Duration(seconds: 10))), 70);
      expect(estado.activo, isTrue);
    });

    test('un reloj de servidor anterior al inicio da cero', () {
      final adelantada = PilotSession.fromJson(sesionPilotoJson(estados: {'T1': 'en_curso'}, inicio: '2026-12-02T15:00:30Z'));
      expect(PilotUiState(codigo: 'X', sesion: adelantada, recibida: llegada).segundosEnCurso(llegada), 0);
    });

    test('sin tarea en curso o sin respuesta no hay tiempo', () {
      final pendiente = PilotSession.fromJson(sesionPilotoJson());
      expect(PilotUiState(codigo: 'X', sesion: pendiente, recibida: llegada).segundosEnCurso(llegada), isNull);
      expect(PilotUiState(codigo: 'X', sesion: enCurso).segundosEnCurso(llegada), isNull);
      expect(const PilotUiState().segundosEnCurso(llegada), isNull);
      expect(const PilotUiState().activo, isFalse);
    });
  });

  test('una tarea sabe si está en curso', () {
    const t = PilotTask(id: 'T1', nombre: 'n', instruccion: 'i', maximo: 1, estado: 'terminada');
    expect(t.enCurso, isFalse);
  });

  group('los textos del cuestionario', () {
    test('se leen del backend', () {
      final q = PilotQuestionnaire.fromJson(cuestionarioPilotoJson());
      expect(q.consentimiento, startsWith('Declaro'));
      expect(q.p('nombre'), 'Nombre completo');
      expect((q.itemsSus.length, q.fotos.length), (10, 2));
      expect(q.usoApps, ['Poco', 'Medio', 'Mucho']);
      expect(q.siTalVezNo, ['Sí', 'Tal vez', 'No']);
      expect(q.comparativa['Comprador'], ['minMusico']);
    });

    test('sin datos no rompen la pantalla: una pregunta que falta se ve con su clave', () {
      final q = PilotQuestionnaire.fromJson(const {});
      expect(q.consentimiento, '');
      expect(q.itemsSus, isEmpty);
      expect(q.comparativa, isEmpty);
      expect(q.p('municipio'), 'municipio');
    });
  });
}
