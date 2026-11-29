import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:narino_cultura/features/profile/presentation/screens/privacy_policy_screen.dart';
import 'package:narino_cultura/features/profile/presentation/screens/privacy_policy_screen/politica_contacto.dart';

import '../../../../support/profile_pump.dart';

const _canalUrl = MethodChannel('plugins.flutter.io/url_launcher');

void main() {
  late List<MethodCall> lanzados;
  late String? portapapeles;

  void simularUrlLauncher(Future<Object?> Function(MethodCall) respuesta) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_canalUrl, (call) {
      lanzados.add(call);
      return respuesta(call);
    });
  }

  setUp(() {
    lanzados = [];
    portapapeles = null;
    simularUrlLauncher((_) async => true);
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        portapapeles = (call.arguments as Map)['text'] as String?;
      }
      return null;
    });
  });

  tearDown(() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(_canalUrl, null);
    messenger.setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<void> abrir(WidgetTester tester) async {
    await pumpProfileRouted(tester, const PrivacyPolicyScreen(),
        size: const Size(800, 6000));
    await tester.pumpAndSettle();
  }

  testWidgets('muestra el encabezado y lo esencial', (tester) async {
    await abrir(tester);

    expect(find.text('Privacidad'), findsOneWidget);
    expect(find.text('Política de Privacidad'), findsOneWidget);
    expect(find.text('Lo esencial'), findsOneWidget);
    expect(
        find.textContaining('NO vende, alquila ni comparte'), findsOneWidget);
    expect(find.textContaining('NO almacena datos de tarjetas'),
        findsOneWidget);
    expect(find.text('El ejercicio de tus derechos no tiene ningún costo.'),
        findsOneWidget);
    expect(find.textContaining('Versión 1.1 · San Juan de Pasto'),
        findsOneWidget);
  });

  testWidgets('derechos y canales vienen abiertos', (tester) async {
    await abrir(tester);

    expect(find.text('Derechos del Titular'), findsOneWidget);
    for (final d in [
      'Conocer',
      'Actualizar',
      'Rectificar',
      'Suprimir',
      'Revocar',
      'Acceder',
      'Presentar quejas'
    ]) {
      expect(find.textContaining('$d. ', findRichText: true), findsOneWidget,
          reason: d);
    }
    expect(find.textContaining('10 días hábiles para consultas'),
        findsOneWidget);
    expect(find.text('Canales para Ejercer tus Derechos'), findsOneWidget);
    expect(find.text('Chat de soporte'), findsOneWidget);
    expect(find.text('Formulario web'), findsOneWidget);
  });

  testWidgets('las demás secciones se despliegan al tocarlas',
      (tester) async {
    await abrir(tester);
    expect(find.textContaining('Ley 1581 de 2012 — Ley Estatutaria'),
        findsNothing);

    const secciones = {
      'Responsable del Tratamiento': 'Calle 11 # 6-08',
      'Marco Legal Aplicable': 'Ley 1581 de 2012 — Ley Estatutaria',
      'Autorización para el Tratamiento': 'checkbox obligatorio',
      'Datos Recolectados y Finalidades': 'Datos de Navegación',
      'Tiempo de Conservación': 'Datos de cuenta activa',
      'Medidas de Seguridad': 'Argon2',
      'Transferencia a Terceros': 'Google Gemini',
    };
    for (final e in secciones.entries) {
      await tester.tap(find.text(e.key));
      await tester.pumpAndSettle();
      expect(find.textContaining(e.value), findsWidgets, reason: e.key);
    }
    expect(find.text(kCorreoPrivacidad), findsOneWidget);
  });

  group('escribirAPrivacidad', () {
    testWidgets('el botón abre el correo con la plantilla ARCO',
        (tester) async {
      await abrir(tester);

      await tester.tap(find.text('Ejercer mis derechos'));
      await tester.pumpAndSettle();

      final url = lanzados.single.arguments['url'] as String;
      final uri = Uri.parse(url);
      expect(uri.scheme, 'mailto');
      expect(uri.path, kCorreoPrivacidad);
      expect(uri.queryParameters['subject'], contains('ARCO'));
      expect(uri.queryParameters['body'], contains('Correo registrado'));
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('tocar el canal de correo hace lo mismo', (tester) async {
      await abrir(tester);

      await tester.tap(find.text('Correo electrónico'));
      await tester.pumpAndSettle();

      expect(lanzados, hasLength(1));
    });

    testWidgets('sin app de correo copia la dirección y avisa',
        (tester) async {
      simularUrlLauncher((_) async => false);
      await abrir(tester);

      await tester.tap(find.text('Ejercer mis derechos'));
      await tester.pumpAndSettle();

      expect(portapapeles, kCorreoPrivacidad);
      expect(find.textContaining('No encontramos una app de correo'),
          findsOneWidget);
    });

    testWidgets('si se sale mientras copia la dirección, no avisa',
        (tester) async {
      final copia = Completer<void>();
      simularUrlLauncher((_) async => false);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') await copia.future;
        return null;
      });
      final router = await pumpProfileRouted(
        tester,
        const Scaffold(body: Text('INICIO')),
        extraRoutes: [
          GoRoute(path: '/p', builder: (_, __) => const PrivacyPolicyScreen())
        ],
        size: const Size(800, 6000),
      );
      router.push('/p');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ejercer mis derechos'));
      await tester.pump();

      router.pop();
      await tester.pumpAndSettle();
      copia.complete();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.textContaining('Copiamos la dirección'), findsNothing);
    });

    testWidgets('si el sistema falla también copia la dirección',
        (tester) async {
      simularUrlLauncher((_) async => throw PlatformException(code: 'x'));
      await abrir(tester);

      await tester.tap(find.text('Ejercer mis derechos'));
      await tester.pumpAndSettle();

      expect(portapapeles, kCorreoPrivacidad);
      expect(find.textContaining('Copiamos la dirección'), findsOneWidget);
    });
  });

  testWidgets('el chat de soporte lleva a /chatbot', (tester) async {
    await abrir(tester);

    await tester.tap(find.text('Chat de soporte'));
    await tester.pumpAndSettle();

    expect(find.text('RUTA /chatbot'), findsOneWidget);
  });
}
