// herramienta de diseño (V-0037, F, RF46): «Tengo un problema» y el reclamo en el pedido, «Tu versión» en «Mis ventas»
// y la dirección de devolución en «Envíos». Se corre como dice preview_support.dart (OUT, FONTS e ICONS).
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/providers/leer_bytes_provider.dart';
import 'package:narino_cultura/features/marketplace/domain/order_model.dart';
import 'package:narino_cultura/features/shipping/domain/envio_model.dart';
import 'package:narino_cultura/features/shipping/domain/envios_model.dart';
import 'package:narino_cultura/features/shipping/presentation/screens/envios_screen.dart';
import 'package:narino_cultura/features/shipping/presentation/widgets/envio_del_comprador.dart';
import 'package:narino_cultura/features/shipping/presentation/widgets/envio_del_vendedor.dart';

import '../features/shipping/envios_test.dart' show enviosJson;
import '../features/shipping/reclamos_data_test.dart' show reclamoJson;
import '../features/shipping/shipping_data_test.dart' show envioJson;
import '../features/shipping/support/repo_falso.dart';
import '../support/profile_fake_image_picker.dart';
import 'preview_support.dart';

const _motivos = [
  {'code': 'DANADA', 'label': 'Llegó dañada'},
  {'code': 'NO_CORRESPONDE', 'label': 'No corresponde a la descripción'},
  {'code': 'RETRACTO', 'label': 'Quiero devolverla'},
];

// Los datos del seed local, los mismos de las capturas de la web
const _entregada = {
  'artist_name': 'Ana Barniz',
  'cost': '8000.00',
  'recipient_name': 'Carlos Díaz',
  'municipality_name': 'Pasto',
  'address_line': 'Calle 18 # 25-30',
  'neighborhood': 'Centro',
  'instructions': '',
  'carrier_display': 'Servientrega',
  'tracking_number': '2045 8812 0031',
  'tracking_url': '',
  'shipped_at': '2026-12-04T14:00:00Z',
  'status': 'ENTREGADO',
  'delivery_confirmed_by': 'COMPRADOR',
  'delivered_at': '2026-12-04T20:00:00Z',
};

Map<String, dynamic> _reclamo([Map<String, dynamic> cambios = const {}]) => reclamoJson({
      'description': 'El marco llegó partido en la esquina de abajo y el vidrio rayado. La caja venía golpeada.',
      'photos': ['https://cdn.test/c1.jpg', 'https://cdn.test/c2.jpg'],
      'amount': '288000.00',
      ...cambios,
    });

const _razon = 'Las fotos muestran el marco partido; la caja llegó golpeada en el transporte.';

Widget _pagina(String titulo, Widget hijo) => Scaffold(
      appBar: AppBar(title: Text(titulo)),
      body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: hijo),
    );

Widget _comprador(Map<String, dynamic> cambios) => _pagina(
      'Tu pedido',
      EnvioDelComprador(envio: EnvioModel.fromJson({...envioJson, ...cambios}), orderId: 'o1'),
    );

/// Un recuadro de color con su diagonal, como las fotos de prueba de las capturas de la web.
Future<ui.Image> _cuadro(Color color) async {
  final grabadora = ui.PictureRecorder();
  const lado = 128.0;
  final lienzo = Canvas(grabadora);
  final trazo = Paint()
    ..color = color
    ..style = PaintingStyle.stroke
    ..strokeWidth = 4;
  lienzo
    ..drawRect(const Rect.fromLTWH(0, 0, lado, lado), Paint()..color = color.withValues(alpha: 0.3))
    ..drawRect(const Rect.fromLTWH(16, 24, lado - 32, lado - 48), trazo)
    ..drawLine(const Offset(16, 24), const Offset(lado - 16, lado - 24), trazo..strokeWidth = 2);
  return grabadora.endRecording().toImage(lado.toInt(), lado.toInt());
}

/// Sin red en `flutter test`: las fotos del reclamo se dejan ya descargadas en la caché de imágenes.
Future<void> _fotosDescargadas(WidgetTester t) => t.runAsync(() async {
      for (final (url, color) in [
        ('https://cdn.test/c1.jpg', const Color(0xFF9A5B2E)),
        ('https://cdn.test/c2.jpg', const Color(0xFF3E5C9A)),
        ('https://cdn.test/a1.jpg', const Color(0xFF5C8A3E)),
      ]) {
        final imagen = await _cuadro(color);
        PaintingBinding.instance.imageCache.putIfAbsent(
          CachedNetworkImageProvider(url),
          () => OneFrameImageStreamCompleter(SynchronousFuture(ImageInfo(image: imagen))),
        );
      }
    });

