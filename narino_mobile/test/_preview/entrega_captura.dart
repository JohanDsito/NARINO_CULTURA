// Herramienta de diseño: capturas de RF45 (V-0037), la entrega de las compras, con los datos del seed local, los
// mismos de las capturas de la web. Se corre con lo de `preview_support.dart`.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/marketplace/domain/order_model.dart';
import 'package:narino_cultura/features/shipping/domain/cotizacion_model.dart';
import 'package:narino_cultura/features/shipping/domain/direccion_model.dart';
import 'package:narino_cultura/features/shipping/domain/envio_model.dart';
import 'package:narino_cultura/features/shipping/domain/envios_model.dart';
import 'package:narino_cultura/features/shipping/presentation/screens/entrega_screen.dart';
import 'package:narino_cultura/features/shipping/presentation/screens/envios_screen.dart';
import 'package:narino_cultura/features/shipping/presentation/screens/mis_direcciones_screen.dart';
import 'package:narino_cultura/features/shipping/presentation/widgets/envio_del_comprador.dart';
import 'package:narino_cultura/features/shipping/presentation/widgets/envio_del_vendedor.dart';

import '../features/shipping/envios_test.dart' show enviosJson;
import '../features/shipping/shipping_data_test.dart' show direccionJson, envioJson;
import '../features/shipping/support/repo_falso.dart';
import 'preview_support.dart';

// Los «Envíos» de Ana Barniz en seed_demo
final _enviosDelSeed = {
  ...enviosJson,
  'rate_national': '25000.00',
  'pickup_address': 'Taller de barniz, Carrera 27 # 19-40, Pasto',
  'pickup_schedule': 'Lunes a sábado, 9 a. m. a 5 p. m.',
  'return_address': '',
};

const _cotizacion = {
  'groups': [
    {
      'artist_id': 'ar1',
      'artist_name': 'Ana Barniz',
      'items': [
        {'artwork_id': 'w1', 'title': 'Volcán Galeras', 'price': '450000.00'},
      ],
      'subtotal': '450000.00',
      'dispatch_days': 3,
      'options': [
        {'method': 'ENVIO', 'available': true, 'cost': '8000.00', 'zone': 'LOCAL', 'reason': ''},
        {'method': 'RECOGER', 'available': true, 'cost': '0.00', 'zone': '', 'reason': ''},
      ],
      'selected': null,
      'pilot_test': false,
    },
  ],
};

const _porEnvio = {
  'artist_name': 'Ana Barniz',
  'cost': '8000.00',
  'recipient_name': 'Carlos Díaz',
  'recipient_phone': '3001234567',
  'municipality_name': 'Pasto',
  'department_name': 'Nariño',
  'address_line': 'Calle 18 # 25-30',
  'neighborhood': 'Centro',
  'instructions': '',
  'dispatch_days': 3,
  'dispatch_due_date': '2026-12-10',
  'carrier': '',
  'carrier_display': '',
  'tracking_number': '',
  'tracking_url': '',
  'shipped_at': null,
};

final _enviado = {
  ..._porEnvio,
  'status': 'ENVIADO',
  'carrier': 'SERVIENTREGA',
  'carrier_display': 'Servientrega',
  'tracking_number': '2045 8812 0031',
  'tracking_url': '',
  'proof_image_url': '',
  'shipped_at': '2026-12-04T14:00:00Z',
};

const _paraRecoger = {
  'artist_name': 'Ana Barniz',
  'method': 'RECOGER',
  'cost': '0.00',
  'recipient_name': '',
  'recipient_phone': '',
  'municipality_name': '',
  'department_name': '',
  'address_line': '',
  'neighborhood': '',
  'instructions': '',
  'pickup_address': 'Taller de barniz, Carrera 27 # 19-40, Pasto',
  'pickup_schedule': 'Lunes a sábado, 9 a. m. a 5 p. m.',
  'pickup_code': '75U843',
  'dispatch_days': 3,
  'dispatch_due_date': '2026-12-10',
  'status': 'LISTO_PARA_RECOGER',
  'carrier': '',
  'carrier_display': '',
  'tracking_number': '',
  'tracking_url': '',
  'shipped_at': null,
};

