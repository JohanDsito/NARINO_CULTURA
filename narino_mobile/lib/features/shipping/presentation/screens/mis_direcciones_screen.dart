import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../core/utils/glosario.dart';
import '../../../../shared/widgets/design/design.dart';
import '../../../../shared/widgets/dialogs/confirmar_accion.dart';
import '../../domain/direccion_model.dart';
import '../providers/shipping_provider.dart';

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

/// Una dirección guardada, con «Editar», «Hacerla principal» y «Borrar».
class DireccionCard extends ConsumerStatefulWidget {
  const DireccionCard({super.key, required this.direccion});

  final DireccionModel direccion;

  @override
  ConsumerState<DireccionCard> createState() => _DireccionCardState();
}

class _DireccionCardState extends ConsumerState<DireccionCard> {
  bool _ocupada = false;

  Future<void> _hacer(Future<void> Function() accion, String? listo) async {
    final messenger = ScaffoldMessenger.of(context);
    final contenedor = ProviderScope.containerOf(context, listen: false);
    setState(() => _ocupada = true);
    try {
      await accion();
      if (listo != null) messenger..clearSnackBars()..showSnackBar(SnackBar(content: Text(listo)));
      contenedor.invalidate(direccionesProvider);
    } catch (e) {
      messenger..clearSnackBars()..showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      // La tarjeta sigue montada tras recargar la lista: si no se suelta, sus botones quedan apagados
      if (mounted) setState(() => _ocupada = false);
    }
  }

  Future<void> _borrar() async {
    final ok = await confirmarAccion(
      context,
      titulo: '¿Borrar esta dirección?',
      mensaje: 'Las compras que ya hiciste a esta dirección no cambian.',
      confirmar: 'Borrar',
      peligro: true,
    );
    if (!ok || !mounted) return;
    final repo = ref.read(shippingRepositoryProvider);
    await _hacer(() => repo.borrarDireccion(widget.direccion.id), 'Borramos la dirección.');
  }

  @override
  Widget build(BuildContext context) {
    final nc = context.nc;
    final d = widget.direccion;
    final repo = ref.read(shippingRepositoryProvider);
    return NcCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('${d.destinatario} · ${d.telefono}',
                    style: AppTypography.labelSemiBold(color: nc.textPrimary)),
              ),
              if (d.principal) NcStatusPill(label: 'Principal', accent: nc.successA),
            ],
          ),
          const SizedBox(height: 6),
          Text(d.resumen, style: AppTypography.bodyMedium(color: nc.textSecondary)),
          if (d.indicaciones.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(d.indicaciones, style: AppTypography.bodySmall(color: nc.textMuted)),
          ],
          const SizedBox(height: 8),
          Wrap(
            spacing: 4,
            children: [
              TextButton(
                onPressed: _ocupada ? null : () => context.push('/profile/addresses/form', extra: d),
                child: const Text('Editar'),
              ),
              if (!d.principal)
                TextButton(
                  onPressed: _ocupada ? null : () => _hacer(() => repo.hacerPrincipal(d.id), null),
                  child: const Text('Hacerla principal'),
                ),
              TextButton(onPressed: _ocupada ? null : _borrar, child: const Text('Borrar')),
            ],
          ),
        ],
      ),
    );
  }
}
