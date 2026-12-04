import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/features/auth/presentation/providers/auth_provider.dart';
import 'package:narino_cultura/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:narino_cultura/features/auth/presentation/screens/verify_email_pending_screen.dart';

import '../../../../support/cobd_auth.dart';
import '../../../../support/cobd_harness.dart';

void main() {
  late CobdRepoAuth repo;

  setUpAll(() => ApiClient.instance.init());

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    repo = CobdRepoAuth();
  });

  group('recuperar contraseña', () {
    Future<void> abrir(WidgetTester tester) async {
      cobdPantalla(tester, alto: 1400);
      await tester.pumpWidget(cobdApp(
        const ForgotPasswordScreen(),
        destinos: ['/login'],
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
      ));
      await cobdAsentar(tester);
    }

    final correo = find.widgetWithText(TextFormField, 'Correo electrónico');

    testWidgets('pide un correo válido antes de enviar', (tester) async {
      await abrir(tester);
      await tester.tap(find.text('Enviar enlace'));
      await cobdAsentar(tester);
      expect(find.text('Ingresa tu correo'), findsOneWidget);

      await tester.enterText(correo, 'ana@');
      await tester.tap(find.text('Enviar enlace'));
      await cobdAsentar(tester);
      expect(find.text('Revisa el formato del correo'), findsOneWidget);
      expect(repo.recuperaciones, isEmpty);
    });

    testWidgets('envía el enlace y confirma con el correo usado',
        (tester) async {
      await abrir(tester);
      await tester.enterText(correo, ' ana@correo.co ');
      await tester.tap(find.text('Enviar enlace'));
      await cobdAsentar(tester);

      expect(repo.recuperaciones, ['ana@correo.co']);
      expect(find.text('Revisa tu correo'), findsOneWidget);
      expect(find.text('¡Enlace enviado!'), findsOneWidget);
      expect(find.textContaining('ana@correo.co', findRichText: true),
          findsOneWidget);
    });

    testWidgets('también envía con "listo" del teclado', (tester) async {
      await abrir(tester);
      await tester.enterText(correo, 'ana@correo.co');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await cobdAsentar(tester);
      expect(repo.recuperaciones, hasLength(1));
    });

    testWidgets('"Usar otro correo" vuelve al formulario', (tester) async {
      await abrir(tester);
      await tester.enterText(correo, 'ana@correo.co');
      await tester.tap(find.text('Enviar enlace'));
      await cobdAsentar(tester);

      await tester.tap(find.text('Usar otro correo'));
      await cobdAsentar(tester);
      expect(find.text('¿Olvidaste tu contraseña?'), findsOneWidget);
      expect(find.text('Enviar enlace'), findsOneWidget);
    });

    testWidgets('si falla muestra el error y deja reintentar', (tester) async {
      repo.error = 'Sin conexión con el servidor.';
      await abrir(tester);
      await tester.enterText(correo, 'ana@correo.co');
      await tester.tap(find.text('Enviar enlace'));
      await cobdAsentar(tester);
      expect(find.text('Sin conexión con el servidor.'), findsOneWidget);
      expect(find.text('Enviar enlace'), findsOneWidget);
    });

    testWidgets('mientras envía bloquea el campo', (tester) async {
      final puerta = Completer<void>();
      repo.puerta = puerta.future;
      await abrir(tester);
      await tester.enterText(correo, 'ana@correo.co');
      await tester.tap(find.text('Enviar enlace'));
      await tester.pump();
      expect(tester.widget<TextFormField>(correo).enabled, isFalse);
      puerta.complete();
      await cobdAsentar(tester);
    });

    for (final falla in [false, true]) {
      testWidgets(
          'si se sale de la pantalla mientras envía${falla ? ' y falla' : ''}, '
          'no pasa nada', (tester) async {
        final puerta = Completer<void>();
        repo.puerta = puerta.future;
        if (falla) repo.error = 'Sin conexión.';
        await abrir(tester);
        await tester.enterText(correo, 'ana@correo.co');
        await tester.tap(find.text('Enviar enlace'));
        await tester.pump();

        await tester.pumpWidget(const SizedBox());
        puerta.complete();
        await cobdAsentar(tester);

        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('volver e "Ir al login" llevan al inicio de sesión',
        (tester) async {
      await abrir(tester);
      await tester.tap(find.byTooltip('Volver'));
      await cobdAsentar(tester);
      expect(find.text('DESTINO /login'), findsOneWidget);

      await abrir(tester);
      await tester.enterText(correo, 'ana@correo.co');
      await tester.tap(find.text('Enviar enlace'));
      await cobdAsentar(tester);
      await tester.tap(find.text('Volver a iniciar sesión'));
      await cobdAsentar(tester);
      expect(find.text('DESTINO /login'), findsOneWidget);
    });
  });

  group('verificación de correo pendiente', () {
    Future<void> abrir(WidgetTester tester) async {
      cobdPantalla(tester, alto: 1600);
      await tester.pumpWidget(cobdApp(
        const VerifyEmailPendingScreen(email: 'ana@correo.co'),
        destinos: ['/login'],
        overrides: [authRepositoryProvider.overrideWithValue(repo)],
      ));
      await cobdAsentar(tester);
    }

    testWidgets('explica los pasos y muestra el correo', (tester) async {
      await abrir(tester);
      expect(find.text('¡Cuenta creada!'), findsOneWidget);
      expect(find.text('ana@correo.co'), findsOneWidget);
      expect(find.text('Abre tu aplicación de correo.'), findsOneWidget);
      expect(find.text('1'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
    });

    testWidgets('reenviar llama al servidor y confirma', (tester) async {
      await abrir(tester);
      await tester.tap(find.text('¿No te llegó? Reenviar'));
      await cobdAsentar(tester);
      expect(repo.reenvios, ['ana@correo.co']);
      expect(find.textContaining('Correo reenviado'), findsOneWidget);
      expect(find.text('¿No te llegó? Reenviar'), findsNothing);
    });

    testWidgets('si no se puede reenviar lo avisa', (tester) async {
      repo.error = 'El reenvío todavía no está disponible.';
      await abrir(tester);
      await tester.tap(find.text('¿No te llegó? Reenviar'));
      await cobdAsentar(tester);
      expect(
          find.textContaining('no podemos reenviar el correo'), findsOneWidget);
    });

    testWidgets('un segundo toque mientras reenvía se ignora', (tester) async {
      final puerta = Completer<void>();
      repo.puerta = puerta.future;
      await abrir(tester);
      await tester.tap(find.text('¿No te llegó? Reenviar'));
      await tester.pump();
      // El botón queda deshabilitado con el indicador de progreso.
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.text('¿No te llegó? Reenviar'),
          warnIfMissed: false);
      puerta.complete();
      await cobdAsentar(tester);
      expect(repo.reenvios, hasLength(1));
    });

    testWidgets('dos toques en el mismo cuadro mandan un solo correo',
        (tester) async {
      final puerta = Completer<void>();
      repo.puerta = puerta.future;
      await abrir(tester);

      await tester.tap(find.text('¿No te llegó? Reenviar'));
      await tester.tap(find.text('¿No te llegó? Reenviar'));
      puerta.complete();
      await cobdAsentar(tester);

      expect(repo.reenvios, hasLength(1));
    });

    testWidgets('"Ir a iniciar sesión" lleva al login', (tester) async {
      await abrir(tester);
      await tester.tap(find.text('Ir a iniciar sesión'));
      await cobdAsentar(tester);
      expect(find.text('DESTINO /login'), findsOneWidget);
    });
  });
}
