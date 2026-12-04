import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/nc_theme.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../domain/pilot_questionnaire.dart';
import '../providers/pilot_controller.dart';
import '../providers/pilot_provider.dart';
import '../widgets/pilot_options.dart';
import '../widgets/pilot_signature_controller.dart';
import '../widgets/pilot_signature_pad.dart';
import 'pilot_no_session_view.dart';

/// El consentimiento informado, antes de la T1 (#515): el texto del formato, la autorización, el nombre, el documento,
/// las dos preguntas y la firma dibujada en la pantalla. Lo que se escribe aquí solo lo ve el administrador.
class PilotConsentScreen extends ConsumerStatefulWidget {
  const PilotConsentScreen({super.key});

  @override
  ConsumerState<PilotConsentScreen> createState() => _PilotConsentScreenState();
}

class _PilotConsentScreenState extends ConsumerState<PilotConsentScreen> {
  final _nombre = TextEditingController();
  final _documento = TextEditingController();
  final _firma = PilotSignatureController();
  bool _autorizo = false;
  bool? _enDocumento;
  String? _fotos;
  Map<String, String> _errores = const {};
  bool _enviando = false;

  @override
  void dispose() {
    _nombre.dispose();
    _documento.dispose();
    _firma.dispose();
    super.dispose();
  }

  Future<void> _firmar() async {
    setState(() => _enviando = true);
    final errores = await ref.read(pilotControllerProvider.notifier).firmar({
      'autorizo': _autorizo,
      'nombre': _nombre.text.trim(),
      'documento': _documento.text.trim(),
      'nombreEnDocumento': _enDocumento,
      'fotos': _fotos ?? '',
      'firma': await _firma.png(),
    });
    if (!mounted) return;
    setState(() {
      _errores = errores;
      _enviando = false;
    });
    if (errores.isEmpty) context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    final estado = ref.watch(pilotControllerProvider);
    if (!estado.activo) return const PilotNoSessionView();
    final texto = Theme.of(context).textTheme;
    if (estado.sesion!.consentida) {
      return Scaffold(
        appBar: AppBar(title: const Text('Consentimiento informado')),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('Ya firmó el consentimiento. Siga con la tarea que indica la franja de arriba.', style: texto.bodyMedium),
            const SizedBox(height: 16),
            NcPrimaryButton(label: 'Ir al inicio', onPressed: () => context.go('/login')),
          ],
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Consentimiento informado')),
      body: ref.watch(pilotQuestionnaireProvider).when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (_, __) => Padding(
              padding: const EdgeInsets.all(20),
              child: Text(PilotController.sinConexion, style: texto.bodyMedium?.copyWith(color: context.nc.error)),
            ),
            data: _formulario,
          ),
    );
  }

  Widget _formulario(PilotQuestionnaire q) {
    final nc = context.nc;
    final texto = Theme.of(context).textTheme;
    final error = texto.bodySmall?.copyWith(color: nc.error);
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      children: [
        Text(q.consentimiento, style: texto.bodyMedium),
        const SizedBox(height: 12),
        CheckboxListTile(
          value: _autorizo,
          onChanged: (v) => setState(() => _autorizo = v == true),
          title: Text(q.p('autorizo')),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
        ),
        if (_errores['autorizo'] != null) Text(_errores['autorizo']!, style: error),
        const SizedBox(height: 12),
        TextField(
          controller: _nombre,
          maxLength: 150,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: q.p('nombre'), errorText: _errores['nombre']),
        ),
        TextField(
          controller: _documento,
          maxLength: 20,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(labelText: q.p('documento'), errorText: _errores['documento']),
        ),
        const SizedBox(height: 8),
        PilotOptions<bool>(
          pregunta: q.p('nombreEnDocumento'),
          opciones: const [(true, 'Sí'), (false, 'No')],
          valor: _enDocumento,
          onCambio: (v) => setState(() => _enDocumento = v),
          error: _errores['nombreEnDocumento'],
        ),
        const SizedBox(height: 16),
        PilotOptions<String>(
          pregunta: q.p('fotos'),
          opciones: [for (final f in q.fotos) (f, f)],
          valor: _fotos,
          onCambio: (v) => setState(() => _fotos = v),
          error: _errores['fotos'],
        ),
        const SizedBox(height: 16),
        PilotSignaturePad(controlador: _firma, etiqueta: q.p('firma'), error: _errores['firma']),
        const SizedBox(height: 16),
        if (_errores['general'] != null) ...[Text(_errores['general']!, style: error), const SizedBox(height: 8)],
        NcPrimaryButton(label: 'Firmar y empezar', loading: _enviando, onPressed: _enviando ? null : _firmar),
      ],
    );
  }
}
