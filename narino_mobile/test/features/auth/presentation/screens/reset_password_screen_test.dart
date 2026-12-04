import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/core/network/campo_invalido.dart';
import 'package:narino_cultura/features/auth/presentation/providers/auth_provider.dart';
import 'package:narino_cultura/features/auth/presentation/screens/forgot_password_screen.dart';
import 'package:narino_cultura/features/auth/presentation/screens/reset_password_screen.dart';

import '../../../../support/cobd_auth.dart';
import '../../../../support/cobd_harness.dart';

void main() {
  late CobdRepoAuth repo;

  setUpAll(() => ApiClient.instance.init());

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    repo = CobdRepoAuth();
  });

  Future<void> abrir(WidgetTester tester, {Widget? home}) async {
    cobdPantalla(tester, alto: 1600);
    await tester.pumpWidget(cobdApp(
      home ?? const ResetPasswordScreen(),
      destinos: ['/login', '/forgot-password', '/reset-password'],
      overrides: [authRepositoryProvider.overrideWithValue(repo)],
    ));
    await cobdAsentar(tester);
  }

  Finder campo(String etiqueta) => find.widgetWithText(TextFormField, etiqueta);

  Future<void> llenar(WidgetTester tester,
      {String codigo = ' abc123 ',
      String clave = 'Nueva1234',
      String? repite}) async {
    await tester.enterText(campo('Código del correo'), codigo);
    await tester.enterText(campo('Contraseña nueva'), clave);
    await tester.enterText(campo('Repite la contraseña nueva'), repite ?? clave);
    await tester.pump();
  }

  Future<void> enviar(WidgetTester tester) async {
    await tester.tap(find.text('Cambiar contraseña'));
    await cobdAsentar(tester);
  }

  testWidgets('pide el código, la clave y su repetición', (tester) async {
    await abrir(tester);
    await enviar(tester);
    expect(find.text('Escribe el código que te llegó al correo.'), findsOneWidget);
    expect(find.text('Crea una contraseña'), findsOneWidget);
    expect(find.text('Las contraseñas no coinciden'), findsNothing);
    expect(repo.restablecimientos, isEmpty);

    await llenar(tester, clave: 'corta', repite: 'otra');
    await enviar(tester);
    expect(find.text('La contraseña debe tener entre 8 y 128 caracteres.'),
        findsOneWidget);
    expect(find.text('Las contraseñas no coinciden'), findsOneWidget);
    expect(find.text('Entre 8 y 128 caracteres'), findsOneWidget);
    expect(repo.restablecimientos, isEmpty);
  });

  testWidgets('envía el código sin espacios y confirma al terminar',
      (tester) async {
    await abrir(tester);
    await llenar(tester);
    await enviar(tester);

    expect(repo.restablecimientos.single, (token: 'abc123', clave: 'Nueva1234'));
    expect(find.text('¡Contraseña actualizada!'), findsOneWidget);

    await tester.tap(find.text('Iniciar sesión'));
    await cobdAsentar(tester);
    expect(find.text('DESTINO /login'), findsOneWidget);
  });

  testWidgets('también envía con "listo" del teclado', (tester) async {
    await abrir(tester);
    await llenar(tester);
    await tester.tap(campo('Repite la contraseña nueva'));
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await cobdAsentar(tester);
    expect(repo.restablecimientos, hasLength(1));
  });

  testWidgets('"siguiente" pasa del código a la clave y a su repetición',
      (tester) async {
    await abrir(tester);
    for (final e in ['Código del correo', 'Contraseña nueva']) {
      await tester.tap(campo(e));
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pump();
    }
    final repite = tester.widget<EditableText>(find.descendant(
        of: campo('Repite la contraseña nueva'),
        matching: find.byType(EditableText)));
    expect(repite.focusNode.hasFocus, isTrue);
  });

  testWidgets('un código inválido se muestra en su campo y se borra al escribir',
      (tester) async {
    repo.error = const CampoInvalido('token', 'Token inválido o expirado.');
    await abrir(tester);
    await llenar(tester);
    await enviar(tester);
    expect(find.text('Token inválido o expirado.'), findsOneWidget);
    expect(find.text('¡Contraseña actualizada!'), findsNothing);

    await tester.enterText(campo('Código del correo'), 'nuevo');
    await tester.pump();
    expect(find.text('Token inválido o expirado.'), findsNothing);
  });

  testWidgets('la regla de clave del servidor se muestra en el campo de clave',
      (tester) async {
    repo.error = const CampoInvalido('new_password', 'Es demasiado común.');
    await abrir(tester);
    await llenar(tester);
    await enviar(tester);
    expect(find.text('Es demasiado común.'), findsOneWidget);

    await tester.enterText(campo('Contraseña nueva'), 'Otra12345');
    await tester.pump();
    expect(find.text('Es demasiado común.'), findsNothing);
  });

  testWidgets('un error general sale en un aviso', (tester) async {
    repo.error = 'Sin conexión.';
    await abrir(tester);
    await llenar(tester);
    await enviar(tester);
    expect(find.text('Sin conexión.'), findsOneWidget);
  });

  testWidgets('mientras envía bloquea el formulario', (tester) async {
    final puerta = Completer<void>();
    repo.puerta = puerta.future;
    await abrir(tester);
    await llenar(tester);
    await tester.tap(find.text('Cambiar contraseña'));
    await tester.pump();
    await tester.pump();
    expect(
        tester.widget<TextFormField>(campo('Código del correo')).enabled, isFalse);
    puerta.complete();
    await cobdAsentar(tester);
    expect(repo.restablecimientos, hasLength(1));
  });

  testWidgets('volver lleva a recuperar contraseña', (tester) async {
    await abrir(tester);
    await tester.tap(find.byTooltip('Volver'));
    await cobdAsentar(tester);
    expect(find.text('DESTINO /forgot-password'), findsOneWidget);
  });

  testWidgets('con animaciones reducidas cambia de estado sin transición',
      (tester) async {
    cobdPantalla(tester, alto: 1600);
    await tester.pumpWidget(cobdApp(
      const MediaQuery(
          data: MediaQueryData(disableAnimations: true, size: Size(390, 1600)),
          child: ResetPasswordScreen()),
      destinos: ['/login', '/forgot-password'],
      overrides: [authRepositoryProvider.overrideWithValue(repo)],
    ));
    await cobdAsentar(tester);
    await llenar(tester);
    await enviar(tester);
    expect(find.text('¡Contraseña actualizada!'), findsOneWidget);
  });

  testWidgets('"Tengo un código" en recuperar contraseña abre esta pantalla',
      (tester) async {
    await abrir(tester, home: const ForgotPasswordScreen());
    await tester.tap(find.text('Tengo un código'));
    await cobdAsentar(tester);
    expect(find.text('DESTINO /reset-password'), findsOneWidget);
  });

  testWidgets('"Tengo un código" también está tras enviar el enlace',
      (tester) async {
    await abrir(tester, home: const ForgotPasswordScreen());
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Correo electrónico'),
        'ana@correo.co');
    await tester.tap(find.text('Enviar enlace'));
    await cobdAsentar(tester);
    expect(find.text('¡Enlace enviado!'), findsOneWidget);
    await tester.tap(find.text('Tengo un código'));
    await cobdAsentar(tester);
    expect(find.text('DESTINO /reset-password'), findsOneWidget);
  });

  testWidgets('"Tengo un código" se desactiva mientras se envía el enlace',
      (tester) async {
    final puerta = Completer<void>();
    repo.puerta = puerta.future;
    await abrir(tester, home: const ForgotPasswordScreen());
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Correo electrónico'),
        'ana@correo.co');
    await tester.tap(find.text('Enviar enlace'));
    await tester.pump();
    await tester.pump();
    final boton = tester.widget<TextButton>(
        find.widgetWithText(TextButton, 'Tengo un código'));
    expect(boton.onPressed, isNull);
    puerta.complete();
    await cobdAsentar(tester);
  });

  testWidgets('si se sale de la pantalla mientras envía, la respuesta no hace nada',
      (tester) async {
    for (final error in <Object?>[
      null,
      const CampoInvalido('token', 'Inválido.'),
      'Sin conexión.'
    ]) {
      final puerta = Completer<void>();
      repo.puerta = puerta.future;
      repo.error = error;
      await abrir(tester);
      await llenar(tester);
      await tester.tap(find.text('Cambiar contraseña'));
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      puerta.complete();
      await tester.pump();
    }
    expect(tester.takeException(), isNull);
  });
}
