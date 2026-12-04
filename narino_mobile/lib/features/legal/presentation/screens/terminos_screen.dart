import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../profile/presentation/screens/privacy_policy_screen/policy_bullet.dart';
import '../../../profile/presentation/screens/privacy_policy_screen/policy_paragraph.dart';
import '../../../profile/presentation/screens/privacy_policy_screen/policy_section.dart';
import '../../../profile/presentation/screens/privacy_policy_screen/policy_subtitle.dart';
import '../../domain/terminos.dart';
import '../providers/legal_providers.dart';

/// No se pudo leer la comisión de `GET /legal/`: el texto no inventa una cifra.
const kSinComision = 'No pudimos consultar la comisión de hoy. Vuelve a abrir esta pantalla para verla.';

/// Los Términos y condiciones (V-0037, G), con el mismo texto de la web. Se leen con o sin sesión. La comisión es la
/// que dice `GET /legal/`, la misma que usa el cobro a los artistas.
class TerminosScreen extends ConsumerWidget {
  const TerminosScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final nc = context.nc;
    final legal = ref.watch(legalInfoProvider);
    final comision = legal.valueOrNull?.comisionConComa ?? '…';
    String texto(String t) => t.replaceAll(kComision, comision);
    return Scaffold(
      appBar: AppBar(title: const Text('Términos y condiciones')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          Text('Nariño Cultura · Versión $kTerminosVersion · $kTerminosFecha\nUniversidad Cooperativa de Colombia',
              textAlign: TextAlign.center, style: AppTypography.bodySmall(color: nc.textMuted)),
          const SizedBox(height: 12),
          const PolicyParagraph(kTerminosIntro),
          if (legal.hasError) ...[
            const SizedBox(height: 8),
            Text(kSinComision, style: AppTypography.bodySmall(color: nc.tomateA.ink)),
          ],
          const SizedBox(height: 12),
          for (final (i, seccion) in kTerminos.indexed)
            PolicySection(
              numero: i + 1,
              titulo: seccion.titulo,
              abierta: true,
              children: [
                for (final bloque in seccion.bloques) ...[
                  if (bloque.subtitulo case final subtitulo?) PolicySubtitle(subtitulo),
                  if (bloque.parrafo case final parrafo?) PolicyParagraph(texto(parrafo)),
                  for (final vineta in bloque.vinetas) PolicyBullet(texto(vineta)),
                ],
              ],
            ),
        ],
      ),
    );
  }
}