void main() {
  setUpAll(loadPreviewFonts);
  late Uint8List elegida;
  setUpAll(() async {
    final imagen = await _cuadro(const Color(0xFF9A5B2E));
    elegida = (await imagen.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
  });

  for (final dark in [false, true]) {
    final modo = dark ? 'oscuro' : 'claro';

    testWidgets('tengo un problema ($modo)', (tester) async {
      installProfileFakeImagePicker(imagePath: '/fotos/marco.png');
      await _fotosDescargadas(tester);
      await capture(
        tester,
        name: 'tengo_un_problema',
        dark: dark,
        height: 1100,
        overrides: [...conRepo(RepoFalso()), leerBytesProvider.overrideWithValue((_) async => elegida)],
        home: _comprador({..._entregada, 'claim_reasons': _motivos}),
        interact: (t) async {
          await t.tap(find.text('Tengo un problema'));
          await t.pump(const Duration(milliseconds: 300));
          await t.tap(find.text('Llegó dañada'));
          await t.pump(const Duration(milliseconds: 300));
          await t.enterText(find.byType(TextField).first,
              'El marco llegó partido en la esquina de abajo y el vidrio rayado. La caja venía golpeada.');
          await t.tap(find.text('Agregar foto'));
          for (var i = 0; i < 4; i++) {
            await t.pump(const Duration(milliseconds: 200));
          }
          await t.tap(find.text('Elegir de la galería'));
          for (var i = 0; i < 4; i++) {
            await t.pump(const Duration(milliseconds: 200));
          }
          await t.runAsync(() => precacheImage(MemoryImage(elegida), t.element(find.text('Agregar foto'))));
        },
      );
    });

    testWidgets('reclamo abierto ($modo)', (tester) async {
      await _fotosDescargadas(tester);
      await capture(
        tester,
        name: 'reclamo_abierto',
        dark: dark,
        height: 700,
        overrides: conRepo(RepoFalso()),
        home: _comprador({
          ..._entregada,
          'status': 'EN_RECLAMO',
          'claim': _reclamo(),
        }),
      );
    });

    testWidgets('cuenta del reembolso ($modo)', (tester) async {
      await _fotosDescargadas(tester);
      await capture(
        tester,
        name: 'cuenta_del_reembolso',
        dark: dark,
        height: 1260,
        overrides: conRepo(RepoFalso()),
        home: _comprador({
          ..._entregada,
          'status': 'CANCELADO',
          'claim': _reclamo({
            'status': 'POR_REEMBOLSAR',
            'status_display': 'Por reembolsar',
            'decision_note': _razon,
            'refund_method': 'TRANSFERENCIA',
            'needs_refund_account': true,
            'refund_account': '',
          }),
        }),
      );
    });

    testWidgets('reembolsado ($modo)', (tester) async {
      await _fotosDescargadas(tester);
      await capture(
        tester,
        name: 'reembolsado',
        dark: dark,
        height: 700,
        overrides: conRepo(RepoFalso()),
        home: _comprador({
          ..._entregada,
          'status': 'CANCELADO',
          'claim': _reclamo({
            'status': 'REEMBOLSADO',
            'status_display': 'Reembolsado',
            'decision_note': _razon,
            'refund_method': 'TRANSFERENCIA',
            'refund_account': 'Nequi •••• 4567',
            'refund_reference': 'TRF-20261204-0183',
            'refunded_at': '2026-12-05T15:00:00Z',
          }),
        }),
      );
    });

    testWidgets('tu versión ($modo)', (tester) async {
      await _fotosDescargadas(tester);
      await capture(
        tester,
        name: 'tu_version',
        dark: dark,
        height: 1100,
        overrides: conRepo(RepoFalso()),
        home: _pagina(
          'Mis ventas',
          EnvioDelVendedor(
            venta: OrderModel.fromJson({
              'id': '88dff497-0000',
              'status': 'PAGADO',
              'total_amount': '288000.00',
              'seller_amount': '252000.00',
              'created_at': '2026-12-03T15:00:00Z',
              'items': [
                {'artwork': 'w1', 'artwork_title': 'Carnaval de Negros y Blancos', 'price': '280000.00'},
              ],
              'shipment': {
                ...envioJson,
                ..._entregada,
                'status': 'EN_RECLAMO',
                'claim': _reclamo({
                  'artist_response': 'La empaqué con esquineros y doble caja; la guía de Servientrega la entregó sin '
                      'novedad. Adjunto el empaque.',
                  'artist_photos': ['https://cdn.test/a1.jpg'],
                  'artist_responded_at': '2026-12-04T22:00:00Z',
                }),
              },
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
