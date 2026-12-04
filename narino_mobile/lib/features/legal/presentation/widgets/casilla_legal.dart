import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/router/rutas_abiertas.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/theme/nc_theme.dart';
import '../../../../shared/widgets/design/design.dart';

/// Casilla de aceptación con área táctil completa (V-0037, G).
///
/// Son dos, aparte: la autorización de datos de la Ley 1581 tiene que ser expresa, así que no va junto con los
/// Términos. El nombre del documento es un enlace que lo abre sin sesión y sin marcar la casilla.
class CasillaLegal extends StatefulWidget {
  /// «Autorizo el tratamiento de mis datos según la Política de privacidad».
  const CasillaLegal.privacidad({
    super.key,
    required this.accepted,
    required this.onChanged,
    this.enabled = true,
    this.showError = false,
  })  : antes = 'Autorizo el tratamiento de mis datos según la ',
        enlace = 'Política de privacidad',
        ruta = kRutaPoliticaPrivacidad;

  /// «Acepto los Términos y condiciones».
  const CasillaLegal.terminos({
    super.key,
    required this.accepted,
    required this.onChanged,
    this.enabled = true,
    this.showError = false,
  })  : antes = 'Acepto los ',
        enlace = 'Términos y condiciones',
        ruta = kRutaTerminos;

  final bool accepted;
  final ValueChanged<bool> onChanged;
  final String antes;
  final String enlace;
  final String ruta;
  final bool enabled;
  final bool showError;

  /// Lo que dice el lector de pantalla de la casilla.
  String get etiqueta => '$antes$enlace';

  @override
  State<CasillaLegal> createState() => _CasillaLegalState();
}

class _CasillaLegalState extends State<CasillaLegal> {
  late final TapGestureRecognizer _abrir = TapGestureRecognizer()..onTap = () => context.push(widget.ruta);

  @override
  void dispose() {
    _abrir.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final accepted = widget.accepted;
    final enabled = widget.enabled;
    final onChanged = widget.onChanged;
    final nc = context.nc;
    final borderColor =
        widget.showError ? nc.tomateA.fill : (accepted ? nc.azul.withValues(alpha: 0.6) : nc.border);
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
        // Nodos separados: la casilla (con su etiqueta completa) y el enlace al documento, que TalkBack debe poder
        // activar por su cuenta.
        child: Semantics(
          container: true,
          explicitChildNodes: true,
          child: Row(
            children: [
              Semantics(
                checked: accepted,
                label: widget.etiqueta,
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
                    style: AppTypography.bodySmall(color: nc.textSecondary).copyWith(fontSize: 13),
                    children: [
                      TextSpan(text: widget.antes),
                      TextSpan(
                        text: widget.enlace,
                        recognizer: _abrir,
                        style: TextStyle(
                            fontWeight: FontWeight.w600, color: nc.azul, decoration: TextDecoration.underline),
                      ),
                      const TextSpan(text: '.'),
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
