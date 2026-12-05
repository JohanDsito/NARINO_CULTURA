import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/nc_theme.dart';
import '../../../../core/utils/glosario.dart';
import '../../../../shared/widgets/design/design.dart';
import '../providers/shipping_provider.dart';
import '../widgets/envios_form.dart';

/// «Envíos» del artista (V-0037): cómo entrega sus obras y cuánto cobra. Sin esto no puede vender: el comprador elige
/// entre las formas que el artista ofrece. Las reglas y los mensajes son los del backend y la web.
class EnviosScreen extends ConsumerWidget {
  const EnviosScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nc = context.nc;
    final divipola = ref.watch(divipolaProvider);
    final envios = ref.watch(enviosProvider);
    Widget error(Object e, VoidCallback reintentar) => ListView(children: [
          NcEmptyState(
            icon: Icons.cloud_off_rounded,
            accent: nc.tomateA,
            title: 'No pudimos cargar tus envíos',
            message: e.toString(),
            actionLabel: 'Reintentar',
            onAction: reintentar,
          ),
        ]);
    return Scaffold(
      appBar: AppBar(title: const Text(TextosEntrega.envios)),
      body: divipola.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => error(e, () => ref.invalidate(divipolaProvider)),
        data: (lugares) => envios.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => error(e, () => ref.invalidate(enviosProvider)),
          data: (actuales) => EnviosForm(divipola: lugares, inicial: actuales),
        ),
      ),
    );
  }
}
