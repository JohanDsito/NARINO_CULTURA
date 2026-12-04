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

  /// Tras el primer intento de guardar, cada campo se vuelve a validar al editarlo (solo ese): su error se va al
  /// corregirlo, y un campo que aparece después (al cambiar de medio) no sale ya marcado.
  AutovalidateMode _validar = AutovalidateMode.disabled;

  @override
  void dispose() {
    for (final c in [_titular, _documento, _banco, _cuenta, _celular]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _guardar() async {
    if (!_formKey.currentState!.validate()) {
      setState(() => _validar = AutovalidateMode.onUserInteraction);
      return;
    }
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

  /// Los mensajes largos (el del documento) caben en dos líneas en vez de cortarse.
  static InputDecoration _decoracion(String etiqueta) => InputDecoration(labelText: etiqueta, errorMaxLines: 2);

  @override
  Widget build(BuildContext context) {
    final nequi = _medio == 'NEQUI';
    final campos = <Widget>[
      TextFormField(
        controller: _titular,
        maxLength: Limites.titularPago,
        autovalidateMode: _validar,
        decoration: _decoracion('Titular'),
        validator: (v) => (v ?? '').trim().isEmpty ? 'Escribe el nombre del titular.' : null,
      ),
      DropdownButtonFormField<String>(
        initialValue: _tipoDocumento,
        autovalidateMode: _validar,
        decoration: _decoracion('Tipo de documento'),
        items: const [
          DropdownMenuItem(value: 'CC', child: Text('Cédula de ciudadanía')),
          DropdownMenuItem(value: 'CE', child: Text('Cédula de extranjería')),
          DropdownMenuItem(value: 'NIT', child: Text('NIT')),
          DropdownMenuItem(value: 'PASAPORTE', child: Text('Pasaporte')),
        ],
        onChanged: (v) => setState(() => _tipoDocumento = v!),
      ),
      TextFormField(
        controller: _documento,
        maxLength: Limites.documentoPago,
        autovalidateMode: _validar,
        decoration: _decoracion('Número de documento'),
        validator: _regla(RegExp(r'^[0-9A-Za-z-]{5,20}$'),
            'Escribe el número de documento sin espacios ni puntos (5 a 20 caracteres).'),
      ),
      DropdownButtonFormField<String>(
        initialValue: _medio,
        autovalidateMode: _validar,
        decoration: _decoracion('¿Dónde recibes el pago?'),
        items: const [
          DropdownMenuItem(value: 'BANCO', child: Text('Cuenta bancaria')),
          DropdownMenuItem(value: 'NEQUI', child: Text('Nequi')),
        ],
        onChanged: (v) => setState(() => _medio = v!),
      ),
      // Con llave: al cambiar de medio, el campo nuevo no hereda el estado (ni el error) del que estaba en su lugar
      if (nequi)
        TextFormField(
          key: const ValueKey('celular'),
          controller: _celular,
          maxLength: Limites.celularNequi,
          keyboardType: TextInputType.phone,
          autovalidateMode: _validar,
          decoration: _decoracion('Celular de Nequi'),
          validator: _regla(RegExp(r'^3\d{9}$'), 'Escribe el celular de Nequi: 10 dígitos, empieza por 3.'),
        )
      else ...[
        TextFormField(
          key: const ValueKey('banco'),
          controller: _banco,
          maxLength: Limites.bancoPago,
          autovalidateMode: _validar,
          decoration: _decoracion('Banco'),
          validator: (v) => (v ?? '').trim().isEmpty ? 'Escribe el banco.' : null,
        ),
        DropdownButtonFormField<String>(
          key: const ValueKey('tipoCuenta'),
          initialValue: _tipoCuenta.isEmpty ? null : _tipoCuenta,
          autovalidateMode: _validar,
          decoration: _decoracion('Tipo de cuenta'),
          items: const [
            DropdownMenuItem(value: 'AHORROS', child: Text('Ahorros')),
            DropdownMenuItem(value: 'CORRIENTE', child: Text('Corriente')),
          ],
          validator: (v) => v == null ? 'Elige si la cuenta es de ahorros o corriente.' : null,
          onChanged: (v) => setState(() => _tipoCuenta = v!),
        ),
        TextFormField(
          key: const ValueKey('cuenta'),
          controller: _cuenta,
          maxLength: Limites.cuentaPago,
          keyboardType: TextInputType.number,
          autovalidateMode: _validar,
          decoration: _decoracion('Número de cuenta'),
          validator: _regla(RegExp(r'^\d{6,20}$'), 'Escribe el número de cuenta, solo dígitos (6 a 20).'),
        ),
      ],
    ];
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // El mismo aire entre todos los campos: el error de uno no se monta en la etiqueta del siguiente
          for (final campo in campos) ...[campo, const SizedBox(height: 16)],
          NcPrimaryButton(label: 'Guardar datos de pago', loading: _guardando, onPressed: _guardando ? null : _guardar),
        ],
      ),
    );
  }
}
