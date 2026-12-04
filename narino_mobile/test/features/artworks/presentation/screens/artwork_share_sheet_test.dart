import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/artwork_share_sheet.dart';

import '../../../../support/covb_app.dart';
import '../../../../support/test_helpers.dart';

const _urlLauncher = MethodChannel('plugins.flutter.io/url_launcher');
const _share = MethodChannel('dev.fluttercommunity.plus/share');

void main() {
  final lanzadas = <String>[];
  final compartidos = <Map<dynamic, dynamic>>[];
  String? portapapeles;
  Completer<void>? esperaPortapapeles;

  /// Qué URLs puede abrir el "sistema": por defecto todas.
  late bool Function(String url) puedeAbrir;

  setUp(() {
    lanzadas.clear();
    compartidos.clear();
    portapapeles = null;
    esperaPortapapeles = null;
    puedeAbrir = (_) => true;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_urlLauncher, (call) async {
      if (call.method == 'launch') {
        final url = (call.arguments as Map)['url'] as String;
        lanzadas.add(url);
        return puedeAbrir(url);
      }
      return true;
    });
    messenger.setMockMethodCallHandler(_share, (call) async {
      compartidos.add(call.arguments as Map);
      return null;
    });
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        portapapeles = (call.arguments as Map)['text'] as String?;
        await esperaPortapapeles?.future;
      }
      return null;
    });
  });

  tearDown(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_urlLauncher, null);
    messenger.setMockMethodCallHandler(_share, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<void> abrir(WidgetTester tester) async {
    await tester.pumpWidget(covbApp(
      Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => mostrarCompartirObra(context,
                testArtwork(id: '42', titulo: 'Máscara', artistaNombre: 'Ana')),
            child: const Text('compartir'),
          ),
        ),
      ),
    ));
    await tester.tap(find.text('compartir'));
    await tester.pumpAndSettle();
  }

  testWidgets('ofrece las cuatro vías y copiar enlace', (tester) async {
    await abrir(tester);
    expect(find.text('Compartir obra'), findsOneWidget);
    for (final t in [
      'WhatsApp',
      'Facebook',
      'X / Twitter',
      'Más',
      'Copiar enlace'
    ]) {
      expect(find.text(t), findsOneWidget);
    }
  });

  testWidgets('WhatsApp abre el esquema de la app con el texto',
      (tester) async {
    await abrir(tester);
    await tester.tap(find.text('WhatsApp'));
    await tester.pumpAndSettle();
    expect(lanzadas, hasLength(1));
    expect(lanzadas.single, startsWith('whatsapp://send?text='));
    expect(Uri.decodeComponent(lanzadas.single),
        contains('https://narinocultura-production.up.railway.app/compartir/obras/42/'));
    expect(find.text('Compartir obra'), findsNothing, reason: 'cierra la hoja');
  });

  testWidgets('WhatsApp sin la app cae a wa.me', (tester) async {
    puedeAbrir = (u) => u.startsWith('https://wa.me/');
    await abrir(tester);
    await tester.tap(find.text('WhatsApp'));
    await tester.pumpAndSettle();
    expect(lanzadas.map((u) => u.split('?').first),
        ['whatsapp://send', 'https://wa.me/']);
    expect(compartidos, isEmpty);
  });

  testWidgets('WhatsApp sin nada que lo abra usa el menú del sistema',
      (tester) async {
    puedeAbrir = (_) => false;
    await abrir(tester);
    await tester.tap(find.text('WhatsApp'));
    await tester.pumpAndSettle();
    expect(lanzadas, hasLength(2));
    expect(compartidos.single['text'], contains('Máscara'));
  });

  testWidgets('Facebook abre el compartidor con la URL codificada',
      (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Facebook'));
    await tester.pumpAndSettle();
    expect(lanzadas.single,
        'https://www.facebook.com/sharer/sharer.php?u=${Uri.encodeComponent('https://narinocultura-production.up.railway.app/compartir/obras/42/')}');
  });

  testWidgets('Facebook sin navegador comparte la URL por el sistema',
      (tester) async {
    puedeAbrir = (_) => false;
    await abrir(tester);
    await tester.tap(find.text('Facebook'));
    await tester.pumpAndSettle();
    expect(compartidos.single['text'], 'https://narinocultura-production.up.railway.app/compartir/obras/42/');
  });

  testWidgets('X abre la intención de tuit', (tester) async {
    await abrir(tester);
    await tester.tap(find.text('X / Twitter'));
    await tester.pumpAndSettle();
    expect(
        lanzadas.single, startsWith('https://twitter.com/intent/tweet?text='));
  });

  testWidgets('X sin navegador comparte texto y URL', (tester) async {
    puedeAbrir = (_) => false;
    await abrir(tester);
    await tester.tap(find.text('X / Twitter'));
    await tester.pumpAndSettle();
    expect(compartidos.single['text'],
        endsWith('\nhttps://narinocultura-production.up.railway.app/compartir/obras/42/'));
  });

  testWidgets('Más usa el menú del sistema', (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Más'));
    await tester.pumpAndSettle();
    expect(compartidos.single['text'], contains('Máscara — por Ana'));
    expect(lanzadas, isEmpty);
  });

  testWidgets('si se cierra la hoja mientras copia, no avisa', (tester) async {
    esperaPortapapeles = Completer<void>();
    await abrir(tester);
    await tester.tap(find.text('Copiar enlace'));
    await tester.pump();

    Navigator.of(tester.element(find.text('Compartir obra'))).pop();
    await tester.pumpAndSettle();
    esperaPortapapeles!.complete();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('Enlace copiado al portapapeles'), findsNothing);
  });

  testWidgets('Copiar enlace guarda la URL y avisa', (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Copiar enlace'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(portapapeles, 'https://narinocultura-production.up.railway.app/compartir/obras/42/');
    expect(find.text('Enlace copiado al portapapeles'), findsOneWidget);
    expect(find.text('Compartir obra'), findsNothing);
  });
}
