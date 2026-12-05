import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../core/utils/centavos.dart';
import '../../../../core/utils/glosario.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../../marketplace/domain/order_model.dart';
import '../../../marketplace/presentation/widgets/tienda_ui.dart';
import '../../../payouts/domain/fecha_pago.dart';
import '../providers/shipping_provider.dart';
import 'confirmar_con_codigo.dart';
import 'marcar_enviada_form.dart';
import 'reclamos/reclamo_del_vendedor.dart';

/// Lo que el artista tiene que entregar de una venta (V-0037): a quién y a dónde, el plazo y el paso que sigue
/// («Marcar como enviada», «Lista para recoger» o «Confirmar entrega» con el código del comprador) y, con un reclamo,
/// lo que reportó el comprador y lo que le toca hacer (F, RF46).
class EnvioDelVendedor extends ConsumerStatefulWidget {
  const EnvioDelVendedor({super.key, required this.venta, required this.onCambio});

  /// Una venta con [OrderModel.envioDeLaVenta].
  final OrderModel venta;

  /// Para volver a cargar las ventas después de un paso.
  final VoidCallback onCambio;

  @override
  ConsumerState<EnvioDelVendedor> createState() => _EnvioDelVendedorState();
}

class _EnvioDelVendedorState extends ConsumerState<EnvioDelVendedor> {
  bool _marcando = false;
  bool _enviando = false;

  Future<void> _marcarLista() async {
    // Dos toques antes de que se redibuje el botón no deben llamar dos veces al servidor
    if (_enviando) return;
    final messenger = ScaffoldMessenger.of(context);
    final contenedor = ProviderScope.containerOf(context, listen: false);
    setState(() => _enviando = true);
    try {
      await contenedor.read(shippingRepositoryProvider).marcarLista(widget.venta.envioDeLaVenta!.id);
      messenger
        ..clearSnackBars()
        ..showSnackBar(const SnackBar(content: Text('Le avisamos al comprador que puede recoger su obra.')));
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
  Widget build(BuildContext context) {
    final nc = context.nc;
    final venta = widget.venta;
    final e = venta.envioDeLaVenta!;
    final texto = AppTypography.bodySmall(color: nc.textSecondary);
    final porEnvio = !e.esRecoger;
    final porDespachar = e.estado == 'POR_DESPACHAR';
    // Ley 1581: cerrada la venta, el backend ya no manda el teléfono ni la dirección
    final cerrada = e.telefono == null;
    final obras = venta.items.map((i) => i.obraTitulo.isEmpty ? 'Obra' : i.obraTitulo).join(', ');
    return NcCard(
      padding: const EdgeInsets.all(14),
      gradientBorder: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text('Orden ${codigoOrden(venta.id)} · $obras',
                    style: AppTypography.labelSemiBold(color: nc.textPrimary)),
              ),
              const SizedBox(width: 8),
              NcStatusPill(label: Glosario.envioEtiqueta(e.estado), accent: nc.tienda),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            '${TextosEntrega.metodo(e.metodo)}'
            '${e.costo > 0 ? ' · el comprador pagó ${copDe(e.costo)} de envío' : ''}',
            style: texto,
          ),
          const SizedBox(height: 8),
          if (cerrada)
            Text(
              '${porEnvio ? 'Para ${e.destinatario}, ${e.municipio}. ' : ''}Por la protección de datos personales ya no '
              'mostramos el teléfono ni la dirección de quien recibió.',
              style: texto,
            )
          else if (porEnvio)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: nc.bgSubtle, borderRadius: BorderRadius.circular(12)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${e.destinatario} · ${e.telefono}', style: AppTypography.bodyMedium(color: nc.textPrimary)),
                  Text(
                    '${e.direccion ?? ''}${(e.barrio ?? '').isEmpty ? '' : ', ${e.barrio}'} · ${e.lugar}',
                    style: AppTypography.bodyMedium(color: nc.textPrimary),
                  ),
                  if ((e.indicaciones ?? '').isNotEmpty) Text(e.indicaciones!, style: texto),
                ],
              ),
            )
          else
            Text('El comprador la recoge en ${e.puntoDeEntrega ?? ''}', style: texto),
          if (porDespachar && e.despacharAntesDe != null) ...[
            const SizedBox(height: 6),
            Text(
              '${porEnvio ? 'Despáchala' : 'Tenla lista'} a más tardar el ${diaYMes(e.despacharAntesDe!)}.',
              style: AppTypography.labelSemiBold(color: nc.oroA.ink),
            ),
          ],
          if (e.transportadora.isNotEmpty) Text('${e.transportadora} · guía ${e.guia}', style: texto),
          const SizedBox(height: 10),
          if (porDespachar && porEnvio)
            _marcando
                ? MarcarEnviadaForm(
                    envio: e,
                    onListo: widget.onCambio,
                    onCancelar: () => setState(() => _marcando = false),
                  )
                : NcPrimaryButton(
                    label: TextosEntrega.marcarEnviada,
                    icon: Icons.local_shipping_outlined,
                    onPressed: () => setState(() => _marcando = true),
                  ),
          if (porDespachar && !porEnvio)
            NcPrimaryButton(
              label: 'Marcar como «${TextosEntrega.listaParaRecoger}»',
              icon: Icons.storefront_outlined,
              loading: _enviando,
              onPressed: _enviando ? null : _marcarLista,
            ),
          if (e.estado == 'LISTO_PARA_RECOGER') ConfirmarConCodigo(envio: e, onListo: widget.onCambio),
          ReclamoDelVendedor(envio: e, onCambio: widget.onCambio),
        ],
      ),
    );
  }
}
