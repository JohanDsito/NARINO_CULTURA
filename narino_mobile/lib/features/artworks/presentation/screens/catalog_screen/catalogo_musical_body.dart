import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/nc_theme.dart';
import '../../../../../shared/widgets/design/nc_state.dart';
import '../../../../musicians/presentation/providers/catalogo_musical_provider.dart';
import 'obra_musical_catalogo_card.dart';

/// Cuerpo de la pestaña «Obras musicales» como sliver: cargando, error, vacío o la lista en orden de llegada.
class CatalogoMusicalBody extends ConsumerWidget {
  const CatalogoMusicalBody({super.key, required this.state});

  final CatalogoMusicalState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (state.isLoading && state.obras.isEmpty) {
      return const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    if (state.hasError && state.obras.isEmpty) {
      return SliverToBoxAdapter(
        child: NcEmptyState(
          icon: Icons.cloud_off_rounded,
          accent: context.nc.tomateA,
          title: 'No pudimos cargar las obras musicales',
          message: state.errorMessage!,
          actionLabel: 'Reintentar',
          onAction: () => ref.read(catalogoMusicalProvider.notifier).load(),
        ),
      );
    }
    if (state.obras.isEmpty) {
      final busqueda = state.search.isNotEmpty;
      return SliverToBoxAdapter(
        child: NcEmptyState(
          icon: Icons.music_note_rounded,
          accent: context.nc.musica,
          title:
              busqueda ? 'Nada con esa búsqueda' : 'Aún no hay obras musicales',
          message: busqueda
              ? 'Prueba con otro título o con el nombre del músico.'
              : 'Cuando los músicos publiquen, sus obras aparecerán aquí.',
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      sliver: SliverList.separated(
        itemCount: state.obras.length,
        separatorBuilder: (_, __) => const SizedBox(height: 16),
        itemBuilder: (_, i) => ObraMusicalCatalogoCard(item: state.obras[i]),
      ),
    );
  }
}
