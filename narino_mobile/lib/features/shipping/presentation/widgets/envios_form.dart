import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/limites.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../core/utils/glosario.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../domain/divipola_model.dart';
import '../../domain/envios_model.dart';
import '../providers/shipping_provider.dart';
import 'lugar_select.dart';

/// El formulario de «Envíos»; [inicial] es `null` si el artista todavía no los configura.
class EnviosForm extends ConsumerStatefulWidget {
  const EnviosForm({super.key, required this.divipola, required this.inicial});

  final DivipolaModel divipola;
  final EnviosModel? inicial;

  @override
  ConsumerState<EnviosForm> createState() => _EnviosFormState();
}

class _EnviosFormState extends ConsumerState<EnviosForm> {
  static const _tarifaInvalida = 'Escribe la tarifa en pesos, sin puntos ni comas.';
  static const _plazoInvalido = 'El plazo de despacho va de 1 a 10 días hábiles.';

  final _formKey = GlobalKey<FormState>();
  late final EnviosModel _de = widget.inicial ?? const EnviosModel();
  late String _origen = _de.origen;
  late bool _envia = _de.envia;
  late bool _recoger = _de.recoger;
  late final _local = TextEditingController(text: _de.tarifaLocal?.toString());
  late final _departamento = TextEditingController(text: _de.tarifaDepartamento?.toString());
  late final _nacional = TextEditingController(text: _de.tarifaNacional?.toString());
  late final _punto = TextEditingController(text: _de.puntoDeEntrega);
  late final _horario = TextEditingController(text: _de.horario);
  late final _devolucion = TextEditingController(text: _de.direccionDeDevolucion);
  late final _dias = TextEditingController(text: '${_de.diasDespacho}');
  bool _guardando = false;
  bool _sinForma = false;
  AutovalidateMode _validar = AutovalidateMode.disabled;

  @override
  void dispose() {
    for (final c in [_local, _departamento, _nacional, _punto, _horario, _devolucion, _dias]) {
      c.dispose();
    }
    super.dispose();
  }

  static int? _pesos(TextEditingController c) => c.text.trim().isEmpty ? null : int.parse(c.text.trim());

  static String? _tarifa(String? v) {
    final t = (v ?? '').trim();
    if (t.isEmpty) return null;
    // Solo se escriben dígitos; queda el tope del backend
    final n = int.tryParse(t);
    return n != null && n <= Limites.montoMaximo ? null : _tarifaInvalida;
  }

  String? _tarifaLocal(String? v) {
    final propio = _tarifa(v);
    if (propio != null) return propio;
    final ninguna = [_local, _departamento, _nacional].every((c) => c.text.trim().isEmpty);
    return ninguna ? 'Pon la tarifa de al menos una zona, o marca «gratis» (0).' : null;
  }

  static String? _plazo(String? v) {
    final n = int.tryParse((v ?? '').trim());
    return n == null || n < 1 || n > 10 ? _plazoInvalido : null;
  }

