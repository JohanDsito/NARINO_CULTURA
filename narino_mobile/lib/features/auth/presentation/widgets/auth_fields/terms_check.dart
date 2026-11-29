import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../../core/router/rutas_abiertas.dart';
import '../../../../../core/theme/app_typography.dart';
import '../../../../../core/theme/nc_theme.dart';
import '../../../../../shared/widgets/design/design.dart';

/// Casilla de términos con área táctil completa.
///
/// "Política de Privacidad" es un enlace a la política, que se lee sin sesión.
class TermsCheck extends StatefulWidget {
  const TermsCheck({
    super.key,
    required this.accepted,
    required this.onChanged,
    this.enabled = true,
    this.showError = false,
  });

  final bool accepted;
  final ValueChanged<bool> onChanged;
  final bool enabled;
  final bool showError;

  @override
  State<TermsCheck> createState() => _TermsCheckState();
}

class _TermsCheckState extends State<TermsCheck> {
  late final TapGestureRecognizer _abrirPolitica = TapGestureRecognizer()
    ..onTap = () => context.push(kRutaPoliticaPrivacidad);

  @override
  void dispose() {
    _abrirPolitica.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accepted = widget.accepted;
    final enabled = widget.enabled;
    final onChanged = widget.onChanged;
    final showError = widget.showError;
    final nc = context.nc;
    final borderColor = showError
        ? nc.tomateA.fill
        : (accepted ? nc.azul.withValues(alpha: 0.6) : nc.border);
    return NcPressable(
      onTap: enabled ? () => onChanged(!accepted) : null,
      pressedScale: 0.98,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.fromLTRB(10, 10, 14, 10),
        decoration: BoxDecoration(
          color: accepted ? nc.azulA.tint : nc.itemFill,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor),
        ),
        // Nodos separados: la casilla (con su etiqueta completa) y el enlace a la
        // política, que TalkBack debe poder activar por su cuenta.
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          child: Row(
            children: [
              Semantics(
                checked: accepted,
                label:
                    'Acepto los Términos y Condiciones y la Política de Privacidad',
                onTap: enabled ? () => onChanged(!accepted) : null,
                excludeSemantics: true,
                child: IgnorePointer(
                  child: Checkbox(value: accepted, onChanged: (_) {}),
                ),
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    style: AppTypography.bodySmall(color: nc.textSecondary)
                        .copyWith(fontSize: 13),
                    children: [
                      const TextSpan(text: 'Acepto los '),
                      TextSpan(
                        text: 'Términos y Condiciones',
                        style: TextStyle(
                            fontWeight: FontWeight.w600, color: nc.textPrimary),
                      ),
                      const TextSpan(text: ' y la '),
                      TextSpan(
                        text: 'Política de Privacidad',
                        recognizer: _abrirPolitica,
                        style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: nc.azul,
                            decoration: TextDecoration.underline),
                      ),
                      const TextSpan(text: ' de Nariño Cultura.'),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
