import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../../../core/utils/glosario.dart';
import '../../../shipping/presentation/widgets/entrega_de_la_orden.dart';
import '../providers/orders_provider.dart';
import '../widgets/tienda_ui.dart';
import 'checkout_screen/checkout_esperando.dart';
import 'checkout_screen/checkout_linea.dart';

/// Tiempo máximo esperando la confirmación de Wompi antes de dejar de
/// consultar (la persona puede volver a verificar manualmente).
const _kMaxEspera = Duration(minutes: 10);

/// Por debajo de este alto (un teléfono en horizontal), el botón de pagar no va fijo abajo.
const _altoMinimoBarraFija = 500.0;

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({
    super.key,
    required this.orderId,
    this.esperandoPago = false,
    this.ahora = DateTime.now,
  });

  final String orderId;

  /// La persona vuelve de Wompi (App Link): en vez de ofrecer pagar, espera la confirmación del pago.
  final bool esperandoPago;

  /// Reloj del sondeo de pago (se inyecta para no esperar los 10 minutos
  /// reales: `DateTime.now` no lo adelanta el reloj falso de los tests).
  final DateTime Function() ahora;

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  bool _submitting = false;
  bool _esperando = false;
  String? _pagoUrl;
  DateTime? _inicioEspera;
  late final OrdersNotifier _orders;

  @override
  void initState() {
    super.initState();
    // Se toma al inicio: en dispose ya no se puede usar `ref`.
    _orders = ref.read(ordersProvider.notifier);
    if (widget.esperandoPago) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _esperarConfirmacion();
      });
    }
  }

  @override
  void dispose() {
    // Antes el sondeo seguía para siempre aunque se saliera de la pantalla.
    _orders.stopPaymentPolling();
    super.dispose();
  }

  void _snack(String m) => ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(m)));

  Future<void> _abrirWompi() async {
    final uri = _pagoUrl == null ? null : Uri.tryParse(_pagoUrl!);
    if (uri == null) return;
    final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!ok && mounted) _snack('No se pudo abrir la página de pago.');
  }

  void _esperarConfirmacion() {
    _inicioEspera = widget.ahora();
    setState(() => _esperando = true);
    _orders.startPaymentPolling(
      orderId: widget.orderId,
      interval: const Duration(seconds: 5),
      onEstado: (estado) {
        if (!mounted) {
          _orders.stopPaymentPolling();
          return;
        }
        final terminal = estado == 'completado' ||
            estado == 'fallido' ||
            estado == 'reembolsado';
        if (terminal) {
          _orders.stopPaymentPolling();
          // En una subasta el resultado necesita el plazo: antes de él se reintenta con otra orden
          final orden =
              ref.read(orderDetailProvider(widget.orderId)).valueOrNull;
          final plazo = orden != null && orden.esSubasta
              ? orden.pagarAntesDe?.toUtc().toIso8601String()
              : null;
          context.go('/marketplace/payment-result?orderId=${widget.orderId}'
              '&success=${estado == 'completado'}'
              '${plazo == null ? '' : '&antes=${Uri.encodeQueryComponent(plazo)}'}');
          return;
        }
        if (widget.ahora().difference(_inicioEspera!) > _kMaxEspera) {
          _orders.stopPaymentPolling();
          setState(() => _esperando = false);
          _snack('Aún no recibimos la confirmación. Puedes verificar más tarde '
              'en "Mis compras".');
        }
      },
    );
  }

  Future<void> _pay() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      final url = await _orders.initiatePayment(widget.orderId);
      if (!mounted) return;
      if (url == null) {
        _snack(ref.read(ordersProvider).errorMessage ??
            'No se pudo iniciar el pago.');
        return;
      }
      _pagoUrl = url;
      await _abrirWompi();
      if (mounted) _esperarConfirmacion();
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final orderAsync = ref.watch(orderDetailProvider(widget.orderId));
    // MO-EXP-03: en un teléfono en horizontal queda poco alto. Ahí el botón va al final del contenido, que se
    // desplaza, en vez de fijo abajo, y el resumen con el total no queda tapado.
    final compacta = MediaQuery.sizeOf(context).height < _altoMinimoBarraFija;
    final order = orderAsync.valueOrNull;
    final boton = order == null
        ? null
        : _esperando
            // De vuelta desde Wompi no hay una página de pago que reabrir: solo se espera la confirmación
            ? _pagoUrl == null
                ? null
                : NcSecondaryButton(
                label: 'Volver a abrir Wompi',
                icon: Icons.open_in_new_rounded,
                onPressed: _abrirWompi,
              )
            : NcPrimaryButton(
                label: 'Pagar ${formatCOP(order.total)}',
                icon: Icons.credit_card_rounded,
                loading: _submitting,
                // V-0037: sin la entrega elegida no se paga
                onPressed: order.items.isEmpty || order.envios.isEmpty ? null : _pay,
              );

    return Scaffold(
      appBar: AppBar(title: const Text('Pagar')),
      body: orderAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ListView(children: [
          NcEmptyState(
            icon: Icons.cloud_off_rounded,
            accent: nc.tomateA,
            title: 'No pudimos cargar la orden',
            message: e.toString(),
            actionLabel: 'Reintentar',
            onAction: () => ref.invalidate(orderDetailProvider(widget.orderId)),
          ),
        ]),
        data: (order) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            if (_esperando) ...[
              const CheckoutEsperando(),
              const SizedBox(height: 16),
            ] else if (order.isPendiente && (order.esSubasta || order.envios.isEmpty)) ...[
              EntregaDeLaOrden(order: order),
              const SizedBox(height: 16),
            ],
            NcCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text('Resumen del pedido',
                            style: AppTypography.displaySemiBold(
                                color: nc.textPrimary)),
                      ),
                      Text(codigoOrden(order.id),
                          style:
                              AppTypography.labelMedium(color: nc.textMuted)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (order.items.isEmpty)
                    Text('Esta orden no tiene obras.',
                        style:
                            AppTypography.bodyMedium(color: nc.textSecondary))
                  else
                    for (final item in order.items) CheckoutLinea(item: item),
                  if (order.envios.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Row(
                        children: [
                          Text('Envío', style: AppTypography.bodyMedium(color: nc.textSecondary)),
                          const Spacer(),
                          Text(order.costoEnvio == 0 ? TextosEntrega.gratis : formatCOP(order.costoEnvio),
                              style: AppTypography.bodyMedium(color: nc.textPrimary)),
                        ],
                      ),
                    ),
                  Divider(height: 28, color: nc.border),
                  Row(
                    children: [
                      Text('Total',
                          style: AppTypography.labelSemiBold(
                              color: nc.textPrimary)),
                      const Spacer(),
                      Text(formatCOP(order.total),
                          style: AppTypography.price(color: nc.tienda.ink)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            NcBanner(
              accent: nc.successA,
              icon: Icons.verified_user_outlined,
              message: 'Pago seguro con Wompi. Tus datos de tarjeta nunca se '
                  'guardan en Nariño Cultura.',
            ),
            if (compacta && boton != null) ...[
              const SizedBox(height: 16),
              boton,
            ],
          ],
        ),
      ),
      bottomNavigationBar: boton == null || compacta
          ? null
          : NcGlassBottomBar(child: boton),
    );
  }
}
