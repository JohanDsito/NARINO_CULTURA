import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../musicians/presentation/providers/musician_provider.dart';

/// «Añadir obra» del catálogo: el artista elige si es una obra de arte o una obra musical. Sin perfil de músico, la
/// opción musical lo lleva primero a crearlo.
class AnadirObraSheet extends ConsumerWidget {
  const AnadirObraSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nc = context.nc;
    final perfil = ref.watch(myMusicianSlugProvider);

    void ir(String ruta) {
      final router = GoRouter.of(context);
      Navigator.of(context).pop();
      router.push(ruta);
    }

    final (subtitulo, alTocar) = perfil.when<(String, VoidCallback?)>(
      loading: () => ('Revisando tu perfil de músico…', null),
      error: (_, __) => (
        'No pudimos revisar tu perfil de músico. Toca para reintentar.',
        () => ref.invalidate(myMusicianSlugProvider),
      ),
      data: (slug) => slug == null
          ? (
              'Primero crea tu perfil de músico; después añades la obra.',
              () => ir('/artistic-profile'),
            )
          : (
              'Canción, video, presentación en vivo o podcast',
              () => ir('/musicians/works/publish'),
            ),
    );

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text('¿Qué quieres añadir?',
                  style: AppTypography.displaySemiBold(color: nc.textPrimary)
                      .copyWith(fontSize: 18)),
            ),
            ListTile(
              leading: Icon(Icons.palette_outlined, color: nc.catalogo.ink),
              title: const Text('Obra de arte'),
              subtitle:
                  const Text('Pintura, escultura, artesanía, fotografía…'),
              onTap: () => ir('/artworks/publish'),
            ),
            ListTile(
              leading: Icon(Icons.music_note_rounded, color: nc.musica.ink),
              title: const Text('Obra musical'),
              subtitle: Text(subtitulo),
              enabled: alTocar != null,
              onTap: alTocar,
            ),
          ],
        ),
      ),
    );
  }
}
