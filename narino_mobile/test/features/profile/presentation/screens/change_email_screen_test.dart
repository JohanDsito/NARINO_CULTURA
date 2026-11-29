import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/features/profile/data/account_security_repository.dart';
import 'package:narino_cultura/features/profile/presentation/providers/account_security_provider.dart';
import 'package:narino_cultura/features/profile/presentation/screens/change_email_screen.dart';

import '../../../../support/profile_pump.dart';

class _MockSecurity extends Mock implements AccountSecurityRepository {}

void main() {
  late _MockSecurity repo;

  setUp(() => repo = _MockSecurity());

  Future<GoRouter> abrir(WidgetTester tester) => pumpProfilePushed(
        tester,
        const ChangeEmailScreen(),
        overrides: [accountSecurityRepositoryProvider.overrideWithValue(repo)],
      );

  Finder campo(int i) => find.byType(TextFormField).at(i);

  testWidgets('valida que el correo no esté vacío ni sea inválido',
      (tester) async {
    await abrir(tester);

    await tester.tap(find.text('Enviar solicitud'));
    await tester.pumpAndSettle();
    expect(find.text('Ingresa el correo nuevo.'), findsOneWidget);
    expect(find.text('Ingresa tu contraseña actual.'), findsOneWidget);

    await tester.enterText(campo(0), 'sin-arroba');
    await tester.tap(find.text('Enviar solicitud'));
    await tester.pumpAndSettle();
    expect(find.text('Ingresa un correo válido.'), findsOneWidget);

    verifyNever(() => repo.changeEmail(
        newEmail: any(named: 'newEmail'), password: any(named: 'password')));
  });

  testWidgets('envía la solicitud y muestra el mensaje de éxito',
      (tester) async {
    when(() => repo.changeEmail(
          newEmail: any(named: 'newEmail'),
          password: any(named: 'password'),
        )).thenAnswer((_) async {});
    await abrir(tester);

    await tester.enterText(campo(0), '  nuevo@correo.co ');
    await tester.enterText(campo(1), 'MiClave1');
    await tester.tap(find.text('Enviar solicitud'));
    await tester.pumpAndSettle();

    verify(() => repo.changeEmail(
        newEmail: 'nuevo@correo.co', password: 'MiClave1')).called(1);
    expect(find.text('Revisa tu nuevo correo para confirmar el cambio.'),
        findsOneWidget);
  });

  testWidgets('si se sale mientras se envía la solicitud, no pasa nada',
      (tester) async {
    final gate = Completer<void>();
    when(() => repo.changeEmail(
          newEmail: any(named: 'newEmail'),
          password: any(named: 'password'),
        )).thenAnswer((_) => gate.future);
    final router = await abrir(tester);
    await tester.enterText(campo(0), 'nuevo@correo.co');
    await tester.enterText(campo(1), 'MiClave1');
    await tester.tap(find.text('Enviar solicitud'));
    await tester.pump();

    router.pop();
    await tester.pumpAndSettle();
    gate.complete();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('enviar desde el teclado en la contraseña también envía',
      (tester) async {
    when(() => repo.changeEmail(
          newEmail: any(named: 'newEmail'),
          password: any(named: 'password'),
        )).thenAnswer((_) async {});
    await abrir(tester);

    await tester.enterText(campo(0), 'a@b.co');
    await tester.enterText(campo(1), 'clave');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    verify(() => repo.changeEmail(newEmail: 'a@b.co', password: 'clave'))
        .called(1);
  });

  testWidgets('si el servidor rechaza, muestra el error y no el éxito',
      (tester) async {
    when(() => repo.changeEmail(
          newEmail: any(named: 'newEmail'),
          password: any(named: 'password'),
        )).thenThrow('La contraseña es incorrecta.');
    await abrir(tester);

    await tester.enterText(campo(0), 'a@b.co');
    await tester.enterText(campo(1), 'mala');
    await tester.tap(find.text('Enviar solicitud'));
    await tester.pumpAndSettle();

    expect(find.text('La contraseña es incorrecta.'), findsOneWidget);
    expect(find.textContaining('Revisa tu nuevo correo'), findsNothing);
  });

  testWidgets('mientras envía muestra el indicador y bloquea el botón',
      (tester) async {
    when(() => repo.changeEmail(
          newEmail: any(named: 'newEmail'),
          password: any(named: 'password'),
        )).thenAnswer((_) async {
      await Future<void>.delayed(const Duration(seconds: 1));
    });
    await abrir(tester);

    await tester.enterText(campo(0), 'a@b.co');
    await tester.enterText(campo(1), 'clave');
    await tester.tap(find.text('Enviar solicitud'));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Enviar solicitud'), findsNothing);

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('Enviar solicitud'), findsOneWidget);
  });

  testWidgets('"Volver" regresa a la pantalla anterior', (tester) async {
    await abrir(tester);

    await tester.tap(find.text('Volver'));
    await tester.pumpAndSettle();

    expect(find.text('INICIO'), findsOneWidget);
  });
}
