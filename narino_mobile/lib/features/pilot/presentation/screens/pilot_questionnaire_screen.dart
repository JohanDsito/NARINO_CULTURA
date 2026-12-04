import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/nc_theme.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../domain/pilot_questionnaire.dart';
import '../providers/pilot_controller.dart';
import '../providers/pilot_provider.dart';
import '../widgets/pilot_options.dart';
import 'pilot_no_session_view.dart';

const _titulo = 'Cuestionario de la prueba piloto';
const _textos = ['utilPorque', 'usariaPorque', 'masUtil', 'masDificil', 'comentarios'];

/// El cuestionario del final (#515), con las preguntas y el orden del formato: sobre usted, su forma de trabajar hoy
/// (solo lo de su perfil), el SUS y la utilidad. El puntaje SUS lo calcula el servidor. Se responde una sola vez.
class PilotQuestionnaireScreen extends ConsumerStatefulWidget {
  const PilotQuestionnaireScreen({super.key});

  @override
  ConsumerState<PilotQuestionnaireScreen> createState() => _PilotQuestionnaireScreenState();
}

class _PilotQuestionnaireScreenState extends ConsumerState<PilotQuestionnaireScreen> {
  final _municipio = TextEditingController();
  final _minutos = <String, TextEditingController>{};
  final _abiertas = {for (final clave in _textos) clave: TextEditingController()};
  final _sus = List<int?>.filled(10, null);
  String? _usoApps;
  String? _util;
  String? _usaria;
  Map<String, String> _errores = const {};
  bool _enviando = false;

  @override
  void dispose() {
    _municipio.dispose();
    for (final c in [..._minutos.values, ..._abiertas.values]) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _minutosDe(String clave) => _minutos.putIfAbsent(clave, TextEditingController.new);

  Future<void> _enviar(List<String> deSuPerfil) async {
    setState(() => _enviando = true);
    final errores = await ref.read(pilotControllerProvider.notifier).responder({
      'municipio': _municipio.text.trim(),
      'usoApps': _usoApps ?? '',
      for (final clave in deSuPerfil) clave: _minutosDe(clave).text.trim(),
      'sus': _sus,
      'util': _util ?? '',
      'usaria': _usaria ?? '',
      for (final e in _abiertas.entries) e.key: e.value.text.trim(),
    });
    if (!mounted) return;
    setState(() {
      _errores = errores;
      _enviando = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final estado = ref.watch(pilotControllerProvider);
    if (!estado.activo) return const PilotNoSessionView();
    final sesion = estado.sesion!;
    final texto = Theme.of(context).textTheme;
    Widget aviso(String mensaje, {Widget? accion}) => Scaffold(
          appBar: AppBar(title: const Text(_titulo)),
          body: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(mensaje, style: texto.bodyMedium),
              if (accion != null) ...[const SizedBox(height: 16), accion],
            ],
          ),
        );
    if (sesion.respondida) {
      return aviso(
        'Sus respuestas quedaron guardadas. ¡Gracias por participar!',
        accion: NcSecondaryButton(
          label: 'Salir del modo piloto',
          onPressed: ref.read(pilotControllerProvider.notifier).salir,
        ),
      );
    }
    if (!sesion.terminada) {
      return aviso('El cuestionario se responde al terminar las tareas. Siga con la que indica la franja de arriba.');
    }
    return Scaffold(
      appBar: AppBar(title: const Text(_titulo)),
      body: ref.watch(pilotQuestionnaireProvider).when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => Padding(
              padding: const EdgeInsets.all(20),
              child: Text(PilotController.sinConexion, style: texto.bodyMedium?.copyWith(color: context.nc.error)),
            ),
            data: (q) => _formulario(q, q.comparativa[sesion.perfil] ?? const []),
          ),
    );
  }

  Widget _formulario(PilotQuestionnaire q, List<String> deSuPerfil) {
    final nc = context.nc;
    final texto = Theme.of(context).textTheme;
    final error = texto.bodySmall?.copyWith(color: nc.error);
    final siTalVezNo = [for (final v in q.siTalVezNo) (v, v)];
    Widget seccion(String clave) => Padding(
          padding: const EdgeInsets.only(top: 24, bottom: 8),
          child: Text(q.p(clave), style: texto.titleMedium),
        );
    Widget ayuda(String clave) => Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(q.p(clave), style: texto.bodySmall?.copyWith(color: nc.textSecondary)),
        );
    Widget abierta(String clave) => TextField(
          controller: _abiertas[clave],
          maxLength: 2000,
          minLines: 2,
          maxLines: 5,
          decoration: InputDecoration(labelText: q.p(clave), errorText: _errores[clave]),
        );
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 32),
      children: [
        seccion('sobreUsted'),
        TextField(
          controller: _municipio,
          maxLength: 80,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: q.p('municipio'), errorText: _errores['municipio']),
        ),
        PilotOptions<String>(
          pregunta: q.p('usoApps'),
          opciones: [for (final v in q.usoApps) (v, v)],
          valor: _usoApps,
          onCambio: (v) => setState(() => _usoApps = v),
          error: _errores['usoApps'],
        ),
        seccion('formaDeTrabajar'),
        ayuda('ayudaMinutos'),
        for (final clave in deSuPerfil)
          TextField(
            controller: _minutosDe(clave),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: q.p(clave), errorText: _errores[clave]),
          ),
        seccion('sus'),
        ayuda('ayudaSus'),
        for (final (n, item) in q.itemsSus.indexed)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: PilotOptions<int>(
              pregunta: '${n + 1}. $item',
              opciones: [for (var v = 1; v <= 5; v++) (v, '$v')],
              valor: _sus[n],
              onCambio: (v) => setState(() => _sus[n] = v),
            ),
          ),
        if (_errores['sus'] != null) Text(_errores['sus']!, style: error),
        seccion('utilidad'),
        PilotOptions<String>(
          pregunta: q.p('util'),
          opciones: siTalVezNo,
          valor: _util,
          onCambio: (v) => setState(() => _util = v),
          error: _errores['util'],
        ),
        abierta('utilPorque'),
        const SizedBox(height: 8),
        PilotOptions<String>(
          pregunta: q.p('usaria'),
          opciones: siTalVezNo,
          valor: _usaria,
          onCambio: (v) => setState(() => _usaria = v),
          error: _errores['usaria'],
        ),
        for (final clave in _textos.skip(1)) abierta(clave),
        const SizedBox(height: 16),
        if (_errores['general'] != null) ...[Text(_errores['general']!, style: error), const SizedBox(height: 8)],
        NcPrimaryButton(
          label: 'Enviar mis respuestas',
          loading: _enviando,
          onPressed: _enviando ? null : () => _enviar(deSuPerfil),
        ),
      ],
    );
  }
}
