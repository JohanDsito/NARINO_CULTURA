import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../../shared/widgets/design/design.dart';
import '../../../domain/musical_work_model.dart';
import '../../providers/musician_provider.dart';
import '../../providers/vistas_obra_provider.dart';
import '../../../../../shared/widgets/menu_editar_borrar.dart';
import 'musical_work_card.dart';
import 'musician_artworks_section.dart';

// ─── Obras ──────────────────────────────────────────────────────────────────

/// Obras del músico. [esMio]: el dueño puede editar y borrar cada obra. Si también publica arte ([artistSlug]), sus
/// obras de arte van debajo.
class MusicianWorksTab extends ConsumerWidget {
  const MusicianWorksTab(
      {super.key, required this.slug, this.esMio = false, this.artistSlug});

  final String slug;
  final bool esMio;
  final String? artistSlug;

  Future<void> _borrar(
      BuildContext context, WidgetRef ref, MusicalWorkModel obra) async {
    final confirmado = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('¿Borrar esta obra?'),
        content: Text('«${obra.title}» dejará de aparecer en tu perfil. '
            'No se puede deshacer.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancelar')),
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Borrar')),
        ],
      ),
    );
    if (confirmado != true || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(musicianRepositoryProvider).deleteWork(obra.id);
      ref.invalidate(musicianWorksProvider(slug));
      messenger.showSnackBar(const SnackBar(content: Text('Obra borrada')));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nc = context.nc;
    return ref.watch(musicianWorksProvider(slug)).when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => ListView(children: [
            NcEmptyState(
              icon: Icons.cloud_off_rounded,
              accent: nc.tomateA,
              title: 'No pudimos cargar las obras',
              message: e.toString(),
              actionLabel: 'Reintentar',
              onAction: () => ref.invalidate(musicianWorksProvider(slug)),
            ),
          ]),
          data: (obras) => obras.isEmpty
              ? ListView(children: [
                  NcEmptyState(
                    icon: Icons.library_music_outlined,
                    accent: nc.musica,
                    title: 'Aún no hay obras',
                    message: 'Cuando publique canciones o videos, aparecerán '
                        'aquí.',
                  ),
                  if (artistSlug != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                      child: MusicianArtworksSection(slug: artistSlug!),
                    ),
                ])
              : ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  children: [
                    for (final (i, obra) in obras.indexed) ...[
                      if (i > 0) const SizedBox(height: 12),
                      MusicalWorkCard(
                        obra: obra,
                        onAbrir: () =>
                            ref.read(contadorVistasObraProvider).contar(obra.id),
                        acciones: esMio
                            ? MenuEditarBorrar(
                                tooltip: 'Opciones de la obra',
                                onEditar: () => context.push(
                                    '/musicians/works/${obra.id}/edit',
                                    extra: obra),
                                onBorrar: () => _borrar(context, ref, obra),
                              )
                            : null,
                      ),
                    ],
                    if (artistSlug != null)
                      MusicianArtworksSection(slug: artistSlug!),
                  ],
                ),
        );
  }
}
