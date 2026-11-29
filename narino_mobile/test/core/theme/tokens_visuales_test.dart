import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/app_colors.dart';
import 'package:narino_cultura/core/theme/nc_theme.dart';

/// Tokens visuales compartidos con la web (tabla del plan de paridad). La app
/// es la fuente de verdad: si un valor cambia aquí, hay que cambiarlo también
/// en la web y en la tabla.
void main() {
  test('modo claro: subtle, texto secundario, texto tenue y borde', () {
    expect(AppColors.bgSubtleLight, const Color(0xFFEBEBED));
    expect(AppColors.textSecondaryLight, const Color(0xFF626267));
    expect(AppColors.textMutedLight, const Color(0xFF6A6A6F));
    expect(AppColors.borderLight, const Color(0x0F000000)); // rgba(0,0,0,.06)
  });

  test('modo oscuro: texto secundario, texto tenue y tintas tomate y magenta',
      () {
    expect(AppColors.textSecondaryDark, const Color(0xFF9A9AA0));
    expect(AppColors.textMutedDark, const Color(0xFF84848A));
    expect(AppColors.tomateInkDark, const Color(0xFFFF4D26));
    expect(AppColors.magentaInkDark, const Color(0xFFFF3377));
  });

  test('el tema Carnaval usa esos mismos valores', () {
    expect(NcColors.light.bgSubtle, AppColors.bgSubtleLight);
    expect(NcColors.light.textSecondary, const Color(0xFF626267));
    expect(NcColors.light.textMuted, const Color(0xFF6A6A6F));
    expect(NcColors.light.border, const Color(0x0F000000));
    expect(NcColors.dark.textSecondary, const Color(0xFF9A9AA0));
    expect(NcColors.dark.textMuted, const Color(0xFF84848A));
    expect(NcColors.dark.tomateA.ink, const Color(0xFFFF4D26));
    expect(NcColors.dark.magentaA.ink, const Color(0xFFFF3377));
  });

  test('el relleno magenta no se usa como texto sobre fondo oscuro', () {
    // #E50050 sobre #050505 da 3,96:1: el texto usa la tinta #FF3377.
    expect(NcColors.dark.magentaA.fill, const Color(0xFFE50050));
    expect(NcColors.dark.magentaA.ink, isNot(NcColors.dark.magentaA.fill));
  });
}
