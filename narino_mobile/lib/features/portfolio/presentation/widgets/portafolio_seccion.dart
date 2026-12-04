import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../domain/portfolio_item_model.dart';
import '../providers/portfolio_provider.dart';
import 'portafolio_miniatura.dart';

/// «Fotos y videos» en el perfil público del artista. No ocupa lugar si el artista no subió ninguno (ni mientras
/// carga o si falla: el resto del perfil se ve igual).
class PortafolioSeccion extends ConsumerWidget {
  const PortafolioSeccion({super.key, required this.slug});

  final String slug;

  Future<void> _abrir(BuildContext context, PortfolioItemModel item) async {
    final messenger = ScaffoldMessenger.of(context);
    // Solo http(s): con otro esquema no se abre nada
    final uri = Uri.tryParse(item.url);
    final valido = uri != null && (uri.scheme == 'http' || uri.scheme == 'https');
    final abierto =
        valido && await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!abierto) {
      messenger.showSnackBar(
          const SnackBar(content: Text('No se pudo abrir el video.')));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(portafolioArtistaProvider(slug)).valueOrNull ?? const [];
    if (items.isEmpty) return const SizedBox.shrink();
    final nc = context.nc;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 26),
        Text('Fotos y videos',
            style: AppTypography.displayBold(color: nc.textPrimary)),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12,
          crossAxisSpacing: 12,
          childAspectRatio: 0.8,
          children: [
            for (final item in items)
              InkWell(
                onTap: item.esVideo ? () => _abrir(context, item) : null,
                borderRadius: BorderRadius.circular(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: SizedBox.expand(
                            child: PortafolioMiniatura(item: item)),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(item.titulo,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            AppTypography.labelSemiBold(color: nc.textPrimary)),
                    if (item.descripcion.isNotEmpty)
                      Text(item.descripcion,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style:
                              AppTypography.bodySmall(color: nc.textSecondary)),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}