Widget _pagina(String titulo, Widget hijo) => Scaffold(
      appBar: AppBar(title: Text(titulo)),
      body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: hijo),
    );

Widget _comprador(Map<String, dynamic> envio) =>
    _pagina('Tu pedido', EnvioDelComprador(envio: EnvioModel.fromJson({...envioJson, ...envio}), orderId: 'o1'));

Widget _vendedor(String id, String titulo, Map<String, dynamic> envio) => _pagina(
      'Pedidos por entregar',
      EnvioDelVendedor(
        venta: OrderModel.fromJson({
          'id': id,
          'status': 'PAGADO',
          'total_amount': '458000.00',
          'seller_amount': '450000.00',
          'created_at': '2026-12-04T15:00:00Z',
          'items': [
            {'artwork': 'w1', 'artwork_title': titulo, 'price': '450000.00'},
          ],
          'shipment': {...envioJson, ...envio},
        }),
        onCambio: () {},
      ),
    );

void main() {
  setUpAll(loadPreviewFonts);

  for (final dark in [false, true]) {
    final modo = dark ? 'oscuro' : 'claro';

    testWidgets('entrega al comprar ($modo)', (tester) async {
      final repo = RepoFalso()..cotizacion = CotizacionModel.fromJson(_cotizacion);
      await capture(
        tester,
        name: 'app_entrega',
        dark: dark,
        height: 900,
        overrides: conRepo(repo),
        home: const EntregaScreen(),
        interact: (t) async {
          await t.tap(find.text('Envío por transportadora'));
          await t.pump(const Duration(milliseconds: 300));
        },
      );
    });

    testWidgets('mis direcciones ($modo)', (tester) async {
      await capture(
        tester,
        name: 'app_mis_direcciones',
        dark: dark,
        // La dirección del seed no trae indicaciones
        overrides: conRepo(RepoFalso()..direcciones = [DireccionModel.fromJson({...direccionJson, 'instructions': ''})]),
        home: const MisDireccionesScreen(),
      );
    });

    testWidgets('envíos ($modo)', (tester) async {
      final repo = RepoFalso()..envios = EnviosModel.fromJson(_enviosDelSeed);
      await capture(
        tester,
        name: 'app_envios',
        dark: dark,
        height: 1350,
        overrides: conRepo(repo),
        home: const EnviosScreen(),
      );
    });

    testWidgets('pedidos por entregar ($modo)', (tester) async {
      await capture(
        tester,
        name: 'app_pedidos_por_entregar',
        dark: dark,
        height: 900,
        overrides: conRepo(RepoFalso()),
        home: _vendedor('bc630ff7-0000', 'Volcán Galeras', {..._porEnvio, 'status': 'POR_DESPACHAR'}),
        interact: (t) async {
          await t.tap(find.text('Marcar como enviada'));
          await t.pump(const Duration(milliseconds: 300));
          await t.tap(find.text('Transportadora'));
          await t.pumpAndSettle();
          await t.tap(find.text('Servientrega').last);
          await t.pumpAndSettle();
          await t.enterText(find.widgetWithText(TextField, 'Número de guía'), '2045 8812 0031');
          await t.pump();
        },
      );
    });

    testWidgets('pedido enviado ($modo)', (tester) async {
      await capture(
        tester,
        name: 'app_pedido_enviado',
        dark: dark,
        overrides: conRepo(RepoFalso()),
        home: _comprador(_enviado),
      );
    });

    testWidgets('pedido para recoger ($modo)', (tester) async {
      await capture(
        tester,
        name: 'app_pedido_para_recoger',
        dark: dark,
        overrides: conRepo(RepoFalso()),
        home: _comprador(_paraRecoger),
      );
    });

    testWidgets('confirmar entrega ($modo)', (tester) async {
      await capture(
        tester,
        name: 'app_confirmar_entrega',
        dark: dark,
        overrides: conRepo(RepoFalso()),
        home: _vendedor('9c31321e-0000', 'Barniz de Pasto', {..._paraRecoger, 'dispatch_due_date': null}),
      );
    });
  }
}
