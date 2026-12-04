import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/nc_theme.dart';
import '../../domain/pilot_task_data.dart';
import '../../domain/pilot_task_item.dart';
import '../../domain/pilot_task_link.dart';
import '../providers/pilot_provider.dart';

/// «Datos para esta tarea» (V-0036), debajo de la instrucción: lo que el participante necesita sin que nadie se lo
/// dicte. Igual que en la web: los pares (género, ciudad, obra), el recuadro del pago de prueba, las notas, la pantalla
/// de la obra y el material de ejemplo para descargar.
class PilotTaskDataView extends ConsumerWidget {
  const PilotTaskDataView({super.key, required this.datos});

  final PilotTaskData datos;

  /// Los enlaces van al ras del texto del recuadro, sin la sangría del botón; el alto táctil sigue siendo el mínimo
  static final _alineado = TextButton.styleFrom(padding: EdgeInsets.zero, alignment: Alignment.centerLeft);

  List<Widget> _pares(List<PilotTaskItem> items, TextTheme texto, NcColors nc) => [
        for (final dato in items)
          Text.rich(
            TextSpan(children: [
              TextSpan(text: '${dato.etiqueta}: ', style: TextStyle(color: nc.textSecondary)),
              TextSpan(text: dato.valor, style: const TextStyle(fontWeight: FontWeight.w600)),
            ]),
            style: texto.bodyMedium,
          ),
      ];

  Future<void> _abrir(BuildContext context, PilotTaskLink enlace) async {
    final ok = await launchUrl(enlace.uri!, mode: LaunchMode.externalApplication);
    if (!ok && context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text('No se pudo abrir el enlace.')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nc = context.nc;
    final texto = Theme.of(context).textTheme;
    final pago = datos.pago;
    final pagina = datos.pagina;
    // Los enlaces los arma el backend; aun así, solo se abren los http(s) y las rutas de la app
    final enlaces = datos.enlaces.where((e) => e.uri != null);

    // Un nodo propio para el lector de pantalla; el título visible lo nombra
    return Semantics(
      container: true,
      child: Container(
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: nc.azulA.tint, borderRadius: BorderRadius.circular(10)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Datos para esta tarea', style: texto.titleSmall),
            ..._pares(datos.datos, texto, nc),
            if (pagina != null && pagina.esInterna)
              TextButton(
                style: _alineado,
                onPressed: () => ref.read(pilotNavegarProvider)(pagina.ruta),
                child: Text(pagina.etiqueta),
              ),
            if (pago != null)
              Semantics(
                container: true,
                child: Container(
                  width: double.infinity,
                  margin: const EdgeInsets.symmetric(vertical: 6),
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: nc.oroA.tint, borderRadius: BorderRadius.circular(8)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(pago.titulo, style: texto.titleSmall),
                      ..._pares(pago.datos, texto, nc),
                      for (final nota in pago.notas) Text(nota, style: texto.bodyMedium),
                    ],
                  ),
                ),
              ),
            for (final nota in datos.notas) Text(nota, style: texto.bodyMedium),
            if (enlaces.isNotEmpty)
              Wrap(
                spacing: 16,
                children: [
                  for (final enlace in enlaces)
                    TextButton(style: _alineado, onPressed: () => _abrir(context, enlace), child: Text(enlace.etiqueta)),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
