import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../core/utils/glosario.dart';
import '../../../../shared/widgets/design/design.dart';
import '../providers/orders_provider.dart';
import '../widgets/tienda_ui.dart';
import 'order_detail_screen/rechazar_oferta_boton.dart';
import '../../../shipping/presentation/widgets/envio_del_comprador.dart';

class OrderDetailScreen extends ConsumerWidget {
  const OrderDetailScreen({super.key, required this.orderId});

  final String orderId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nc = context.nc;
    final orderAsync = ref.watch(orderDetailProvider(orderId));

    return Scaffold(
      appBar: AppBar(title: Text('Orden ${codigoOrden(orderId)}')),
      body: orderAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ListView(children: [
          NcEmptyState(
            icon: Icons.cloud_off_rounded,
            accent: nc.tomateA,
            title: 'No pudimos cargar la orden',
            message: e.toString(),
            actionLabel: 'Reintentar',
            onAction: () => ref.invalidate(orderDetailProvider(orderId)),
          ),
        ]),
        data: (order) {
          final accent = estadoOrdenAccent(nc, order.estado);
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: [
              NcCard(
                padding: const EdgeInsets.all(18),
                child: Row(
                  children: [
                    NcAccentIcon(
                      icon: estadoOrdenIcon(order.estado),
                      accent: accent,
                      size: 52,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(estadoOrdenLabel(order.estado),
                              style: AppTypography.displaySemiBold(
                                  color: accent.ink)),
                          const SizedBox(height: 2),
                          Text('Creada el ${fechaCorta(order.creadoEn)}',
                              style: AppTypography.bodySmall(
                                  color: nc.textSecondary)),
                          if (order.isPendiente &&
                              order.pagarAntesDe != null) ...[
                            const SizedBox(height: 2),
                            Text(
                                'Paga antes del ${fechaYHora(order.pagarAntesDe!)}.',
                                style: AppTypography.bodySmall(
                                    color: nc.textSecondary)),
                          ],
                          // El ganador no pagó y la obra se le ofrece a quien hizo la segunda mejor puja (#508)
                          if (order.isPendiente && order.esSegundaOferta) ...[
                            const SizedBox(height: 8),
                            NcStatusPill(
                              label: Glosario.ofertaPorTuPuja,
                              accent: nc.subastas,
                              icon: Icons.local_offer_outlined,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Text('Obras en esta orden',
                  style: AppTypography.displaySemiBold(color: nc.textPrimary)),
              const SizedBox(height: 12),
              for (final item in order.items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: NcCard(
                    padding: const EdgeInsets.all(12),
                    gradientBorder: false,
                    // Sin obra (fue eliminada) no hay ficha a la que ir
                    onTap: item.obraId == null
                        ? null
                        : () => context.push('/artworks/${item.obraId}'),
                    child: Row(
                      children: [
                        ObraThumb(url: item.imagenUrl, size: 60),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item.obraTitulo,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTypography.labelSemiBold(
                                      color: nc.textPrimary)),
                              if (item.artistaNombre.isNotEmpty)
                                Text(item.artistaNombre,
                                    style: AppTypography.bodySmall(
                                        color: nc.textSecondary)),
                            ],
                          ),
                        ),
                        Text(formatCOP(item.precio),
                            style: AppTypography.labelSemiBold(
                                color: nc.tienda.ink)),
                      ],
                    ),
                  ),
                ),
              if (order.envios.isNotEmpty) ...[
                const SizedBox(height: 12),
                Semantics(
                  header: true,
                  child: Text('Entrega', style: AppTypography.displaySemiBold(color: nc.textPrimary)),
                ),
                const SizedBox(height: 12),
                for (final envio in order.envios)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: EnvioDelComprador(envio: envio, orderId: order.id),
                  ),
              ],
              const SizedBox(height: 8),
              NcCard(
                padding: const EdgeInsets.all(16),
                gradientBorder: false,
                child: Row(
                  children: [
                    Text('Total',
                        style:
                            AppTypography.labelSemiBold(color: nc.textPrimary)),
                    const Spacer(),
                    Text(formatCOP(order.total),
                        style: AppTypography.price(color: nc.tienda.ink)),
                  ],
                ),
              ),
              if (order.isCompletado && order.comprobantePdfUrl != null) ...[
                const SizedBox(height: 16),
                NcSecondaryButton(
                  label: 'Descargar comprobante',
                  icon: Icons.receipt_long_outlined,
                  onPressed: () => launchUrl(
                      Uri.parse(order.comprobantePdfUrl!),
                      mode: LaunchMode.externalApplication),
                ),
              ],
            ],
          );
        },
      ),
      bottomNavigationBar: orderAsync.valueOrNull?.isPendiente == true
          ? NcGlassBottomBar(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  NcPrimaryButton(
                    // V-0037: sin la entrega elegida, el pago empieza por elegirla
                    label: orderAsync.requireValue.envios.isEmpty ? TextosEntrega.eligeComoRecibir : 'Completar pago',
                    icon: Icons.credit_card_rounded,
                    onPressed: () =>
                        context.push('/marketplace/checkout?orderId=$orderId'),
                  ),
                  if (orderAsync.requireValue.esSegundaOferta) ...[
                    const SizedBox(height: 10),
                    RechazarOfertaBoton(orderId: orderId),
                  ],
                ],
              ),
            )
          : null,
    );
  }
}
