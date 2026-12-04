import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../core/utils/glosario.dart';
import '../../../../shared/widgets/design/design.dart';
import '../providers/shipping_provider.dart';
import '../widgets/direccion_card.dart';

/// «Mis direcciones» (V-0037): a dónde se envían las compras. Siempre hay una principal, que el checkout propone.
class MisDireccionesScreen extends ConsumerWidget {
  const MisDireccionesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nc = context.nc;
    final async = ref.watch(direccionesProvider);
    return Scaffold(
      appBar: AppBar(title: const Text(TextosEntrega.misDirecciones)),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ListView(children: [
          NcEmptyState(
            icon: Icons.cloud_off_rounded,
            accent: nc.tomateA,
            title: 'No pudimos cargar tus direcciones',
            message: e.toString(),
            actionLabel: 'Reintentar',
            onAction: () => ref.invalidate(direccionesProvider),
          ),
        ]),
        data: (direcciones) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
          children: [
            if (direcciones.isEmpty)
              Text('Todavía no guardas ninguna dirección.', style: AppTypography.bodyMedium(color: nc.textSecondary))
            else
              for (final d in direcciones) ...[DireccionCard(key: ValueKey(d.id), direccion: d), const SizedBox(height: 12)],
            const SizedBox(height: 8),
            NcSecondaryButton(
              label: 'Agregar dirección',
              icon: Icons.add_location_alt_outlined,
              onPressed: () => context.push('/profile/addresses/form'),
            ),
          ],
        ),
      ),
    );
  }
}
