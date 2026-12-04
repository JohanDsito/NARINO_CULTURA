import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/utils/glosario.dart';
import '../../../../../shared/widgets/design/design.dart';
import '../../../../../shared/widgets/dialogs/confirmar_accion.dart';
import '../../providers/cart_provider.dart';
import '../../providers/orders_provider.dart';

/// «No me interesa» (#508): el segundo postor rechaza la obra que se le ofreció; vuelve al catálogo y la orden
/// queda cancelada.
class RechazarOfertaBoton extends ConsumerStatefulWidget {
  const RechazarOfertaBoton({super.key, required this.orderId});

  final String orderId;

  @override
  ConsumerState<RechazarOfertaBoton> createState() => _RechazarOfertaBotonState();
}

class _RechazarOfertaBotonState extends ConsumerState<RechazarOfertaBoton> {
  bool _enviando = false;

  Future<void> _rechazar() async {
    // Se toman antes de esperar: si se sale de la pantalla, el aviso igual llega
    final messenger = ScaffoldMessenger.of(context);
    final contenedor = ProviderScope.containerOf(context, listen: false);
    final ok = await confirmarAccion(
      context,
      titulo: Glosario.rechazarOfertaTitulo,
      mensaje: Glosario.rechazarOfertaTexto,
      confirmar: Glosario.noMeInteresa,
      peligro: true,
    );
    if (!ok || !mounted) return;
    setState(() => _enviando = true);
    try {
      await contenedor.read(marketplaceRepositoryProvider).declineOffer(widget.orderId);
      messenger.showSnackBar(const SnackBar(content: Text(Glosario.ofertaRechazada)));
      contenedor.invalidate(orderDetailProvider(widget.orderId));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.toString())));
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) => NcSecondaryButton(
        label: Glosario.noMeInteresa,
        icon: Icons.close_rounded,
        onPressed: _enviando ? null : _rechazar,
      );
}
