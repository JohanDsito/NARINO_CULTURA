import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../../core/utils/glosario.dart';
import '../../../../../shared/widgets/design/design.dart';
import '../../../domain/envio_model.dart';
import '../../../domain/reclamo_model.dart';
import 'acento_del_reclamo.dart';
import 'direccion_de_devolucion.dart';
import 'fotos_del_reclamo.dart';
import 'paso_confirmado.dart';
import 'tu_version.dart';

/// El reclamo de una venta como lo ve el artista (V-0037, F, RF46): lo que reportó el comprador y lo que le toca
/// hacer. Los mismos textos de la web.
class ReclamoDelVendedor extends StatelessWidget {
  const ReclamoDelVendedor({super.key, required this.envio, required this.onCambio});

  final EnvioModel envio;

  /// Para volver a cargar las ventas.
  final VoidCallback onCambio;

  static String enQueVa(ReclamoModel r) {
    if (r.estado == 'RECHAZADO') return 'La administración lo resolvió a tu favor: tu pago de esta venta sigue su curso.';
    if (r.motivo == 'CANCELAR') return 'Se canceló el pedido: no lo despaches. La obra vuelve a estar disponible.';
    if (r.motivo == 'RETRACTO' && r.devueltaEl != null) {
      return 'Confirmaste que recibiste la obra. La obra vuelve a estar disponible.';
    }
    return 'Se resolvió a favor del comprador: le devolvemos su dinero y tu pago de esta venta se anuló.';
  }

  @override
  Widget build(BuildContext context) {
    final r = envio.reclamo;
    if (r == null) return const SizedBox.shrink();
    final nc = context.nc;
    final texto = AppTypography.bodySmall(color: nc.textSecondary);
    final principal = AppTypography.bodyMedium(color: nc.textPrimary);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: nc.bgSubtle, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text('El comprador reportó: ${r.motivoEtiqueta}',
                    style: AppTypography.labelSemiBold(color: nc.textPrimary)),
              ),
              const SizedBox(width: 8),
              NcStatusPill(label: r.estadoEtiqueta, accent: acentoDelReclamo(nc, r.estado)),
            ],
          ),
          if (r.descripcion.isNotEmpty) Text(r.descripcion, style: texto),
          FotosDelReclamo(fotos: r.fotos, nombre: 'Fotos del comprador'),
          const SizedBox(height: 4),
          if (!r.abierto)
            Text(enQueVa(r), style: principal)
          else if (r.motivo == 'CANCELAR') ...[
            Text(
              'Pidió cancelar antes del despacho: no lo despaches todavía. Si aceptas, la obra vuelve a estar '
              'disponible; si no, decide la administración.',
              style: principal,
            ),
            const SizedBox(height: 8),
            PasoConfirmado(
              etiqueta: TextosReclamo.aceptarCancelacion,
              icono: Icons.cancel_outlined,
              titulo: '¿Aceptas cancelar el pedido?',
              descripcion: 'El pedido no sale, la obra vuelve a estar disponible y al comprador se le devuelve su '
                  'dinero.',
              hecho: 'Cancelamos el pedido y le avisamos al comprador.',
              accion: (repo) => repo.aceptarCancelacion(r.id),
              onCambio: onCambio,
            ),
          ] else ...[
            if (r.motivo == 'RETRACTO' && r.direccionDeDevolucion.isNotEmpty) ...[
              Text(
                'Ejerció el derecho de retracto: te devuelve la obra a ${r.direccionDeDevolucion}. Cuando la '
                'recibas, márcalo.',
                style: principal,
              ),
              const SizedBox(height: 8),
              PasoConfirmado(
                etiqueta: TextosReclamo.recibiLaDevolucion,
                icono: Icons.assignment_return_outlined,
                titulo: '¿Ya tienes la obra de vuelta?',
                descripcion: 'Confírmalo solo si te llegó. La obra vuelve a estar disponible y al comprador se le '
                    'devuelve su dinero.',
                hecho: 'Registramos la devolución.',
                accion: (repo) => repo.recibiLaDevolucion(r.id),
                onCambio: onCambio,
              ),
            ] else if (r.motivo == 'RETRACTO') ...[
              Text('Ejerció el derecho de retracto: escribe a dónde te devuelve la obra.', style: principal),
              DireccionDeDevolucion(reclamo: r, onCambio: onCambio),
            ] else
              Text('La administración lo revisa. Mientras tanto, tu pago de esta venta queda retenido.',
                  style: principal),
            const SizedBox(height: 8),
            TuVersion(reclamo: r, onCambio: onCambio),
          ],
          if (r.razon.isNotEmpty) Text('Razón: ${r.razon}', style: texto),
        ],
      ),
    );
  }
}
