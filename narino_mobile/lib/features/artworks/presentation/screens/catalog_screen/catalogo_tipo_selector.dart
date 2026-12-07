import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/nc_theme.dart';
import '../../../../../shared/widgets/design/design.dart';
import '../../../../musicians/presentation/providers/catalogo_musical_provider.dart';
import 'category_chip.dart';

/// Las dos pestañas del catálogo, que comparten la pantalla: obras de arte y obras musicales.
class CatalogoTipoSelector extends ConsumerWidget {
  const CatalogoTipoSelector({super.key, required this.onCambio});

  /// Se llama después de cambiar de pestaña (la pantalla ajusta el buscador).
  final VoidCallback onCambio;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nc = context.nc;
    final musica = ref.watch(catalogoEnMusicaProvider);
    void elegir(bool valor) {
      if (valor == musica) return;
      ref.read(catalogoEnMusicaProvider.notifier).state = valor;
      onCambio();
    }

    return Container(
      height: kNcMinTapTarget, // MO-ACC-04: como los chips de categoría, el chip se ve de 40
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          CategoryChip(
            label: 'Obras de arte',
            icon: Icons.palette_outlined,
            selected: !musica,
            accent: nc.catalogo,
            onTap: () => elegir(false),
          ),
          const SizedBox(width: 8),
          CategoryChip(
            label: 'Obras musicales',
            icon: Icons.music_note_rounded,
            selected: musica,
            accent: nc.musica,
            onTap: () => elegir(true),
          ),
        ],
      ),
    );
  }
}
