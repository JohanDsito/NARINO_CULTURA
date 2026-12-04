import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../core/utils/centavos.dart';
import '../../../../core/utils/glosario.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../../marketplace/domain/order_model.dart';
import '../../../marketplace/presentation/providers/orders_provider.dart';
import '../../data/shipping_repository.dart';
import '../../domain/cotizacion_model.dart';
import '../providers/shipping_provider.dart';
import 'direccion_de_entrega.dart';
import 'entrega_de_artista.dart';
import 'resumen_de_entrega.dart';

/// La cotización de la entrega de una orden por pagar, para una dirección.
final cotizacionOrdenProvider = FutureProvider.autoDispose.family<CotizacionModel, (String, String?)>(
    (ref, clave) => ref.read(shippingRepositoryProvider).cotizarOrden(clave.$1, clave.$2));

/// La entrega de una orden por pagar que no la eligió en el carrito: una subasta ganada o una compra de antes de la
/// 1.15.0. Sin entrega se abre sola (no se puede pagar sin ella); con entrega, se cambia solo si la persona lo pide.
class EntregaDeLaOrden extends ConsumerStatefulWidget {
  const EntregaDeLaOrden({super.key, required this.order});

  final OrderModel order;

  @override
  ConsumerState<EntregaDeLaOrden> createState() => _EntregaDeLaOrdenState();
}

class _EntregaDeLaOrdenState extends ConsumerState<EntregaDeLaOrden> {
  late bool _abierta = widget.order.envios.isEmpty;
  String? _direccion;
  final _elecciones = <String, String>{};
  bool _guardando = false;

  Future<void> _guardar(CotizacionModel c, String? direccionId) async {
    // Dos toques antes de que se redibuje el botón no deben llamar dos veces al servidor
    if (_guardando) return;
    final messenger = ScaffoldMessenger.of(context);
    // Se toma antes de esperar: si la persona sale mientras se guarda, `ref` ya no sirve
    final contenedor = ProviderScope.containerOf(context, listen: false);
    final total = c.totales(_elecciones)!.total;
    setState(() => _guardando = true);
    try {
      await contenedor.read(shippingRepositoryProvider).fijarEntrega(
            widget.order.id,
            direccionId: c.conEnvio(_elecciones) ? direccionId : null,
            entregas: c.entregas(_elecciones)!,
            total: total,
          );
      messenger..clearSnackBars()..showSnackBar(const SnackBar(content: Text('Guardamos la entrega. Ya puedes pagar.')));
      contenedor.invalidate(orderDetailProvider(widget.order.id));
      if (mounted) setState(() => _abierta = false);
    } on TotalCambiado catch (e) {
      messenger..clearSnackBars()..showSnackBar(SnackBar(content: Text('El total cambió a ${copDe(e.total)}. Revísalo y vuelve a guardar.')));
      contenedor.invalidate(cotizacionOrdenProvider((widget.order.id, direccionId)));
    } catch (e) {
      messenger..clearSnackBars()..showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    if (!_abierta) {
      return Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => setState(() => _abierta = true),
          icon: const Icon(Icons.local_shipping_outlined),
          label: const Text('Cambiar la entrega'),
        ),
      );
    }
    final direcciones = ref.watch(direccionesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(TextosEntrega.eligeComoRecibir, style: AppTypography.displaySemiBold(color: nc.textPrimary)),
        const SizedBox(height: 12),
        direcciones.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => _error(nc, e, () => ref.invalidate(direccionesProvider)),
          data: (lista) {
            final direccionId = _direccion ?? lista.firstOrNull?.id;
            final clave = (widget.order.id, direccionId);
            return ref.watch(cotizacionOrdenProvider(clave)).when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (e, _) => _error(nc, e, () => ref.invalidate(cotizacionOrdenProvider(clave))),
                  data: (c) {
                    final totales = c.totales(_elecciones);
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (!c.soloDePrueba) ...[
                          DireccionDeEntrega(
                            direcciones: lista,
                            elegida: direccionId,
                            habilitada: !_guardando,
                            onChanged: (id) => setState(() => _direccion = id),
                          ),
                          const SizedBox(height: 12),
                        ],
                        for (final g in c.grupos) ...[
                          EntregaDeArtista(
                            grupo: g,
                            elegida: g.eleccion(_elecciones)?.metodo,
                            habilitada: !_guardando,
                            onChanged: (m) => setState(() => _elecciones[g.artistaId] = m),
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (totales != null) ...[
                          ResumenDeEntrega(totales: totales),
                          const SizedBox(height: 12),
                        ],
                        NcPrimaryButton(
                          label: 'Guardar la entrega',
                          icon: Icons.check_rounded,
                          loading: _guardando,
                          onPressed: totales == null || _guardando ? null : () => _guardar(c, direccionId),
                        ),
                        if (widget.order.envios.isNotEmpty)
                          TextButton(
                            onPressed: _guardando ? null : () => setState(() => _abierta = false),
                            child: const Text('Cancelar'),
                          ),
                      ],
                    );
                  },
                );
          },
        ),
      ],
    );
  }

  Widget _error(NcColors nc, Object e, VoidCallback reintentar) => NcEmptyState(
        icon: Icons.cloud_off_rounded,
        accent: nc.tomateA,
        title: 'No pudimos cotizar la entrega',
        message: e.toString(),
        actionLabel: 'Reintentar',
        onAction: reintentar,
      );
}
