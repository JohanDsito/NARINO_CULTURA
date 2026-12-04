import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/glosario.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../domain/envio_model.dart';
import '../providers/shipping_provider.dart';

/// «Confirmar entrega»: el código de 6 caracteres que el comprador muestra al recoger su obra.
class ConfirmarConCodigo extends ConsumerStatefulWidget {
  const ConfirmarConCodigo({super.key, required this.envio, required this.onListo});

  final EnvioModel envio;

  /// Para volver a cargar las ventas.
  final VoidCallback onListo;

  @override
  ConsumerState<ConfirmarConCodigo> createState() => _ConfirmarConCodigoState();
}

class _ConfirmarConCodigoState extends ConsumerState<ConfirmarConCodigo> {
  final _codigo = TextEditingController();
  String? _error;
  bool _enviando = false;

  @override
  void dispose() {
    _codigo.dispose();
    super.dispose();
  }

  Future<void> _confirmar() async {
    // Dos toques antes de que se redibuje el botón no deben llamar dos veces al servidor
    if (_enviando) return;
    // En mayúsculas, como lo muestra la orden del comprador
    final codigo = _codigo.text.trim().toUpperCase();
    if (codigo.isEmpty) {
      setState(() => _error = 'Escribe el código de entrega.');
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final contenedor = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _error = null;
      _enviando = true;
    });
    try {
      await contenedor.read(shippingRepositoryProvider).confirmarConCodigo(widget.envio.id, codigo);
      messenger
        ..clearSnackBars()
        ..showSnackBar(const SnackBar(content: Text('Listo: registramos la entrega.')));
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
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _codigo,
            maxLength: 6,
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.characters,
            decoration: InputDecoration(
              labelText: '${TextosEntrega.codigoDeEntrega} que te muestra el comprador',
              errorText: _error,
            ),
          ),
          NcPrimaryButton(
            label: TextosEntrega.confirmarEntrega,
            icon: Icons.verified_outlined,
            loading: _enviando,
            onPressed: _enviando ? null : _confirmar,
          ),
        ],
      );
}
