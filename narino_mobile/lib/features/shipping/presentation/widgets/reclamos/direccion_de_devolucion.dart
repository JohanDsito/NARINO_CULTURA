import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/constants/limites.dart';
import '../../../../../core/utils/glosario.dart';
import '../../../../../shared/widgets/design/design.dart';
import '../../../domain/reclamo_model.dart';
import '../../providers/shipping_provider.dart';

/// El artista sin dirección de devolución ni punto de entrega la escribe para dársela al comprador del retracto.
class DireccionDeDevolucion extends ConsumerStatefulWidget {
  const DireccionDeDevolucion({super.key, required this.reclamo, required this.onCambio});

  final ReclamoModel reclamo;

  /// Para volver a cargar las ventas.
  final VoidCallback onCambio;

  @override
  ConsumerState<DireccionDeDevolucion> createState() => _DireccionDeDevolucionState();
}

class _DireccionDeDevolucionState extends ConsumerState<DireccionDeDevolucion> {
  final _direccion = TextEditingController();
  String? _error;
  bool _enviando = false;

  @override
  void dispose() {
    _direccion.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    // Dos toques antes de que se redibuje el botón no deben llamar dos veces al servidor
    if (_enviando) return;
    final direccion = _direccion.text.trim();
    if (direccion.isEmpty) {
      setState(() => _error = 'Escribe la dirección de devolución.');
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final contenedor = ProviderScope.containerOf(context, listen: false);
    setState(() {
      _error = null;
      _enviando = true;
    });
    try {
      await contenedor.read(shippingRepositoryProvider).darDireccionDeDevolucion(widget.reclamo.id, direccion);
      messenger
        ..clearSnackBars()
        ..showSnackBar(const SnackBar(content: Text('Le dimos la dirección al comprador.')));
      if (mounted) widget.onCambio();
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
            controller: _direccion,
            maxLength: Limites.direccionDeDevolucion,
            enabled: !_enviando,
            decoration: InputDecoration(
              labelText: '${TextosReclamo.direccionDeDevolucion}: a dónde te la devuelven',
              errorText: _error,
            ),
          ),
          NcPrimaryButton(
            label: 'Dársela al comprador',
            icon: Icons.place_outlined,
            loading: _enviando,
            onPressed: _enviando ? null : _guardar,
          ),
        ],
      );
}
