import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/archivos/regla_de_archivo.dart';
import '../../../../core/constants/limites.dart';
import '../../../../core/providers/leer_bytes_provider.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../core/utils/glosario.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../../../shared/widgets/dialogs/elegir_origen_foto.dart';
import '../../domain/envio_model.dart';
import '../../domain/transportadoras.dart';
import '../providers/shipping_provider.dart';

/// «Marcar como enviada»: la transportadora, la guía y, si quiere, el enlace de seguimiento y la foto de la guía. Los
/// mensajes son los del backend (`MarkShippedSerializer`) y la web.
class MarcarEnviadaForm extends ConsumerStatefulWidget {
  const MarcarEnviadaForm({super.key, required this.envio, required this.onListo, required this.onCancelar});

  final EnvioModel envio;

  /// Para volver a cargar las ventas.
  final VoidCallback onListo;
  final VoidCallback onCancelar;

  @override
  ConsumerState<MarcarEnviadaForm> createState() => _MarcarEnviadaFormState();
}

class _MarcarEnviadaFormState extends ConsumerState<MarcarEnviadaForm> {
  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();
  final _guia = TextEditingController();
  final _enlace = TextEditingController();
  String? _transportadora;
  XFile? _foto;
  String? _errorFoto;
  bool _enviando = false;
  AutovalidateMode _validar = AutovalidateMode.disabled;

  @override
  void dispose() {
    _guia.dispose();
    _enlace.dispose();
    super.dispose();
  }

  Future<void> _elegirFoto() async {
    final origen = await elegirOrigenFoto(context);
    if (origen == null) return;
    final foto = await _picker.pickImage(source: origen, maxWidth: 2400, imageQuality: 85);
    if (foto == null || !mounted) return;
    final bytes = await ref.read(leerBytesProvider)(foto);
    if (!mounted) return;
    final error = ReglaDeArchivo.errorDe(bytes, const [ReglaDeArchivo.imagen]);
    setState(() {
      _errorFoto = error;
      _foto = error == null ? foto : null;
    });
  }

  static String? _enlaceValido(String? v) {
    final t = (v ?? '').trim();
    return t.isEmpty || RegExp(r'^https?://', caseSensitive: false).hasMatch(t)
        ? null
        : 'Escribe un enlace que empiece por http:// o https://.';
  }

  Future<void> _marcar() async {
    // Dos toques antes de que se redibuje el botón no deben llamar dos veces al servidor
    if (_enviando) return;
    if (!_formKey.currentState!.validate()) {
      setState(() => _validar = AutovalidateMode.onUserInteraction);
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    // Se toma antes de esperar: si la persona sale mientras se guarda, `ref` ya no sirve
    final contenedor = ProviderScope.containerOf(context, listen: false);
    setState(() => _enviando = true);
    try {
      final foto = _foto == null ? null : await contenedor.read(archivoParaSubirProvider)(_foto!);
      await contenedor.read(shippingRepositoryProvider).marcarEnviada(
            widget.envio.id,
            transportadora: _transportadora!,
            guia: _guia.text.trim(),
            enlace: _enlace.text.trim(),
            foto: foto,
          );
      messenger
        ..clearSnackBars()
        ..showSnackBar(const SnackBar(content: Text('Le avisamos al comprador que su obra va en camino.')));
      if (mounted) widget.onListo();
    } catch (e) {
      messenger
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<String>(
            initialValue: _transportadora,
            isExpanded: true,
            autovalidateMode: _validar,
            decoration: const InputDecoration(labelText: 'Transportadora'),
            items: [
              for (final t in transportadoras.entries) DropdownMenuItem(value: t.key, child: Text(t.value)),
            ],
            validator: (v) => v == null ? 'Elige la transportadora.' : null,
            onChanged: _enviando ? null : (v) => setState(() => _transportadora = v),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _guia,
            maxLength: Limites.numeroDeGuia,
            autovalidateMode: _validar,
            decoration: const InputDecoration(labelText: 'Número de guía'),
            validator: (v) => (v ?? '').trim().isEmpty ? 'Escribe el número de guía.' : null,
          ),
          TextFormField(
            controller: _enlace,
            maxLength: Limites.enlace,
            keyboardType: TextInputType.url,
            autovalidateMode: _validar,
            decoration: const InputDecoration(labelText: 'Enlace de seguimiento (opcional)', errorMaxLines: 2),
            validator: _enlaceValido,
          ),
          Row(
            children: [
              Expanded(
                child: Text(
                  _foto == null ? 'Foto de la guía (opcional). Sirve de prueba si el envío se pierde.' : _foto!.name,
                  style: AppTypography.bodySmall(color: nc.textSecondary),
                ),
              ),
              if (_foto == null)
                TextButton.icon(
                  onPressed: _enviando ? null : _elegirFoto,
                  icon: const Icon(Icons.add_a_photo_outlined),
                  label: const Text('Agregar foto'),
                )
              else
                TextButton(
                  onPressed: _enviando ? null : () => setState(() => _foto = null),
                  child: const Text('Quitar'),
                ),
            ],
          ),
          if (_errorFoto != null) Text(_errorFoto!, style: AppTypography.bodySmall(color: nc.error)),
          const SizedBox(height: 8),
          NcPrimaryButton(
            label: TextosEntrega.marcarEnviada,
            icon: Icons.local_shipping_outlined,
            loading: _enviando,
            onPressed: _enviando ? null : _marcar,
          ),
          TextButton(onPressed: _enviando ? null : widget.onCancelar, child: const Text('Cancelar')),
        ],
      ),
    );
  }
}
