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

  test('#508: los avisos del pago de subastas tienen ícono propio; los de falta de pago, en tomate', () {
    const nc = NcColors.light;
    expect(TipoAvisoUi.de('AUCTION_PAYMENT_REMINDER').icono, Icons.alarm_rounded);
    expect(TipoAvisoUi.de('AUCTION_PAYMENT_REMINDER').acento(nc), nc.oroA);
    expect(TipoAvisoUi.de('AUCTION_SECOND_OFFER').icono, Icons.local_offer_outlined);
    expect(TipoAvisoUi.de('AUCTION_SECOND_OFFER').acento(nc), nc.oroA);
    expect(TipoAvisoUi.de('AUCTION_NOT_PAID').icono, Icons.money_off_rounded);
    expect(TipoAvisoUi.de('AUCTION_NOT_PAID').acento(nc), nc.tomateA);
    expect(TipoAvisoUi.de('AUCTION_PAYMENT_DECLINED').icono, Icons.credit_card_off_outlined);
    expect(TipoAvisoUi.de('AUCTION_PAYMENT_DECLINED').acento(nc), nc.tomateA);
    expect(TipoAvisoUi.de('bids_blocked').icono, Icons.do_not_disturb_on_outlined);
    expect(TipoAvisoUi.de('bids_blocked').acento(nc), nc.tomateA);
  });

  test('V-0035: el aviso del contacto público tiene su ícono y el acento del catálogo', () {
    final ui = TipoAvisoUi.de('CONTACTO_PUBLICO');
    expect(ui.icono, Icons.privacy_tip_outlined);
    expect(ui.acento(NcColors.light), NcColors.light.catalogo);
  });
}
