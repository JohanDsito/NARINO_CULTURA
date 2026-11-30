import 'package:flutter/material.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../../shared/widgets/design/design.dart';
import 'evento_cuando_section.dart';

/// De las duraciones que se ofrecen, la más parecida a [d].
Duration duracionMasCercana(Duration d) {
  var mejor = kDuracionesEvento.first.$2;
  for (final (_, opcion) in kDuracionesEvento) {
    if ((opcion - d).abs() < (mejor - d).abs()) mejor = opcion;
  }
  return mejor;
}

/// "Leer afiche con IA": la persona elige la foto del afiche y el formulario se
/// llena solo; después revisa los datos antes de guardar.
class EventoAficheSection extends StatelessWidget {
  const EventoAficheSection({
    super.key,
    required this.leyendo,
    required this.onLeer,
    this.aviso,
    this.error,
    this.usaFoto = false,
  });

  final bool leyendo;
  final VoidCallback onLeer;

  /// Qué pasó con la lectura (se llenó el formulario o la IA no estuvo disponible).
  final String? aviso;
  final String? error;

  /// Hay una foto de afiche leída y no hay enlace de imagen: esa foto será la imagen del evento.
  final bool usaFoto;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    return NcFormSection(
      title: '¿Tienes el afiche?',
      hint: 'Sube la foto y leemos el nombre, el lugar y la fecha por ti. '
          'Tú revisas todo antes de guardar.',
      children: [
        NcSecondaryButton(
          label: leyendo ? 'Leyendo el afiche…' : 'Leer afiche con IA',
          icon: Icons.auto_awesome_rounded,
          onPressed: leyendo ? null : onLeer,
        ),
        if (leyendo) ...[
          const SizedBox(height: 12),
          const LinearProgressIndicator(),
        ],
        if (aviso != null) ...[
          const SizedBox(height: 12),
          NcBanner(
              accent: nc.azulA, icon: Icons.fact_check_outlined, message: aviso!),
        ],
        if (error != null) ...[
          const SizedBox(height: 12),
          NcBanner.error(context, error!),
        ],
        if (usaFoto) ...[
          const SizedBox(height: 12),
          Text(
            'La foto del afiche será la imagen del evento. Si pones un enlace '
            'de imagen, se usa el enlace.',
            style: AppTypography.bodySmall(color: nc.textSecondary),
          ),
        ],
      ],
    );
  }
}
