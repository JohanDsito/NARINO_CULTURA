import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../shared/widgets/design/design.dart';
import '../../../../../shared/widgets/dialogs/confirmar_accion.dart';
import '../../../data/shipping_repository.dart';
import '../../providers/shipping_provider.dart';

/// Un paso del artista con confirmación: «Aceptar la cancelación» o «Recibí la devolución».
class PasoConfirmado extends ConsumerStatefulWidget {
  const PasoConfirmado({
    super.key,
    required this.etiqueta,
    required this.icono,
    required this.titulo,
    required this.descripcion,
    required this.hecho,
    required this.accion,
    required this.onCambio,
  });

  final String etiqueta;
  final IconData icono;
  final String titulo;
  final String descripcion;

  /// Lo que dice al terminar.
  final String hecho;
  final Future<void> Function(ShippingRepository repo) accion;

  /// Para volver a cargar las ventas.
  final VoidCallback onCambio;

  @override
  ConsumerState<PasoConfirmado> createState() => _PasoConfirmadoState();
}

class _PasoConfirmadoState extends ConsumerState<PasoConfirmado> {
  bool _enviando = false;

  Future<void> _dar() async {
    // Dos toques antes de que se redibuje el botón no abren dos confirmaciones ni llaman dos veces al servidor
    if (_enviando) return;
    _enviando = true;
    final messenger = ScaffoldMessenger.of(context);
    final contenedor = ProviderScope.containerOf(context, listen: false);
    final ok = await confirmarAccion(
      context,
      titulo: widget.titulo,
      mensaje: widget.descripcion,
      confirmar: widget.etiqueta,
    );
    if (!mounted) return;
    if (!ok) {
      _enviando = false;
      return;
    }
    setState(() {});
    try {
      await widget.accion(contenedor.read(shippingRepositoryProvider));
      messenger
        ..clearSnackBars()
        ..showSnackBar(SnackBar(content: Text(widget.hecho)));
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
  Widget build(BuildContext context) => NcPrimaryButton(
        label: widget.etiqueta,
        icon: widget.icono,
        loading: _enviando,
        onPressed: _enviando ? null : _dar,
      );
}
