import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../musicians/presentation/providers/catalogo_musical_provider.dart';

/// Pie de la lista de música: cargando la página siguiente, error con Reintentar o aviso de que ya no hay más.
class CatalogoMusicalFooter extends ConsumerWidget {
  const CatalogoMusicalFooter({super.key, required this.state});

  final CatalogoMusicalState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nc = context.nc;
    if (state.isLoading || state.obras.isEmpty) return const SizedBox.shrink();
    if (state.isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 20),
        child: Center(
          child: SizedBox.square(
              dimension: 28,
              child: CircularProgressIndicator(strokeWidth: 2.5)),
        ),
      );
    }
    if (state.hasError) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
        child: Column(
          children: [
            Text(
              'No se pudieron cargar más obras. ${state.errorMessage}',
              textAlign: TextAlign.center,
              style: AppTypography.bodySmall(color: nc.textSecondary),
            ),
            TextButton(
              onPressed: () =>
                  ref.read(catalogoMusicalProvider.notifier).loadMore(),
              child: const Text('Reintentar'),
            ),
          ],
        ),
      );
    }
    if (!state.hasMore && state.page > 1) {
      return Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Text(
          'Llegaste al final · ${state.total} obras musicales',
          textAlign: TextAlign.center,
          style: AppTypography.bodySmall(color: nc.textMuted),
        ),
      );
    }
    return const SizedBox.shrink();
  }
}
