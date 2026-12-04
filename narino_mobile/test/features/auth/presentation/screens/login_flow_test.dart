import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/core/providers/theme_provider.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/features/auth/domain/user_model.dart';
import 'package:narino_cultura/features/auth/domain/email_no_verificado.dart';
import 'package:narino_cultura/features/auth/presentation/providers/auth_provider.dart';
import 'package:narino_cultura/features/auth/presentation/screens/login_screen.dart';
import 'package:narino_cultura/features/pilot/presentation/providers/pilot_provider.dart';

import '../../../../support/cobd_auth.dart';
import '../../../../support/cobd_harness.dart';
import '../../../../support/pilot_falso.dart';

void main() {
  late CobdRepoAuth repo;

  setUpAll(() => ApiClient.instance.init());

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    repo = CobdRepoAuth();
  });

  Future<void> abrir(WidgetTester tester, {String? destino, PilotServiceFalso? piloto}) async {
    cobdPantalla(tester, alto: 1400);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(cobdApp(
      LoginScreen(destino: destino),
      destinos: ['/home', '/artistic-profile', '/register', '/forgot-password', '/events/5'],
      overrides: [
        authRepositoryProvider.overrideWithValue(repo),
        if (piloto != null) pilotServiceProvider.overrideWithValue(piloto),
      ],
    ));
    await cobdAsentar(tester);
  }

  Future<void> escribir(
      WidgetTester tester, String correo, String clave) async {
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Correo electrónico'), correo);
    await tester.enterText(
        find.widgetWithText(TextFormField, 'Contraseña'), clave);
  }

  testWidgets('vacío pide correo y contraseña sin llamar al servidor',
      (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Iniciar sesión').last);
    await cobdAsentar(tester);

    expect(find.text('Ingresa tu correo'), findsOneWidget);
    expect(find.text('Ingresa tu contraseña'), findsOneWidget);
    expect(repo.ingresos, isEmpty);
  });

  testWidgets('un correo mal escrito se rechaza', (tester) async {
    await abrir(tester);
    await escribir(tester, 'ana@', 'Clave123');
    await tester.tap(find.text('Iniciar sesión').last);
    await cobdAsentar(tester);
    expect(find.text('Revisa el formato del correo'), findsOneWidget);
    expect(repo.ingresos, isEmpty);
  });

  testWidgets('un comprador entra y va al inicio', (tester) async {
    await abrir(tester);
    await escribir(tester, '  ana@correo.co ', 'Clave123');
    await tester.tap(find.text('Iniciar sesión').last);
    await cobdAsentar(tester);

    expect(
        repo.ingresos.single, (email: 'ana@correo.co', password: 'Clave123'));
    expect(find.text('DESTINO /home'), findsOneWidget);
  });

  testWidgets('un artista entra y va a completar su perfil artístico',
      (tester) async {
    repo.usuario = const UserModel(
        id: '1', email: 'a@a.co', nombre: 'Ana', rol: 'ARTISTA');
    await abrir(tester);
    await escribir(tester, 'a@a.co', 'Clave123');
    await tester.tap(find.text('Iniciar sesión').last);
    await cobdAsentar(tester);
    expect(find.text('DESTINO /artistic-profile'), findsOneWidget);
  });

  // Visto en el celular: el App Link del retorno de un pago, abierto sin sesión, llevaba al login y de ahí al inicio
  testWidgets('quien llegó al login desde un enlace vuelve a él al entrar, aunque sea artista', (tester) async {
    repo.usuario = const UserModel(id: '1', email: 'a@a.co', nombre: 'Ana', rol: 'ARTISTA');
    await abrir(tester, destino: '/events/5');
    await escribir(tester, 'a@a.co', 'Clave123');
    await tester.tap(find.text('Iniciar sesión').last);
    await cobdAsentar(tester);
    expect(find.text('DESTINO /events/5'), findsOneWidget);
  });

  testWidgets('enviar con "listo" del teclado también inicia sesión',
      (tester) async {
    await abrir(tester);
    await escribir(tester, 'a@a.co', 'Clave123');
    await tester.tap(find.widgetWithText(TextFormField, 'Contraseña'));
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await cobdAsentar(tester);
    expect(repo.ingresos, hasLength(1));
  });

  testWidgets('"siguiente" en el correo pasa el foco a la contraseña',
      (tester) async {
    await abrir(tester);
    await tester.tap(find.widgetWithText(TextFormField, 'Correo electrónico'));
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    final campo = tester.widget<EditableText>(find.descendant(
        of: find.widgetWithText(TextFormField, 'Contraseña'),
        matching: find.byType(EditableText)));
    expect(campo.focusNode.hasFocus, isTrue);
  });

  testWidgets('un error del servidor se muestra y desaparece al escribir',
      (tester) async {
    repo.error = const FormatException('Correo o contraseña incorrectos.');
    await abrir(tester);
    await escribir(tester, 'a@a.co', 'mala');
    await tester.tap(find.text('Iniciar sesión').last);
    await cobdAsentar(tester);
    expect(find.text('Correo o contraseña incorrectos.'), findsOneWidget);

    await tester.enterText(
        find.widgetWithText(TextFormField, 'Correo electrónico'), 'otra@a.co');
    await tester.pump();
    expect(find.text('Correo o contraseña incorrectos.'), findsNothing);

    await tester.enterText(
        find.widgetWithText(TextFormField, 'Contraseña'), 'x');
    await tester.pump();
  });

  testWidgets('mientras entra, los campos y enlaces se deshabilitan',
      (tester) async {
    final puerta = Completer<void>();
    repo.puerta = puerta.future;
    await abrir(tester);
    await escribir(tester, 'a@a.co', 'Clave123');
    await tester.tap(find.text('Iniciar sesión').last);
    await tester.pump();
    await tester.pump();

    final correo = tester.widget<TextField>(find.descendant(
        of: find.widgetWithText(TextFormField, 'Correo electrónico'),
        matching: find.byType(TextField)));
    expect(correo.enabled, isFalse);
    expect(
        tester
            .widget<TextButton>(
                find.widgetWithText(TextButton, '¿Olvidaste tu contraseña?'))
            .onPressed,
        isNull);

    puerta.complete();
    await cobdAsentar(tester);
  });

  testWidgets('los enlaces llevan a registrarse y a recuperar la contraseña',
      (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Regístrate'));
    await cobdAsentar(tester);
    expect(find.text('DESTINO /register'), findsOneWidget);

    await abrir(tester);
    await tester.tap(find.text('¿Olvidaste tu contraseña?'));
    await cobdAsentar(tester);
    expect(find.text('DESTINO /forgot-password'), findsOneWidget);
  });

  testWidgets('el ojo muestra y oculta la contraseña', (tester) async {
    await abrir(tester);
    TextField clave() => tester.widget<TextField>(find.descendant(
        of: find.widgetWithText(TextFormField, 'Contraseña'),
        matching: find.byType(TextField)));
    expect(clave().obscureText, isTrue);
    await tester.tap(find.byTooltip('Mostrar contraseña'));
    await tester.pump();
    expect(clave().obscureText, isFalse);
    await tester.tap(find.byTooltip('Ocultar contraseña'));
    await tester.pump();
    expect(clave().obscureText, isTrue);
  });

  testWidgets('el botón de tema alterna claro y oscuro y lo guarda',
      (tester) async {
    cobdPantalla(tester, alto: 1400);
    await tester.pumpWidget(cobdApp(
      const LoginScreen(),
      tema: AppTheme.dark,
      overrides: [authRepositoryProvider.overrideWithValue(repo)],
    ));
    await cobdAsentar(tester);
    final c =
        ProviderScope.containerOf(tester.element(find.byType(LoginScreen)));
    expect(c.read(themeModeProvider), ThemeMode.system);

    await tester.tap(find.byTooltip('Cambiar a modo claro'));
    await cobdAsentar(tester);
    expect(c.read(themeModeProvider), ThemeMode.light);
    expect(await const FlutterSecureStorage().read(key: 'app_theme_mode'),
        'light');
  });

  testWidgets('con correo sin verificar ofrece reenviar la verificación',
      (tester) async {
    repo.error = const EmailNoVerificado('Primero confirma tu correo.');
    await abrir(tester);
    await escribir(tester, 'ana@correo.co', 'Clave123');
    await tester.tap(find.text('Iniciar sesión').last);
    await cobdAsentar(tester);
    expect(find.text('Primero confirma tu correo.'), findsOneWidget);

    repo.error = null;
    await tester.tap(find.text('Reenviar verificación'));
    await cobdAsentar(tester);
    expect(repo.reenvios, ['ana@correo.co']);
    expect(find.text('Te reenviamos el correo de verificación.'),
        findsOneWidget);
  });

  testWidgets('si el reenvío falla se muestra el motivo', (tester) async {
    repo.error = const EmailNoVerificado('Primero confirma tu correo.');
    await abrir(tester);
    await escribir(tester, 'ana@correo.co', 'Clave123');
    await tester.tap(find.text('Iniciar sesión').last);
    await cobdAsentar(tester);

    repo.error = 'Sin conexión.';
    await tester.tap(find.text('Reenviar verificación'));
    await cobdAsentar(tester);
    expect(find.text('Sin conexión.'), findsOneWidget);
  });

  testWidgets('un error común no ofrece reenviar la verificación',
      (tester) async {
    repo.error = const FormatException('Correo o contraseña incorrectos.');
    await abrir(tester);
    await escribir(tester, 'ana@correo.co', 'Clave123');
    await tester.tap(find.text('Iniciar sesión').last);
    await cobdAsentar(tester);
    expect(find.text('Correo o contraseña incorrectos.'), findsOneWidget);
    expect(find.text('Reenviar verificación'), findsNothing);
  });

  group('prueba piloto', () {
    testWidgets('«Vengo a la prueba piloto» pide el código y, ya dentro, el botón se va', (tester) async {
      final piloto = PilotServiceFalso();
      await abrir(tester, piloto: piloto);
      await tester.tap(find.text('Vengo a la prueba piloto'));
      await cobdAsentar(tester);
      await tester.enterText(find.widgetWithText(TextField, 'Código de la prueba'), 'abc234');
      await tester.tap(find.text('Entrar'));
      await cobdAsentar(tester);
      expect(piloto.llamadas, ['ver ABC234']);
      expect(find.text('Vengo a la prueba piloto'), findsNothing);
    });

    testWidgets('mientras entra no se puede abrir', (tester) async {
      final puerta = Completer<void>();
      repo.puerta = puerta.future;
      await abrir(tester);
      await escribir(tester, 'a@a.co', 'Clave123');
      await tester.tap(find.text('Iniciar sesión').last);
      await tester.pump();
      await tester.pump();
      expect(tester.widget<TextButton>(find.widgetWithText(TextButton, 'Vengo a la prueba piloto')).onPressed, isNull);
      puerta.complete();
      await cobdAsentar(tester);
    });
  });
}
