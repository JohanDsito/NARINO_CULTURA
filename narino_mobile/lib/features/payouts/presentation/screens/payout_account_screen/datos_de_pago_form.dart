import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/constants/limites.dart';
import '../../../../../shared/widgets/design/design.dart';
import '../../../domain/datos_de_pago_model.dart';
import '../../providers/payouts_provider.dart';

/// El formulario de «Datos de pago», con las mismas reglas y mensajes del backend (y de la web).
class DatosDePagoForm extends ConsumerStatefulWidget {
  const DatosDePagoForm({super.key, required this.inicial});

  /// Lo que ya tiene guardado, o `null` si es la primera vez.
  final DatosDePagoModel? inicial;

  @override
  ConsumerState<DatosDePagoForm> createState() => _DatosDePagoFormState();
}

class _DatosDePagoFormState extends ConsumerState<DatosDePagoForm> {
  final _formKey = GlobalKey<FormState>();
  late final _titular = TextEditingController(text: widget.inicial?.titular);
  late final _documento = TextEditingController(text: widget.inicial?.numeroDocumento);
  late final _banco = TextEditingController(text: widget.inicial?.banco);
  late final _cuenta = TextEditingController(text: widget.inicial?.numeroCuenta);
  late final _celular = TextEditingController(text: widget.inicial?.celularNequi);
  late String _tipoDocumento = widget.inicial?.tipoDocumento ?? 'CC';
  late String _medio = widget.inicial?.medio ?? 'BANCO';
  late String _tipoCuenta = widget.inicial?.tipoCuenta ?? '';
  bool _guardando = false;

  @override
  void dispose() {
    for (final c in [_titular, _documento, _banco, _cuenta, _celular]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _guardando = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(payoutsRepositoryProvider).guardarDatosDePago(DatosDePagoModel(
            titular: _titular.text.trim(),
            tipoDocumento: _tipoDocumento,
            numeroDocumento: _documento.text.trim(),
            medio: _medio,
            banco: _banco.text.trim(),
            tipoCuenta: _tipoCuenta,
            numeroCuenta: _cuenta.text.trim(),
            celularNequi: _celular.text.trim(),
          ));
      ref
        ..invalidate(datosDePagoProvider)
        ..invalidate(misPagosProvider);
      messenger.showSnackBar(const SnackBar(content: Text('Guardamos tus datos de pago.')));
      if (mounted) context.pop();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.toString())));
      if (mounted) setState(() => _guardando = false);
    }
  }

  String? Function(String?) _regla(RegExp formato, String mensaje) =>
      (v) => formato.hasMatch(v?.trim() ?? '') ? null : mensaje;

  @override
  Widget build(BuildContext context) {
    final nequi = _medio == 'NEQUI';
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _titular,
            maxLength: Limites.titularPago,
            decoration: const InputDecoration(labelText: 'Titular'),
            validator: (v) => (v ?? '').trim().isEmpty ? 'Escribe el nombre del titular.' : null,
          ),
          DropdownButtonFormField<String>(
            initialValue: _tipoDocumento,
            decoration: const InputDecoration(labelText: 'Tipo de documento'),
            items: const [
              DropdownMenuItem(value: 'CC', child: Text('Cédula de ciudadanía')),
              DropdownMenuItem(value: 'CE', child: Text('Cédula de extranjería')),
              DropdownMenuItem(value: 'NIT', child: Text('NIT')),
              DropdownMenuItem(value: 'PASAPORTE', child: Text('Pasaporte')),
            ],
            onChanged: (v) => setState(() => _tipoDocumento = v!),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _documento,
            maxLength: Limites.documentoPago,
            decoration: const InputDecoration(labelText: 'Número de documento'),
            validator: _regla(RegExp(r'^[0-9A-Za-z-]{5,20}$'),
                'Escribe el número de documento sin espacios ni puntos (5 a 20 caracteres).'),
          ),
          DropdownButtonFormField<String>(
            initialValue: _medio,
            decoration: const InputDecoration(labelText: '¿Dónde recibes el pago?'),
            items: const [
              DropdownMenuItem(value: 'BANCO', child: Text('Cuenta bancaria')),
              DropdownMenuItem(value: 'NEQUI', child: Text('Nequi')),
            ],
            onChanged: (v) => setState(() => _medio = v!),
          ),
          const SizedBox(height: 12),
          if (nequi)
            TextFormField(
              controller: _celular,
              maxLength: Limites.celularNequi,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(labelText: 'Celular de Nequi'),
              validator: _regla(RegExp(r'^3\d{9}$'), 'Escribe el celular de Nequi: 10 dígitos, empieza por 3.'),
            )
          else ...[
            TextFormField(
              controller: _banco,
              maxLength: Limites.bancoPago,
              decoration: const InputDecoration(labelText: 'Banco'),
              validator: (v) => (v ?? '').trim().isEmpty ? 'Escribe el banco.' : null,
            ),
            DropdownButtonFormField<String>(
              initialValue: _tipoCuenta.isEmpty ? null : _tipoCuenta,
              decoration: const InputDecoration(labelText: 'Tipo de cuenta'),
              items: const [
                DropdownMenuItem(value: 'AHORROS', child: Text('Ahorros')),
                DropdownMenuItem(value: 'CORRIENTE', child: Text('Corriente')),
              ],
              validator: (v) => v == null ? 'Elige si la cuenta es de ahorros o corriente.' : null,
              onChanged: (v) => setState(() => _tipoCuenta = v!),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _cuenta,
              maxLength: Limites.cuentaPago,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Número de cuenta'),
              validator: _regla(RegExp(r'^\d{6,20}$'), 'Escribe el número de cuenta, solo dígitos (6 a 20).'),
            ),
          ],
          const SizedBox(height: 16),
          NcPrimaryButton(label: 'Guardar datos de pago', loading: _guardando, onPressed: _guardando ? null : _guardar),
        ],
      ),
    );
  }
}
