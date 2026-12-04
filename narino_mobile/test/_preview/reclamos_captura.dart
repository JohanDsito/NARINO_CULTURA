// herramienta de diseño (V-0037, F, RF46): «Tengo un problema» y el reclamo en el pedido, «Tu versión» en «Mis ventas»
// y la dirección de devolución en «Envíos». Se corre como dice preview_support.dart (OUT, FONTS e ICONS).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/shipping/domain/envio_model.dart';
import 'package:narino_cultura/features/shipping/domain/envios_model.dart';
import 'package:narino_cultura/features/shipping/presentation/screens/envios_screen.dart';
import 'package:narino_cultura/features/shipping/presentation/widgets/envio_del_comprador.dart';
import 'package:narino_cultura/features/shipping/presentation/widgets/envio_del_vendedor.dart';

import '../features/shipping/envio_del_vendedor_test.dart' show venta;
import '../features/shipping/envios_test.dart' show enviosJson;
import '../features/shipping/reclamos_data_test.dart' show reclamoJson;
import '../features/shipping/shipping_data_test.dart' show envioJson;
import '../features/shipping/support/repo_falso.dart';
import 'preview_support.dart';

const _motivos = [
  {'code': 'DANADA', 'label': 'Llegó dañada'},
  {'code': 'NO_CORRESPONDE', 'label': 'No corresponde a la descripción'},
  {'code': 'RETRACTO', 'label': 'Quiero devolverla'},
];

const _entregada = {
  'status': 'ENTREGADO',
  'delivery_confirmed_by': 'COMPRADOR',
  'delivered_at': '2026-12-09T16:00:00Z',
};

Widget _pagina(String titulo, Widget hijo) => Scaffold(
      appBar: AppBar(title: Text(titulo)),
      body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: hijo),
    );

Widget _comprador(Map<String, dynamic> cambios) => _pagina(
      'Tu pedido',
      EnvioDelComprador(envio: EnvioModel.fromJson({...envioJson, ...cambios}), orderId: 'o1'),
    );

void main() {
  setUpAll(loadPreviewFonts);

  for (final dark in [false, true]) {
    final modo = dark ? 'oscuro' : 'claro';

    testWidgets('tengo un problema ($modo)', (tester) async {
      await capture(
        tester,
        name: 'tengo_un_problema',
        dark: dark,
        height: 1000,
        overrides: conRepo(RepoFalso()),
        home: _comprador({..._entregada, 'claim_reasons': _motivos}),
        interact: (t) async {
          await t.tap(find.text('Tengo un problema'));
          await t.pump(const Duration(milliseconds: 300));
          await t.tap(find.text('Llegó dañada'));
          await t.pump(const Duration(milliseconds: 300));
          await t.enterText(find.byType(TextField).first, 'El marco llegó partido en una esquina.');
        },
      );
    });

    testWidgets('reclamo abierto ($modo)', (tester) async {
      await capture(
        tester,
        name: 'reclamo_abierto',
        dark: dark,
        height: 700,
        overrides: conRepo(RepoFalso()),
        home: _comprador({
          ..._entregada,
          'status': 'EN_RECLAMO',
          'claim': reclamoJson({
            'photos': ['https://cdn.test/c1.jpg', 'https://cdn.test/c2.jpg'],
          }),
        }),
      );
    });

    testWidgets('cuenta del reembolso ($modo)', (tester) async {
      await capture(
        tester,
        name: 'cuenta_del_reembolso',
        dark: dark,
        height: 1260,
        overrides: conRepo(RepoFalso()),
        home: _comprador({
          ..._entregada,
          'status': 'CANCELADO',
          'claim': reclamoJson({
            'status': 'POR_REEMBOLSAR',
            'status_display': 'Por reembolsar',
            'decision_note': 'Las fotos muestran el marco partido.',
            'refund_method': 'TRANSFERENCIA',
            'needs_refund_account': true,
            'refund_account': '',
          }),
        }),
      );
    });

    testWidgets('reembolsado ($modo)', (tester) async {
      await capture(
        tester,
        name: 'reembolsado',
        dark: dark,
        height: 700,
        overrides: conRepo(RepoFalso()),
        home: _comprador({
          ..._entregada,
          'status': 'CANCELADO',
          'claim': reclamoJson({
            'status': 'REEMBOLSADO',
            'status_display': 'Reembolsado',
            'decision_note': 'Las fotos muestran el marco partido.',
            'refund_method': 'TRANSFERENCIA',
            'refund_account': 'Nequi •••• 4567',
            'refund_reference': 'TRF-2026-1209',
            'refunded_at': '2026-12-10T15:00:00Z',
          }),
        }),
      );
    });

    testWidgets('tu versión ($modo)', (tester) async {
      await capture(
        tester,
        name: 'tu_version',
        dark: dark,
        height: 1100,
        overrides: conRepo(RepoFalso()),
        home: _pagina(
          'Mis ventas',
          EnvioDelVendedor(
            venta: venta({
              ..._entregada,
              'status': 'EN_RECLAMO',
              'claim': reclamoJson({
                'artist_response': 'La empaqué en doble caja con esquineros; adjunto cómo salió del taller.',
                'artist_photos': ['https://cdn.test/a1.jpg'],
                'artist_responded_at': '2026-12-09T20:00:00Z',
              }),
            }),
            onCambio: () {},
          ),
        ),
        interact: (t) async {
          await t.tap(find.text('Cambiar tu versión'));
          await t.pump(const Duration(milliseconds: 300));
          await t.ensureVisible(find.text('Tu versión').last);
        },
      );
    });

    testWidgets('envíos con la dirección de devolución ($modo)', (tester) async {
      final repo = RepoFalso()..envios = EnviosModel.fromJson(enviosJson);
      await capture(
        tester,
        name: 'envios_devolucion',
        dark: dark,
        height: 1350,
        overrides: conRepo(repo),
        home: const EnviosScreen(),
      );
    });
  }
}
