import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/nc_theme.dart';
import '../../../../core/utils/centavos.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../../marketplace/presentation/providers/orders_provider.dart';
import '../../data/shipping_repository.dart';
import '../../domain/cotizacion_model.dart';
import '../providers/shipping_provider.dart';
import '../widgets/direccion_de_entrega.dart';
import '../widgets/entrega_de_artista.dart';
import '../widgets/resumen_de_entrega.dart';

/// La cotización del carrito para una dirección (o sin dirección). El servidor calcula la zona y el costo.
final cotizacionCarritoProvider = FutureProvider.autoDispose.family<CotizacionModel, String?>(
    (ref, direccionId) => ref.read(shippingRepositoryProvider).cotizarCarrito(direccionId));

/// «Entrega» (V-0037): entre el carrito y el pago, cómo recibir las obras de cada artista y, si alguna va por
/// transportadora, a qué dirección. La orden se crea con lo elegido y el total que vio la persona.
class EntregaScreen extends ConsumerStatefulWidget {
  const EntregaScreen({super.key});

  @override
  ConsumerState<EntregaScreen> createState() => _EntregaScreenState();
}

class _EntregaScreenState extends ConsumerState<EntregaScreen> {
  /// La dirección elegida; null mientras se usa la principal.
  String? _direccion;
  final _elecciones = <String, String>{};
  bool _creando = false;

  void _snack(String m) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(m)));

  Future<void> _pagar(CotizacionModel cotizacion, String? direccionId) async {
    // Dos toques antes de que se redibuje el botón no deben llamar dos veces al servidor
    if (_creando) return;
    final totales = cotizacion.totales(_elecciones)!;
    // Se toma antes de esperar: si la persona sale mientras se crea la orden, `ref` ya no sirve
    final contenedor = ProviderScope.containerOf(context, listen: false);
    setState(() => _creando = true);
    try {
      final orden = await ref.read(ordersProvider.notifier).createOrder({
        'address_id': cotizacion.conEnvio(_elecciones) ? direccionId : null,
        'deliveries': cotizacion.entregas(_elecciones),
        'expected_total': decimalDe(totales.total),
      });
      if (!mounted) return;
      if (orden == null) {
        _snack(ref.read(ordersProvider).errorMessage ?? 'No se pudo crear la orden.');
        return;
      }
      context.pushReplacement('/marketplace/checkout?orderId=${orden.id}');
    } on TotalCambiado catch (e) {
      contenedor.invalidate(cotizacionCarritoProvider(direccionId));
      if (mounted) _snack('El total cambió a ${copDe(e.total)}. Revísalo y vuelve a pagar.');
    } finally {
      if (mounted) setState(() => _creando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final direcciones = ref.watch(direccionesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Entrega')),
      body: direcciones.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => _error(nc, e, () => ref.invalidate(direccionesProvider)),
        data: (lista) {
          final direccionId = _direccion ?? lista.firstOrNull?.id;
          final cotizacion = ref.watch(cotizacionCarritoProvider(direccionId));
          return cotizacion.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => _error(nc, e, () => ref.invalidate(cotizacionCarritoProvider(direccionId))),
            data: (c) {
              final totales = c.totales(_elecciones);
              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                children: [
                  if (!c.soloDePrueba) ...[
                    DireccionDeEntrega(
                      direcciones: lista,
                      elegida: direccionId,
                      habilitada: !_creando,
                      onChanged: (id) => setState(() => _direccion = id),
                    ),
                    const SizedBox(height: 12),
                  ],
                  for (final g in c.grupos) ...[
                    EntregaDeArtista(
                      grupo: g,
                      elegida: g.eleccion(_elecciones)?.metodo,
                      habilitada: !_creando,
                      onChanged: (m) => setState(() => _elecciones[g.artistaId] = m),
                    ),
                    const SizedBox(height: 12),
                  ],
                  ResumenDeEntrega(totales: totales),
                  const SizedBox(height: 16),
                  NcPrimaryButton(
                    label: totales == null ? 'Continuar al pago' : 'Pagar ${copDe(totales.total)}',
                    icon: Icons.lock_outline_rounded,
                    loading: _creando,
                    onPressed: totales == null || _creando ? null : () => _pagar(c, direccionId),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _error(NcColors nc, Object e, VoidCallback reintentar) => ListView(children: [
        NcEmptyState(
          icon: Icons.cloud_off_rounded,
          accent: nc.tomateA,
          title: 'No pudimos cotizar la entrega',
          message: e.toString(),
          actionLabel: 'Reintentar',
          onAction: reintentar,
        ),
      ]);
}
