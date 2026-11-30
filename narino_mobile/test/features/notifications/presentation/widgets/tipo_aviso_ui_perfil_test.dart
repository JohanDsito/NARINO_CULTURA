import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/nc_theme.dart';
import 'package:narino_cultura/features/notifications/presentation/widgets/tipo_aviso_ui.dart';

void main() {
  test('RF40: el recordatorio de perfil tiene su propio ícono y el acento del catálogo', () {
    final ui = TipoAvisoUi.de('profile_reminder');
    expect(ui.icono, Icons.manage_accounts_outlined);
    expect(ui.acento(NcColors.light), NcColors.light.catalogo);
  });
}