  Future<void> _guardar() async {
    // Dos toques antes de que se redibuje el botón no deben llamar dos veces al servidor
    if (_guardando) return;
    final valido = _formKey.currentState!.validate();
    setState(() {
      _sinForma = !_envia && !_recoger;
      _validar = AutovalidateMode.onUserInteraction;
    });
    if (!valido || _sinForma) return;
    final messenger = ScaffoldMessenger.of(context);
    // Se toma antes de esperar: si la persona sale mientras se guarda, `ref` ya no sirve
    final contenedor = ProviderScope.containerOf(context, listen: false);
    setState(() => _guardando = true);
    try {
      await contenedor.read(shippingRepositoryProvider).guardarEnvios(EnviosModel(
            origen: _origen,
            envia: _envia,
            tarifaLocal: _envia ? _pesos(_local) : null,
            tarifaDepartamento: _envia ? _pesos(_departamento) : null,
            tarifaNacional: _envia ? _pesos(_nacional) : null,
            recoger: _recoger,
            puntoDeEntrega: _recoger ? _punto.text.trim() : '',
            horario: _recoger ? _horario.text.trim() : '',
            direccionDeDevolucion: _devolucion.text.trim(),
            diasDespacho: int.parse(_dias.text.trim()),
          ));
      contenedor.invalidate(enviosProvider);
      messenger
        ..clearSnackBars()
        ..showSnackBar(const SnackBar(content: Text('Guardamos tus envíos.')));
      if (mounted) context.pop();
    } catch (e) {
      messenger
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(e.toString())));
      if (mounted) setState(() => _guardando = false);
    }
  }

  Widget _campoTarifa(String etiqueta, TextEditingController c, FormFieldValidator<String> validar) => TextFormField(
        controller: c,
        keyboardType: TextInputType.number,
        autovalidateMode: _validar,
        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9]'))],
        decoration: InputDecoration(labelText: etiqueta, hintText: TextosEntrega.noEnvioAEstaZona, errorMaxLines: 2),
        validator: validar,
      );

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final texto = AppTypography.bodyMedium(color: nc.textSecondary);
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Text(
            'Cómo entregas tus obras y cuánto cobras. Lo que pague el comprador por el envío te llega completo, sin '
            'comisión.',
            style: texto,
          ),
          if (widget.inicial == null) ...[
            const SizedBox(height: 12),
            NcBanner(
              accent: nc.oroA,
              icon: Icons.info_outline_rounded,
              message: 'Configura tus envíos para poder vender tus obras.',
            ),
          ],
          const SizedBox(height: 16),
          LugarSelect(
            divipola: widget.divipola,
            municipio: _origen,
            etiqueta: 'Municipio desde donde envías',
            autovalidateMode: _validar,
            onChanged: (m) => setState(() => _origen = m),
          ),
          const SizedBox(height: 16),
          Text('Formas de entrega', style: AppTypography.labelSemiBold(color: nc.textPrimary)),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text(TextosEntrega.envioTransportadora),
            value: _envia,
            onChanged: (v) => setState(() => _envia = v!),
          ),
          if (_envia) ...[
            _campoTarifa('A tu municipio', _local, _tarifaLocal),
            const SizedBox(height: 8),
            _campoTarifa('Al resto de tu departamento', _departamento, _tarifa),
            const SizedBox(height: 8),
            _campoTarifa('Al resto de Colombia', _nacional, _tarifa),
            const SizedBox(height: 4),
            Text('En pesos. Vacía: no envías a esa zona. 0: envío gratis.',
                style: AppTypography.bodySmall(color: nc.textMuted)),
          ],
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text(TextosEntrega.recogerEnPersona),
            value: _recoger,
            onChanged: (v) => setState(() => _recoger = v!),
          ),
          if (_recoger) ...[
            TextFormField(
              controller: _punto,
              maxLength: Limites.puntoDeEntrega,
              autovalidateMode: _validar,
              decoration: const InputDecoration(
                labelText: 'Dónde entregas',
                helperText: 'El comprador lo ve solo después de pagar.',
              ),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Escribe la dirección o el punto donde entregas.' : null,
            ),
            // El aire de los datos de pago: la ayuda de un campo no se monta en la etiqueta del siguiente
            const SizedBox(height: 16),
            TextFormField(
              controller: _horario,
              maxLength: Limites.horarioDeEntrega,
              decoration: const InputDecoration(
                labelText: 'Horario (opcional)',
                hintText: 'Lunes a viernes, 9 a. m. a 5 p. m.',
              ),
            ),
          ],
          if (_sinForma && !_envia && !_recoger)
            Text(
              'Elige al menos una forma de entrega: envío por transportadora o recoger en persona.',
              style: AppTypography.bodySmall(color: nc.error),
            ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _devolucion,
            maxLength: Limites.direccionDeDevolucion,
            decoration: const InputDecoration(
              labelText: '${TextosReclamo.direccionDeDevolucion} (opcional)',
              helperText: 'Si un comprador devuelve una obra por el derecho de retracto, se la damos. Vacía, le damos '
                  'el punto donde entregas.',
              helperMaxLines: 6,
            ),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _dias,
            keyboardType: TextInputType.number,
            autovalidateMode: _validar,
            inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9]'))],
            decoration: const InputDecoration(
              labelText: '${TextosEntrega.plazoDeDespacho} (días hábiles)',
              helperText: 'Cuánto te demoras en despachar o tener lista la obra después del pago.',
              helperMaxLines: 6,
            ),
            validator: _plazo,
          ),
          const SizedBox(height: 16),
          NcPrimaryButton(
            label: 'Guardar envíos',
            icon: Icons.check_rounded,
            loading: _guardando,
            onPressed: _guardando ? null : _guardar,
          ),
        ],
      ),
    );
  }
}
