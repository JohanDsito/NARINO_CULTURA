import 'package:flutter/material.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../../shared/widgets/design/design.dart';
import '../../../domain/notification_model.dart';
import '../../widgets/tipo_aviso_ui.dart';

String _cuando(DateTime d) {
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'Ahora';
  if (diff.inMinutes < 60) return 'Hace ${diff.inMinutes} min';
  if (diff.inHours < 24) return 'Hace ${diff.inHours} h';
  if (diff.inDays == 1) return 'Ayer';
  if (diff.inDays < 7) return 'Hace ${diff.inDays} días';
  return '${d.day} ${kMesesNombre[d.month - 1].substring(0, 3).toLowerCase()}';
}

class NotificationTile extends StatelessWidget {
  const NotificationTile({super.key, required this.n, required this.onTap});

  final NotificationModel n;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final estilo = TipoAvisoUi.de(n.tipo);
    final icon = estilo.icono;
    final accent = estilo.acento(nc);
    final nueva = !n.leida;
    return Semantics(
      button: true,
      label: '${nueva ? 'Sin leer. ' : ''}${n.titulo}. ${n.descripcion}. '
          '${_cuando(n.creadoEn)}',
      onTap: onTap,
      excludeSemantics: true,
      child: NcPressable(
        onTap: onTap,
        pressedScale: 0.98,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: nueva ? Color.alphaBlend(accent.tint, nc.bgCard) : nc.bgCard,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
                color: nueva ? accent.fill.withValues(alpha: 0.45) : nc.border),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NcAccentIcon(icon: icon, accent: accent, size: 40),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(n.titulo,
                              style: AppTypography.labelSemiBold(
                                      color: nc.textPrimary)
                                  .copyWith(
                                      fontWeight: nueva
                                          ? FontWeight.w700
                                          : FontWeight.w600)),
                        ),
                        const SizedBox(width: 8),
                        Text(_cuando(n.creadoEn),
                            style: AppTypography.bodySmall(
                                color: nueva ? accent.ink : nc.textMuted)),
                      ],
                    ),
                    if (n.descripcion.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(n.descripcion,
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style:
                              AppTypography.bodySmall(color: nc.textSecondary)),
                    ],
                  ],
                ),
              ),
              if (nueva) ...[
                const SizedBox(width: 8),
                Container(
                  margin: const EdgeInsets.only(top: 6),
                  width: 9,
                  height: 9,
                  decoration:
                      BoxDecoration(color: nc.azul, shape: BoxShape.circle),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
