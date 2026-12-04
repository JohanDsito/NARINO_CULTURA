import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/constants/limites.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../core/utils/telefono.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../domain/direccion_model.dart';
import '../providers/shipping_provider.dart';
import '../widgets/lugar_select.dart';

/// Agregar o editar una dirección de «Mis direcciones» (V-0037), con las mismas reglas y mensajes del backend y de
/// la web. Al guardar vuelve con la dirección guardada.
class DireccionFormScreen extends ConsumerStatefulWidget {
  const DireccionFormScreen({super.key, this.direccion});

  /// La que se edita, o `null` para una nueva.
  final DireccionModel? direccion;

  @override
  ConsumerState<DireccionFormScreen> createState() => _DireccionFormScreenState();
}

class _DireccionFormScreenState extends ConsumerState<DireccionFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _destinatario = TextEditingController(text: widget.direccion?.destinatario);
  late final _telefono = TextEditingController(text: widget.direccion?.telefono);
  late final _direccion = TextEditingController(text: widget.direccion?.direccion);
  late final _barrio = TextEditingController(text: widget.direccion?.barrio);
  late final _indicaciones = TextEditingController(text: widget.direccion?.indicaciones);
  late String _municipio = widget.direccion?.municipio ?? '';
  late bool _principal = widget.direccion?.principal ?? false;
  bool _guardando = false;
  AutovalidateMode _validar = AutovalidateMode.disabled;

  @override
  void dispose() {
    for (final c in [_destinatario, _telefono, _direccion, _barrio, _indicaciones]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    // Dos toques antes de que se redibuje el botón no deben llamar dos veces al servidor
    if (_guardando) return;
    if (!_formKey.currentState!.validate()) {
      setState(() => _validar = AutovalidateMode.onUserInteraction);
      return;
    }
    setState(() => _guardando = true);
    final messenger = ScaffoldMessenger.of(context);
    // Se toma antes de esperar: si la persona sale mientras se guarda, `ref` ya no sirve
    final contenedor = ProviderScope.containerOf(context, listen: false);
    final nueva = widget.direccion == null;
    try {
      final guardada = await contenedor.read(shippingRepositoryProvider).guardarDireccion(DireccionModel(
            id: widget.direccion?.id ?? '',
            destinatario: _destinatario.text.trim(),
            telefono: _telefono.text.trim(),
            municipio: _municipio,
            direccion: _direccion.text.trim(),
            barrio: _barrio.text.trim(),
            indicaciones: _indicaciones.text.trim(),
            principal: _principal,
          ));
      contenedor.invalidate(direccionesProvider);
      messenger
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(nueva ? 'Guardamos tu dirección.' : 'Guardamos los cambios de la dirección.')));
      if (mounted) context.pop(guardada);
    } catch (e) {
      messenger
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(e.toString())));
      if (mounted) setState(() => _guardando = false);
    }
  }

  static String? _obligatorio(String? v, String mensaje) => (v ?? '').trim().isEmpty ? mensaje : null;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final divipola = ref.watch(divipolaProvider);
    return Scaffold(
      appBar: AppBar(title: Text(widget.direccion == null ? 'Nueva dirección' : 'Editar dirección')),
      body: divipola.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ListView(children: [
          NcEmptyState(
            icon: Icons.cloud_off_rounded,
            accent: nc.tomateA,
            title: 'No pudimos cargar los municipios',
            message: e.toString(),
            actionLabel: 'Reintentar',
            onAction: () => ref.invalidate(divipolaProvider),
          ),
        ]),
        data: (lugares) => Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              TextFormField(
                controller: _destinatario,
                maxLength: Limites.destinatario,
                autovalidateMode: _validar,
                decoration: const InputDecoration(labelText: '¿Quién recibe?'),
                validator: (v) => _obligatorio(v, 'Escribe quién recibe.'),
              ),
              TextFormField(
                controller: _telefono,
                maxLength: Limites.telefonoDestinatario,
                keyboardType: TextInputType.phone,
                autovalidateMode: _validar,
                decoration: const InputDecoration(labelText: 'Teléfono de quien recibe'),
                validator: (v) => _obligatorio(v, 'Escribe el teléfono de quien recibe.') ?? validarTelefono(v),
              ),
              LugarSelect(
                divipola: lugares,
                municipio: _municipio,
                autovalidateMode: _validar,
                onChanged: (m) => setState(() => _municipio = m),
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _direccion,
                maxLength: Limites.direccion,
                autovalidateMode: _validar,
                decoration: const InputDecoration(labelText: 'Dirección'),
                validator: (v) => _obligatorio(v, 'Escribe la dirección.'),
              ),
              TextFormField(
                controller: _barrio,
                maxLength: Limites.barrio,
                decoration: const InputDecoration(labelText: 'Barrio (opcional)'),
              ),
              TextFormField(
                controller: _indicaciones,
                maxLength: Limites.indicaciones,
                maxLines: 3,
                minLines: 1,
                decoration: const InputDecoration(
                  labelText: 'Indicaciones para la entrega (opcional)',
                  helperText: 'Apartamento, torre, a quién preguntar…',
                ),
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Usarla como dirección principal'),
                value: _principal,
                onChanged: (v) => setState(() => _principal = v),
              ),
              const SizedBox(height: 16),
              NcPrimaryButton(
                label: 'Guardar dirección',
                icon: Icons.check_rounded,
                loading: _guardando,
                onPressed: _guardando ? null : _guardar,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
