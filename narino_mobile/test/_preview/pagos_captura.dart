// Herramienta de diseño: capturas de RF47 (V-0037), «Mis pagos» del artista. La respuesta de `GET /payouts/me/` es la
// del seed local después del escenario de las capturas de la web (retenida sin entrega, retenida con fecha, liberada
// y anulada), así la web y la app muestran lo mismo. Se corre con lo de `preview_support.dart`.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/payouts/domain/mis_pagos_model.dart';
import 'package:narino_cultura/features/payouts/presentation/providers/payouts_provider.dart';
import 'package:narino_cultura/features/payouts/presentation/screens/my_payouts_screen.dart';

import 'preview_support.dart';

const _misPagos = r'''
{
  "held_total": "778000.00",
  "pending_total": "390000.00",
  "paid_total": "0.00",
  "payout_account": {
    "holder_name": "Ana Benavides",
    "method": "BANCO",
    "bank_name": "Banco de demostración",
    "account": "•••• 5678"
  },
  "results": [
    {
      "id": "4d5ee429-9fe7-4086-bc76-adec37269402",
      "order_id": "cdcee9af-fcf2-4298-9bc9-6c04efd5aa52",
      "order_reference": "CDCEE9AF",
      "order_type": "COMPRA_DIRECTA",
      "artworks": [
        "Carnaval de Negros y Blancos"
      ],
      "gross_amount": "280000.00",
      "commission_percent": "0.00",
      "commission_amount": "0.00",
      "shipping_amount": "0.00",
      "net_amount": "280000.00",
      "status": "ANULADA",
      "status_display": "Anulada",
      "release_at": null,
      "hold_reason": "",
      "paid_at": null,
      "transfer_reference": "",
      "created_at": "2026-12-04T17:50:32.567817-05:00"
    },
    {
      "id": "7a71f6f1-838a-4c2f-aebe-8b5810c4ef7a",
      "order_id": "96eeda98-2bfa-4fad-b2d8-7025d7406ea3",
      "order_reference": "96EEDA98",
      "order_type": "COMPRA_DIRECTA",
      "artworks": [
        "Laguna de la Cocha"
      ],
      "gross_amount": "390000.00",
      "commission_percent": "0.00",
      "commission_amount": "0.00",
      "shipping_amount": "0.00",
      "net_amount": "390000.00",
      "status": "PENDIENTE",
      "status_display": "Por pagar",
      "release_at": "2026-12-04",
      "hold_reason": "",
      "paid_at": null,
      "transfer_reference": "",
      "created_at": "2026-12-04T17:50:32.496576-05:00"
    },
    {
      "id": "11ed2504-aef6-4e2e-bace-19d463f0ebe5",
      "order_id": "c3fb5e25-e197-4f56-8011-0adc3f518552",
      "order_reference": "C3FB5E25",
      "order_type": "COMPRA_DIRECTA",
      "artworks": [
        "Barniz de Pasto"
      ],
      "gross_amount": "320000.00",
      "commission_percent": "0.00",
      "commission_amount": "0.00",
      "shipping_amount": "0.00",
      "net_amount": "320000.00",
      "status": "RETENIDA",
      "status_display": "Retenida",
      "release_at": "2026-12-15",
      "hold_reason": "Se libera el 15 de diciembre, si no hay reclamos.",
      "paid_at": null,
      "transfer_reference": "",
      "created_at": "2026-12-04T17:31:46.924083-05:00"
    },
    {
      "id": "61dd39c7-e718-4e9f-b10e-66d6a5411324",
      "order_id": "a0dcfada-2d37-4ad6-ad98-3fa528e0d6dc",
      "order_reference": "A0DCFADA",
      "order_type": "COMPRA_DIRECTA",
      "artworks": [
        "Volcán Galeras"
      ],
      "gross_amount": "450000.00",
      "commission_percent": "0.00",
      "commission_amount": "0.00",
      "shipping_amount": "8000.00",
      "net_amount": "458000.00",
      "status": "RETENIDA",
      "status_display": "Retenida",
      "release_at": null,
      "hold_reason": "Se libera 5 días hábiles después de que el comprador reciba la obra.",
      "paid_at": null,
      "transfer_reference": "",
      "created_at": "2026-12-04T17:31:34.637568-05:00"
    }
  ]
}
''';

void main() {
  setUpAll(loadPreviewFonts);

  for (final dark in [false, true]) {
    testWidgets('mis pagos (${dark ? 'oscuro' : 'claro'})', (tester) async {
      final pagos = MisPagosModel.fromJson(jsonDecode(_misPagos) as Map<String, dynamic>);
      await capture(
        tester,
        name: 'app_mis_pagos',
        dark: dark,
        height: 1050,
        overrides: [misPagosProvider.overrideWith((ref) async => pagos)],
        home: const MyPayoutsScreen(),
      );
    });
  }
}
