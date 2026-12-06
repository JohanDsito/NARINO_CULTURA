import 'dart:async';
import 'package:flutter/widgets.dart';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/features/auth/presentation/providers/auth_provider.dart';
import 'package:narino_cultura/features/auth/presentation/screens/verify_email_screen.dart';

import '../../../../support/cobd_auth.dart';
import '../../../../support/cobd_harness.dart';

void main() {
  late CobdRepoAuth repo;

  setUpAll(() => ApiClient.instance.init());

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    repo = CobdRepoAuth();
  });

  Future<void> abrir(WidgetTester tester, String token) async {
    cobdPantalla(tester, alto: 1400);
    await tester.pumpWidget(cobdApp(
      VerifyEmailScreen(token: token),
      destinos: ['/login'],
      overrides: [authRepositoryProvider.overrideWithValue(repo)],
    ));
  }

  testWidgets('verifica con el código del enlace y lleva al inicio de sesión de la app', (tester) async {
    final puerta = Completer<void>();
    repo.puerta = puerta.future;
    await abrir(tester, 'abc123');
    await tester.pump();
    expect(find.text('Verificando tu correo'), findsOneWidget);

    puerta.complete();
    await cobdAsentar(tester);
    expect(repo.verificaciones, ['abc123']);
    expect(find.text('¡Correo verificado!'), findsOneWidget);
    expect(find.text('Tu correo quedó verificado. Ya puedes iniciar sesión.'), findsOneWidget);

    await tester.tap(find.text('Ir a iniciar sesión'));
    await cobdAsentar(tester);
    expect(find.text('DESTINO /login'), findsOneWidget);
  });

  testWidgets('abrir el enlace otra vez muestra lo que dice el servidor, sin error', (tester) async {
    repo.mensajeVerificacion = 'Tu correo ya estaba verificado. Ya puedes iniciar sesión.';
    await abrir(tester, 'abc123');
    await cobdAsentar(tester);
    expect(find.text('¡Correo verificado!'), findsOneWidget);
    expect(find.text('Tu correo ya estaba verificado. Ya puedes iniciar sesión.'), findsOneWidget);
  });

  testWidgets('si el enlace venció lo explica y deja ir al inicio de sesión', (tester) async {
    repo.error = 'El enlace o el código no es válido o ya venció. Pide uno nuevo.';
    await abrir(tester, 'viejo');
    await cobdAsentar(tester);
    expect(find.text('No se pudo verificar'), findsOneWidget);
    expect(find.text('El enlace o el código no es válido o ya venció. Pide uno nuevo.'), findsOneWidget);
    expect(find.text('Ir a iniciar sesión'), findsOneWidget);
  });

  testWidgets('un enlace sin código no llama al servidor', (tester) async {
    await abrir(tester, '');
    await cobdAsentar(tester);
    expect(repo.verificaciones, isEmpty);
    expect(find.text('No se pudo verificar'), findsOneWidget);
    expect(find.text('Al enlace le falta su código. Ábrelo de nuevo desde el correo.'), findsOneWidget);
  });

  testWidgets('si se cierra antes de que responda el servidor no falla', (tester) async {
    final puerta = Completer<void>();
    repo.puerta = puerta.future;
    await abrir(tester, 'abc123');
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    puerta.complete();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('si el servidor falla después de cerrarla tampoco', (tester) async {
    final puerta = Completer<void>();
    repo
      ..puerta = puerta.future
      ..error = 'Sin conexión';
    await abrir(tester, 'abc123');
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    puerta.complete();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
