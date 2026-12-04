import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/shipping/domain/envio_model.dart';
import 'package:narino_cultura/features/shipping/presentation/widgets/envio_del_comprador.dart';

import '../marketplace/support/mkt_install_fake_url_launcher.dart';
import 'shipping_data_test.dart' show envioJson;
import 'support/repo_falso.dart';

void main() {
  late RepoFalso repo;
  late List<String> abiertas;
  setUp(() {
    repo = RepoFalso();
    abiertas = installMktFakeUrlLauncher();
  });

  Future<void> ver(WidgetTester tester, Map<String, dynamic> cambios) => montar(
        tester,
        Scaffold(
          body: EnvioDelComprador(key: UniqueKey(), envio: EnvioModel.fromJson({...envioJson, ...cambios}), orderId: 'o1'),
        ),
        overrides: conRepo(repo),
      );

  test('solo se abren enlaces http(s) con servidor, como en la web', () {
    expect(enlaceSeguro('https://envia.co/r/1'), Uri.parse('https://envia.co/r/1'));
    expect(enlaceSeguro('http://envia.co'), isNotNull);
    for (final malo in ['', 'javascript:alert(1)', 'ftp://envia.co', 'https:///sin-servidor', 'http://[']) {
      expect(enlaceSeguro(malo), isNull, reason: malo);
    }
  });

  testWidgets('enviada por transportadora: a dónde va, la guía y el seguimiento', (tester) async {
    await ver(tester, const {});
    expect(find.text('Ana · Envío por transportadora · \$12.000'), findsOneWidget);
    expect(find.text('Enviado'), findsOneWidget);
    expect(find.text('Para Carmen · Carrera 6 # 12-40, Centro · Ipiales, Nariño'), findsOneWidget);
    expect(find.text('Envía · guía 014-123 · enviada el 8 de diciembre'), findsOneWidget);
    expect(find.text('Ver comprobante'), findsNothing);
    await tester.tap(find.text('Seguir el envío'));
    await asentar(tester);
    expect(abiertas, ['https://envia.co/r/1']);
  });

  testWidgets('por despachar, sin barrio ni guía: dice hasta cuándo la despacha', (tester) async {
    await ver(tester, const {
      'status': 'POR_DESPACHAR',
      'neighborhood': null,
      'address_line': null,
      'carrier_display': '',
      'tracking_url': '',
      'shipped_at': null,
    });
    expect(find.text('Para Carmen ·  · Ipiales, Nariño'), findsOneWidget);
    expect(find.text('El artista la despacha a más tardar el 11 de diciembre.'), findsOneWidget);
    expect(find.text('Seguir el envío'), findsNothing);
    expect(find.text('Recibí mi obra'), findsNothing);
  });

  testWidgets('para recoger: dónde, el horario, el plazo y el código', (tester) async {
    await ver(tester, const {
      'method': 'RECOGER',
      'cost': '0.00',
      'status': 'POR_DESPACHAR',
      'pickup_address': 'Taller de Ana, Calle 5 # 3-10',
      'pickup_schedule': 'Lunes a viernes, 9 a 5',
      'pickup_code': 'K7Q2M',
      'carrier_display': '',
      'tracking_url': '',
      'proof_image_url': 'https://cdn.test/comprobante.jpg',
    });
    expect(find.text('Ana · Recoger en persona · Gratis'), findsOneWidget);
    expect(find.text('Recoges en Taller de Ana, Calle 5 # 3-10 · Lunes a viernes, 9 a 5'), findsOneWidget);
    expect(find.text('El artista la tiene lista a más tardar el 11 de diciembre.'), findsOneWidget);
    expect(find.text('Código de entrega: K7Q2M'), findsOneWidget);
    await tester.tap(find.text('Ver comprobante'));
    await asentar(tester);
    expect(abiertas, ['https://cdn.test/comprobante.jpg']);
  });

  testWidgets('lista para recoger sin horario ni punto: se puede confirmar', (tester) async {
    await ver(tester, const {
      'method': 'RECOGER',
      'status': 'LISTO_PARA_RECOGER',
      'pickup_address': 'Taller de Ana',
      'pickup_code': 'K7Q2M',
    });
    expect(find.text('Recoges en Taller de Ana'), findsOneWidget);
    expect(find.text('Recibí mi obra'), findsOneWidget);
  });

  testWidgets('entregada: cuándo y quién la confirmó; el código ya no se muestra', (tester) async {
    for (final c in {
      'COMPRADOR': 'Entregada el 9 de diciembre. Confirmaste que la recibiste.',
      'ARTISTA': 'Entregada el 9 de diciembre. El artista confirmó la entrega con tu código.',
      'AUTOMATICA': 'Entregada el 9 de diciembre. La dimos por entregada: pasó el plazo sin que nos dijeras nada.',
      '': 'Entregada el 9 de diciembre.',
    }.entries) {
      await ver(tester, {
        'method': 'RECOGER',
        'status': 'ENTREGADO',
        'pickup_address': null,
        'pickup_code': 'K7Q2M',
        'delivered_at': '2026-12-09T17:00:00Z',
        'delivery_confirmed_by': c.key,
        'tracking_url': 'javascript:alert(1)',
      });
      expect(find.text(c.value), findsOneWidget, reason: c.key);
      expect(find.textContaining('Recoges en'), findsNothing);
      expect(find.textContaining('K7Q2M'), findsNothing);
      expect(find.text('Seguir el envío'), findsNothing);
      expect(find.text('Recibí mi obra'), findsNothing);
    }
  });

  testWidgets('«Recibí mi obra» pide confirmar; si falla, lo dice y deja reintentar', (tester) async {
    await ver(tester, const {});
    await tester.tap(find.text('Recibí mi obra'));
    await asentar(tester);
    expect(find.text('¿Ya tienes tu obra?'), findsOneWidget);
    await tester.tap(find.text('Cancelar'));
    await asentar(tester);
    expect(repo.recibidos, isEmpty);

    repo.errorRecibi = 'Este envío ya está entregado.';
    await tester.tap(find.text('Recibí mi obra'));
    await asentar(tester);
    await tester.tap(find.text('Recibí mi obra').last);
    await asentar(tester);
    expect(find.text('Este envío ya está entregado.'), findsOneWidget);

    repo.errorRecibi = null;
    await tester.tap(find.text('Recibí mi obra'));
    await asentar(tester);
    await tester.tap(find.text('Recibí mi obra').last);
    await asentar(tester);
    expect(repo.recibidos, ['s1']);
    expect(find.text('¡Gracias! Confirmamos que recibiste tu obra.'), findsOneWidget);
  });
}
