// Herramienta de diseño: capturas de la franja del piloto con «Datos para esta tarea» (V-0036). Las tareas y sus
// datos salen del backend (`pilot_task_data.para_tarea` y las instrucciones de `pilot_guide_service`), en un JSON que
// se pasa con --dart-define=TAREAS=<archivo>, además de lo de `preview_support.dart`.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/pilot/presentation/providers/pilot_provider.dart';
import 'package:narino_cultura/features/pilot/presentation/widgets/pilot_frame.dart';

import '../support/pilot_falso.dart';
import 'preview_support.dart';

const _tareas = String.fromEnvironment('TAREAS');

/// La sesión de «Más de uno» con [actual] por hacer (o en curso) y las anteriores terminadas.
Map<String, dynamic> _sesion(List<dynamic> tareas, String actual, {bool enCurso = false}) {
  final ids = ['T1', 'T2', ...tareas.map((t) => (t as Map)['id'] as String)];
  final antes = ids.takeWhile((id) => id != actual).toSet();
  return {
    ...sesionPilotoJson(perfil: 'Más de uno', actual: actual),
    'tasks': [
      for (final id in ['T1', 'T2'])
        {'id': id, 'name': id, 'instruction': '', 'max_seconds': 240, 'status': 'terminada', 'result': 'S', 'helps': 0},
      for (final t in tareas.cast<Map<String, dynamic>>())
        {
          ...t,
          'status': t['id'] == actual
              ? (enCurso ? 'en_curso' : 'pendiente')
              : (antes.contains(t['id']) ? 'terminada' : 'pendiente'),
          'started_at': t['id'] == actual && enCurso ? '2026-12-02T14:59:00Z' : null,
          'result': antes.contains(t['id']) ? 'S' : '',
          'helps': 0,
        },
    ],
  };
}

Widget _pantalla() => Scaffold(
      appBar: AppBar(title: const Text('Nariño Cultura')),
      body: const Center(child: Text('La pantalla de la app sigue debajo de la franja.')),
    );

void main() {
  setUpAll(loadPreviewFonts);
  final tareas = _tareas.isEmpty ? const [] : jsonDecode(File(_tareas).readAsStringSync()) as List<dynamic>;

  for (final (actual, enCurso, alto) in [
    ('T3', false, 844.0),
    ('T4', true, 844.0),
    ('T5', false, 844.0),
    ('T5', true, 1500.0),
    ('T6', true, 844.0),
    ('T7', false, 844.0),
  ]) {
    for (final dark in [false, true]) {
      testWidgets('franja $actual', (t) async {
        if (tareas.isEmpty) throw StateError('Falta --dart-define=TAREAS=<archivo JSON con las tareas del backend>');
        FlutterSecureStorage.setMockInitialValues({'piloto_codigo': 'ABC234'});
        await capture(
          t,
          name: 'app_franja_${actual.toLowerCase()}${enCurso ? '_en_curso' : ''}${alto > 844 ? '_completa' : ''}',
          dark: dark,
          height: alto,
          overrides: [pilotServiceProvider.overrideWithValue(PilotServiceFalso(_sesion(tareas, actual, enCurso: enCurso)))],
          home: PilotFrame(child: _pantalla()),
        );
      });
    }
  }
}
