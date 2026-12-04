import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../core/utils/centavos.dart';
import '../../../../core/utils/glosario.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../../../shared/widgets/dialogs/confirmar_accion.dart';
import '../../../marketplace/presentation/providers/orders_provider.dart';
import '../../../payouts/domain/fecha_pago.dart';
import '../../domain/envio_model.dart';
import '../providers/shipping_provider.dart';

const _confirmadaPor = {
  'COMPRADOR': 'Confirmaste que la recibiste.',
  'ARTISTA': 'El artista confirmó la entrega con tu código.',
  'AUTOMATICA': 'La dimos por entregada: pasó el plazo sin que nos dijeras nada.',
};

/// Un enlace del envío solo se abre si es http(s), como en la web.
Uri? enlaceSeguro(String valor) {
  final uri = Uri.tryParse(valor);
  return uri != null && (uri.scheme == 'http' || uri.scheme == 'https') && uri.host.isNotEmpty ? uri : null;
}

/// La entrega de lo de un artista, como la ve el comprador en su orden: el estado, a dónde va o dónde se recoge, el
/// plazo, el código para recoger, la guía y «Recibí mi obra».
class EnvioDelComprador extends ConsumerStatefulWidget {
  const EnvioDelComprador({super.key, required this.envio, required this.orderId});

  final EnvioModel envio;
  final String orderId;

  @override
  ConsumerState<EnvioDelComprador> createState() => _EnvioDelCompradorState();
}

class _EnvioDelCompradorState extends ConsumerState<EnvioDelComprador> {
  bool _enviando = false;

  Future<void> _recibi() async {
    final messenger = ScaffoldMessenger.of(context);
    final contenedor = ProviderScope.containerOf(context, listen: false);
    final ok = await confirmarAccion(
      context,
      titulo: '¿Ya tienes tu obra?',
      mensaje: 'Confírmalo solo si te llegó y está bien. Si llegó dañada o no es la que compraste, no confirmes y '
          'escríbenos.',
      confirmar: TextosEntrega.recibiMiObra,
    );
    if (!ok || !mounted) return;
    setState(() => _enviando = true);
    try {
      await contenedor.read(shippingRepositoryProvider).recibiMiObra(widget.envio.id);
      messenger..clearSnackBars()..showSnackBar(const SnackBar(content: Text('¡Gracias! Confirmamos que recibiste tu obra.')));
      contenedor.invalidate(orderDetailProvider(widget.orderId));
    } catch (e) {
      messenger..clearSnackBars()..showSnackBar(SnackBar(content: Text(e.toString())));
      if (mounted) setState(() => _enviando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final e = widget.envio;
    final texto = AppTypography.bodySmall(color: nc.textSecondary);
    final seguimiento = enlaceSeguro(e.enlaceGuia);
    final comprobante = enlaceSeguro(e.comprobante);
    final puedeConfirmar = e.estado == 'ENVIADO' || e.estado == 'LISTO_PARA_RECOGER';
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
                child: Text(
                  '${e.artista} · ${TextosEntrega.metodo(e.metodo)} · '
                  '${e.costo == 0 ? TextosEntrega.gratis : copDe(e.costo)}',
                  style: AppTypography.labelSemiBold(color: nc.textPrimary),
                ),
              ),
              const SizedBox(width: 8),
              NcStatusPill(label: Glosario.envioEtiqueta(e.estado), accent: nc.tienda),
            ],
          ),
          const SizedBox(height: 6),
          if (!e.esRecoger)
            Text(
              'Para ${e.destinatario} · ${e.direccion ?? ''}'
              '${(e.barrio ?? '').isEmpty ? '' : ', ${e.barrio}'} · ${e.lugar}',
              style: texto,
            )
          else if (e.puntoDeEntrega != null)
            Text(
              'Recoges en ${e.puntoDeEntrega}${(e.horario ?? '').isEmpty ? '' : ' · ${e.horario}'}',
              style: texto,
            ),
          if (e.estado == 'POR_DESPACHAR' && e.despacharAntesDe != null)
            Text(
              '${e.esRecoger ? 'El artista la tiene lista' : 'El artista la despacha'} a más tardar el '
              '${diaYMes(e.despacharAntesDe!)}.',
              style: texto,
            ),
          if (e.esRecoger && e.codigo.isNotEmpty && e.estado != 'ENTREGADO') ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: nc.bgSubtle, borderRadius: BorderRadius.circular(12)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${TextosEntrega.codigoDeEntrega}: ${e.codigo}',
                      style: AppTypography.labelSemiBold(color: nc.textPrimary).copyWith(letterSpacing: 2)),
                  Text('Muéstraselo al artista cuando recojas tu obra. No lo compartas antes.', style: texto),
                ],
              ),
            ),
          ],
          if (e.transportadora.isNotEmpty)
            Text(
              '${e.transportadora} · guía ${e.guia}'
              '${e.enviadoEl == null ? '' : ' · enviada el ${diaYMes(e.enviadoEl!)}'}',
              style: texto,
            ),
          if (seguimiento != null || comprobante != null)
            Wrap(
              children: [
                if (seguimiento != null)
                  TextButton(
                    onPressed: () => launchUrl(seguimiento, mode: LaunchMode.externalApplication),
                    child: const Text('Seguir el envío'),
                  ),
                if (comprobante != null)
                  TextButton(
                    onPressed: () => launchUrl(comprobante, mode: LaunchMode.externalApplication),
                    child: const Text('Ver comprobante'),
                  ),
              ],
            ),
          if (e.estado == 'ENTREGADO' && e.entregadoEl != null)
            Text('Entregada el ${diaYMes(e.entregadoEl!)}. ${_confirmadaPor[e.confirmadoPor] ?? ''}'.trim(),
                style: texto),
          if (puedeConfirmar) ...[
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerRight,
              child: NcSecondaryButton(
                label: TextosEntrega.recibiMiObra,
                icon: Icons.inventory_2_outlined,
                onPressed: _enviando ? null : _recibi,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
