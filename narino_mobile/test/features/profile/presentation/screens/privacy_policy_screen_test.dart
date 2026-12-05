import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:narino_cultura/features/profile/presentation/screens/privacy_policy_screen.dart';
import 'package:narino_cultura/features/profile/presentation/screens/privacy_policy_screen/politica_contacto.dart';

import '../../../../support/pantalla_movil.dart';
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
    // Construida al correr la prueba, no como constante: así el constructor se ejecuta siempre (con `const` lo evalúa
    // el compilador, y la suite completa a veces no lo registra en la cobertura)
    await pumpProfileRouted(tester, PrivacyPolicyScreen(key: UniqueKey()),
        size: const Size(800, 9000));
    await tester.pumpAndSettle();
  }

  testWidgets('muestra el encabezado y lo esencial', (tester) async {
    await abrir(tester);

    expect(find.text('Privacidad'), findsOneWidget);
    expect(find.text('Política de Privacidad'), findsOneWidget);
    expect(find.text('Lo esencial'), findsOneWidget);
    expect(find.textContaining('NO vende ni alquila datos personales'),
        findsOneWidget);
    expect(find.textContaining('NO almacena datos de tarjetas'),
        findsOneWidget);
    expect(find.text('El ejercicio de tus derechos no tiene ningún costo.'),
        findsOneWidget);
    expect(
        find.text('Puedes eliminar tu cuenta desde la app o la web (ver '
            'sección 10).'),
        findsOneWidget);
  });

  testWidgets('muestra la versión 1.7 con su fecha, sin rastro de las anteriores',
      (tester) async {
    await abrir(tester);

    expect(find.textContaining('Versión 1.7 · 4 de diciembre de 2026'),
        findsOneWidget);
    expect(
        find.textContaining('Versión 1.7 · San Juan de Pasto'), findsOneWidget);
    for (final vieja in ['Versión 1.1', 'Versión 1.2', 'Versión 1.3', 'Versión 1.4', 'Versión 1.5', 'Versión 1.6']) {
      expect(find.textContaining(vieja), findsNothing);
    }
  });

  testWidgets('explica los datos de pago de los artistas, igual que la web', (tester) async {
    await abrir(tester);
    // Las secciones empiezan cerradas: se abren las que hablan de los datos de pago
    for (final seccion in [
      'Datos Recolectados y Finalidades',
      'Tiempo de Conservación',
      'Transferencia a Terceros',
      'Eliminación de la Cuenta',
    ]) {
      await tester.tap(find.text(seccion));
      await tester.pumpAndSettle();
    }

    for (final texto in [
      'Datos de pago (artistas): el titular',
      'Liquidaciones (artistas)',
      'Tus datos de pago se conservan mientras tengas la cuenta',
      'Entidad financiera de la transferencia',
      'Tus datos de pago (titular, documento',
      'Las liquidaciones de tus ventas, hasta 10 años junto con las órdenes, solo con tu nombre artístico y sin',
    ]) {
      expect(find.textContaining(texto), findsOneWidget, reason: texto);
    }
  });

  testWidgets('#512: dice qué contacto y qué redes se muestran en público, con el texto de la web',
      (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Datos Recolectados y Finalidades'));
    await tester.pumpAndSettle();
    // El mismo texto que privacy-policy-content.ts de la web
    final web = File('../Front/Narino_Front/src/pages/privacy/privacy-policy-content.ts').readAsStringSync();
    for (final inicio in ['Contacto y redes (opcional)', 'Teléfono (opcional)']) {
      final texto = RegExp("'(${RegExp.escape(inicio)}[^']*)'").firstMatch(web)![1]!;
      expect(find.text(texto), findsOneWidget, reason: inicio);
    }
  });

  testWidgets('V-0037 (G): lo nuevo de la 1.7, con el texto de la web', (tester) async {
    await abrir(tester);
    for (final seccion in [
      'Autorización para el Tratamiento',
      'Datos Recolectados y Finalidades',
      'Tiempo de Conservación',
      'Transferencia a Terceros',
      'Eliminación de la Cuenta',
    ]) {
      await tester.tap(find.text(seccion));
      await tester.pumpAndSettle();
    }
    final web = File('../Front/Narino_Front/src/pages/privacy/privacy-policy-content.ts').readAsStringSync();
    for (final inicio in [
      'El consentimiento expreso se recoge',
      'Si publicamos una versión nueva',
      'Compradores: «Mis direcciones»',
      'Artistas: «Envíos»',
      'Envío de una orden:',
      'Quién ve tu dirección de entrega:',
      'Reclamos: si usas',
      'Devoluciones: en un retracto',
      'La copia de la dirección, el envío',
      '«Mis direcciones» y tus «Envíos» se borran',
      'Transportadoras (Servientrega',
      'Comprador que presenta una queja',
      '«Mis direcciones» y tus «Envíos».',
      'Puedes eliminar tu cuenta aunque tengas obras vendidas.',
    ]) {
      final texto = RegExp("'(${RegExp.escape(inicio)}[^']*)'").firstMatch(web)![1]!;
      expect(find.text(texto), findsOneWidget, reason: inicio);
    }
    expect(find.text('Datos de Entrega'), findsOneWidget);
    // §9: a quien presenta una queja solo se le da la identificación que exige la ley, nunca la dirección
    expect(find.textContaining('el nombre o la razón social, el documento y un dato de contacto. Nunca su dirección'),
        findsOneWidget);
  });

  test('#520: no expone detalles técnicos de la configuración (algoritmos, framework, protocolos ni cifras de límites)',
      () {
    const carpeta = 'lib/features/profile/presentation/screens';
    final fuentes = [
      File('$carpeta/privacy_policy_screen.dart'),
      ...Directory('$carpeta/privacy_policy_screen').listSync().whereType<File>(),
    ];
    final texto = fuentes.map((f) => f.readAsStringSync()).join('\n');
    for (final termino in ['JWT', 'HS256', 'Argon2', 'ORM', 'Django', 'SMTP', 'HTTPS', 'TLS', 'SQL']) {
      expect(RegExp('\\b$termino\\b').hasMatch(texto), isFalse, reason: termino);
    }
    expect(RegExp('intentos por (minuto|hora)|solicitudes por hora|el acceso dura').hasMatch(texto), isFalse);
    expect(texto, contains('Tu contraseña se guarda protegida de forma irreversible'));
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
    expect(find.text('Chat de soporte'), findsNothing);
    expect(find.text('Eliminar tu cuenta'), findsOneWidget);
    expect(find.text('Formulario web'), findsNothing);
  });

  testWidgets('las demás secciones se despliegan al tocarlas',
      (tester) async {
    await abrir(tester);
    expect(find.textContaining('Ley 1581 de 2012 — Ley Estatutaria'),
        findsNothing);

    const secciones = {
      'Responsable del Tratamiento': 'Calle 11 # 6-08',
      'Marco Legal Aplicable': 'Ley 1581 de 2012 — Ley Estatutaria',
      'Autorización para el Tratamiento': 'casilla obligatoria',
      'Datos Recolectados y Finalidades': 'Datos de Navegación',
      'Tiempo de Conservación': 'Datos de cuenta activa',
      'Medidas de Seguridad': 'nadie, ni siquiera el equipo de la Plataforma',
      'Transferencia a Terceros': 'Google Gemini',
      'Eliminación de la Cuenta': 'Zona de peligro',
      'Contacto': 'Correo de privacidad',
    };
    final lista = find.byType(Scrollable).first;
    for (final e in secciones.entries) {
      // La lista se construye a medida: con las secciones anteriores abiertas, se baja hasta cada una
      await tester.scrollUntilVisible(find.text(e.key), 200, scrollable: lista);
      await tester.pumpAndSettle();
      await tester.tap(find.text(e.key));
      await tester.pumpAndSettle();
      for (var i = 0; i < 40 && find.textContaining(e.value).evaluate().isEmpty; i++) {
        await tester.drag(lista, const Offset(0, -200));
        await tester.pump();
      }
      expect(find.textContaining(e.value), findsWidgets, reason: e.key);
    }
    // El correo aparece en el responsable (sección 1) y en el contacto (11).
    expect(find.text(kCorreoPrivacidad), findsNWidgets(2));
  });

  testWidgets('la conservación da plazos: 10 años las órdenes y 1 año los registros',
      (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Tiempo de Conservación'));
    await tester.pumpAndSettle();

    expect(find.textContaining('se conservan hasta 10 años, como soporte contable y comercial (art. 60 del Código de Comercio'),
        findsOneWidget);
    expect(find.textContaining('Ley 1480 de 2011'), findsWidgets);
    expect(find.textContaining('Si eres artista y eliminas tu cuenta, tus ventas'),
        findsOneWidget);
    expect(find.textContaining('se conserva 1 año; si eliminas tu cuenta'),
        findsOneWidget);
    expect(find.textContaining('envíos de notificaciones se conserva 1 año'),
        findsOneWidget);
    expect(find.textContaining('NO se borran'), findsNothing);
    expect(find.textContaining('desactivaremos'), findsNothing);
  });

  testWidgets('terceros: Groq, Gemini, Cloudinary, Wompi y Resend',
      (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Transferencia a Terceros'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Groq y Google Gemini'), findsOneWidget);
    expect(find.textContaining('Cloudinary'), findsOneWidget);
    expect(find.textContaining('Mapa de eventos en la app (OpenStreetMap)'),
        findsOneWidget);
    expect(find.textContaining('en su modo de privacidad mejorada'), findsOneWidget);
    expect(find.textContaining('Tipografía de la app (Google Fonts)'),
        findsOneWidget);
    expect(find.textContaining('afiches de eventos'), findsOneWidget);
    expect(find.textContaining('Resend'), findsOneWidget);
    expect(find.textContaining('Pasarela de pagos (Wompi)'), findsOneWidget);
    expect(find.textContaining('capa gratuita de Gemini API'), findsOneWidget);
    expect(find.textContaining('si los escribes en el texto'), findsOneWidget);
  });

  testWidgets('datos recolectados: IP en el registro de seguridad y Wompi',
      (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Datos Recolectados y Finalidades'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Dirección IP: en un registro de seguridad'),
        findsOneWidget);
    expect(
        find.textContaining('NO almacena número de tarjeta'), findsOneWidget);
    expect(find.textContaining('respuesta completa que Wompi envía'),
        findsOneWidget);
    expect(find.textContaining('Perfil musical (músicos)'), findsOneWidget);
  });

  testWidgets(
      'la sección 10 explica cómo eliminar la cuenta dentro y fuera '
      'de la app', (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Eliminación de la Cuenta'));
    await tester.pumpAndSettle();

    expect(find.text('App: Perfil → Configuración → Eliminar cuenta.'),
        findsOneWidget);
    expect(find.text('Web: Perfil → Zona de peligro → Eliminar mi cuenta.'),
        findsOneWidget);
    expect(find.textContaining('Puedes eliminar tu cuenta aunque tengas obras vendidas'),
        findsOneWidget);
    expect(find.textContaining('desactivaremos'), findsNothing);
    expect(find.textContaining('La eliminación se rechaza mientras tengas ventas o compras sin entregar'),
        findsOneWidget);
    expect(find.text('Si no puedes entrar a tu cuenta'), findsOneWidget);
    expect(
        find.textContaining('$kCorreoPrivacidad, desde el correo con el '
            'que te registraste'),
        findsOneWidget);
    expect(find.textContaining('15 días hábiles'), findsWidgets);
  });

  testWidgets('la sección 10 lista todo lo que se borra y lo que se conserva',
      (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Eliminación de la Cuenta'));
    await tester.pumpAndSettle();

    for (final texto in [
      'Los eventos que organizaste',
      'Tus pujas en subastas de otras personas',
      'Tu perfil de músico',
      'Tus favoritos, tu carrito y tus notificaciones',
      'también se borran del almacenamiento de archivos',
      'Los eventos que organizaste, con su afiche',
      'registro técnico de envíos de notificaciones, sin tu correo ni tu nombre, hasta cumplir 1 año',
      'La respuesta de Wompi de cada pago (incluido tu correo)',
    ]) {
      expect(find.textContaining(texto), findsOneWidget, reason: texto);
    }
  });

  testWidgets('a 360x640 se despliegan todas las secciones sin desbordes',
      (tester) async {
    await pumpProfileRouted(tester, const PrivacyPolicyScreen());
    pantallaPequena(tester);
    await tester.pumpAndSettle();

    const titulos = [
      'Responsable del Tratamiento',
      'Marco Legal Aplicable',
      'Autorización para el Tratamiento',
      'Datos Recolectados y Finalidades',
      'Tiempo de Conservación',
      'Medidas de Seguridad',
      'Transferencia a Terceros',
      'Eliminación de la Cuenta',
      'Contacto',
    ];
    for (final titulo in titulos) {
      await tester.scrollUntilVisible(find.text(titulo), 300,
          scrollable: find.byType(Scrollable).first);
      await tester.ensureVisible(find.text(titulo));
      await tester.pumpAndSettle();
      await tester.tap(find.text(titulo));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: titulo);
    }
    await tester.scrollUntilVisible(
        find.textContaining('Versión 1.7 · San'), 300,
        scrollable: find.byType(Scrollable).first);
    expect(tester.takeException(), isNull);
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

  group('canal "Eliminar tu cuenta"', () {
    tearDown(() => FlutterSecureStorage.setMockInitialValues({}));

    testWidgets('con sesión lleva a /profile/delete-account', (tester) async {
      FlutterSecureStorage.setMockInitialValues({'jwt_access_token': 'tok'});
      await abrir(tester);

      await tester.tap(find.text('Eliminar tu cuenta'));
      await tester.pumpAndSettle();

      expect(find.text('RUTA /profile/delete-account'), findsOneWidget);
    });

    testWidgets('sin sesión avisa que hay que iniciarla y lleva a /login',
        (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      await abrir(tester);

      await tester.tap(find.text('Eliminar tu cuenta'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Inicia sesión para eliminar tu cuenta'),
          findsOneWidget);
      expect(find.text('RUTA /login'), findsOneWidget);
    });
  });
}
