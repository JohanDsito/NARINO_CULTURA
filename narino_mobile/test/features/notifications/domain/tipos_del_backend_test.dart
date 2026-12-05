import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/notifications/presentation/widgets/tipo_aviso_ui.dart';

/// Los tipos que el backend guarda en la bandeja: las llaves de `BUILDERS` y los `TIPOS_SIN_BUILDER` (los crea una
/// migración) de `services/notification_inbox.py`, como en `constants/notifications.test.ts` de la web.
List<String> tiposDelBackend() {
  final inbox = File('../Backend/narinocultura_backend/services/notification_inbox.py').readAsStringSync();
  final tramo = inbox.substring(inbox.indexOf('BUILDERS = {'), inbox.indexOf('def build_inbox_items'));
  return [for (final m in RegExp(r'^ {4}"([A-Z_]+)"[:,]', multiLine: true).allMatches(tramo)) m[1]!];
}

void main() {
  test('cada tipo de aviso del backend tiene su ícono y su acento en la app (ninguno cae en el genérico)', () {
    final tipos = tiposDelBackend();
    expect(tipos, containsAll(['PAYOUT_PAID', 'SHIPMENT_SHIPPED', 'DATOS_PARA_VENDER', 'CONTACTO_PUBLICO']));
    final sinEstilo = [for (final t in tipos) if (identical(TipoAvisoUi.de(t), TipoAvisoUi.generico)) t];
    expect(sinEstilo, isEmpty);
  });
}
