import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/nc_theme.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../domain/pilot_task.dart';
import '../providers/pilot_controller.dart';
import '../providers/pilot_provider.dart';
import '../providers/pilot_ui_state.dart';
import 'pilot_task_data_view.dart';

String _reloj(int segundos) => '${segundos ~/ 60}:${(segundos % 60).toString().padLeft(2, '0')}';

/// La franja de la prueba piloto guiada, arriba de todas las pantallas. Primero lleva al consentimiento; luego muestra
/// la tarea que sigue con su instrucción, el tiempo y los botones del participante (la plataforma detecta sola cuándo
/// termina cada tarea), y al final lleva al cuestionario (#515).
class PilotBanner extends ConsumerStatefulWidget {
  const PilotBanner({super.key});

  @override
  ConsumerState<PilotBanner> createState() => _PilotBannerState();
}

class _PilotBannerState extends ConsumerState<PilotBanner> {
  Timer? _tic;
  bool _verInstruccion = false;

  /// Al pedir pasar a la siguiente («No pude», o «Tarea finalizada» sin que la plataforma encontrara la tarea hecha):
  /// el texto del botón que pasa. Mientras es null se ven los botones de la tarea.
  String? _pasar;
  String? _tareaVista;

  @override
  void dispose() {
    _tic?.cancel();
    super.dispose();
  }

  /// El reloj de la tarea solo corre mientras hay una en curso.
  void _sincronizarReloj(bool enCurso) {
    if (enCurso && _tic == null) {
      _tic = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
    } else if (!enCurso) {
      _tic?.cancel();
      _tic = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final estado = ref.watch(pilotControllerProvider);
    final control = ref.read(pilotControllerProvider.notifier);
    final sesion = estado.sesion!;
    final tarea = sesion.tareaActual;
    _sincronizarReloj(tarea?.enCurso == true);
    if (tarea?.id != _tareaVista) {
      // Tarea nueva: se lee su instrucción y se olvida la confirmación de la anterior
      _tareaVista = tarea?.id;
      _verInstruccion = false;
      _pasar = null;
    }
    final nc = context.nc;
    final texto = Theme.of(context).textTheme;

    return Material(
      color: nc.bgCard,
      elevation: 2,
      child: SafeArea(
        bottom: false,
        // Con los datos de la T5 la franja crece: hasta media pantalla, y lo demás se desplaza
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height / 2),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  tarea == null || !sesion.consentida
                      ? 'Prueba piloto ${sesion.codigo}'
                      : 'Prueba piloto · Tarea ${sesion.numeroActual} de ${sesion.tareas.length}',
                  style: texto.labelMedium?.copyWith(color: nc.textSecondary),
                ),
                const SizedBox(height: 4),
                if (!sesion.consentida)
                  ..._paso('Antes de empezar, lea y firme el consentimiento informado.', 'Leer y firmar',
                      '/piloto/consentimiento', texto)
                else if (tarea != null)
                  ..._tarea(estado, tarea, control, texto)
                else if (!sesion.respondida)
                  ..._paso('Terminaste las tareas. Ahora responde el cuestionario: son unos minutos.',
                      'Responder el cuestionario', '/piloto/cuestionario', texto)
                else
                  ..._terminada(control, texto),
                if (estado.error != null) ...[
                  const SizedBox(height: 6),
                  Text(estado.error!, style: texto.bodySmall?.copyWith(color: nc.error)),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Un paso fuera de las tareas: el aviso y el botón que lleva a su pantalla.
  List<Widget> _paso(String aviso, String boton, String ruta, TextTheme texto) => [
        Text(aviso, style: texto.bodyMedium),
        const SizedBox(height: 8),
        NcPrimaryButton(label: boton, onPressed: () => ref.read(pilotNavegarProvider)(ruta)),
      ];

  List<Widget> _terminada(PilotController control, TextTheme texto) => [
        Text('Terminaste la prueba. ¡Gracias por participar!', style: texto.bodyMedium),
        const SizedBox(height: 8),
        NcSecondaryButton(label: 'Salir del modo piloto', onPressed: control.salir),
      ];

  List<Widget> _tarea(PilotUiState estado, PilotTask tarea, PilotController control, TextTheme texto) {
    final nc = context.nc;
    // Mientras va un botón al servidor, los demás esperan
    final libre = !estado.ocupado;
    final instruccion = Text(tarea.instruccion, style: texto.bodyMedium);
    if (!tarea.enCurso) {
      return [
        Text(tarea.nombre, style: texto.titleSmall),
        const SizedBox(height: 4),
        instruccion,
        if (tarea.datos != null) PilotTaskDataView(datos: tarea.datos!),
        const SizedBox(height: 8),
        NcPrimaryButton(label: 'Empezar', onPressed: libre ? control.empezar : null),
      ];
    }
    final segundos = estado.segundosEnCurso(DateTime.now()) ?? 0;
    final tiempo = segundos > tarea.maximo ? 'Se acabó el tiempo' : '${_reloj(segundos)} de ${_reloj(tarea.maximo)}';
    return [
      Row(
        children: [
          Expanded(child: Text(tarea.nombre, style: texto.titleSmall)),
          Text(tiempo, style: texto.labelLarge?.copyWith(color: nc.textSecondary)),
        ],
      ),
      TextButton(
        onPressed: () => setState(() => _verInstruccion = !_verInstruccion),
        child: Text(_verInstruccion ? 'Ocultar la instrucción' : 'Ver la instrucción'),
      ),
      if (_verInstruccion) instruccion,
      if (tarea.datos != null) PilotTaskDataView(datos: tarea.datos!),
      const SizedBox(height: 4),
      if (_pasar != null)
        Row(
          children: [
            Expanded(child: Text('¿Pasar a la siguiente tarea?', style: texto.bodyMedium)),
            TextButton(onPressed: () => setState(() => _pasar = null), child: const Text('Seguir intentando')),
            TextButton(
              onPressed: libre ? control.noPude : null,
              child: Text(_pasar!),
            ),
          ],
        )
      else ...[
        // La plataforma detecta sola cuándo termina; con el botón lo revisa en ese momento (6-dic)
        NcPrimaryButton(
          label: 'Tarea finalizada, siguiente',
          onPressed: libre
              ? () async {
                  final terminada = await control.tareaFinalizada();
                  if (!terminada && mounted) setState(() => _pasar = 'Pasar a la siguiente');
                }
              : null,
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Expanded(
              child: NcSecondaryButton(
                label: tarea.ayudas == 0 ? 'Necesito ayuda' : 'Necesito ayuda (${tarea.ayudas})',
                onPressed: libre ? control.pedirAyuda : null,
              ),
            ),
            const SizedBox(width: 8),
            TextButton(onPressed: () => setState(() => _pasar = 'Sí, no pude'), child: const Text('No pude')),
          ],
        ),
      ],
    ];
  }
}
