import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/core/network/campo_invalido.dart';
import 'package:narino_cultura/features/profile/data/account_security_repository.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';
import 'package:narino_cultura/features/profile/presentation/providers/account_security_provider.dart';
import 'package:narino_cultura/features/profile/presentation/screens/change_password_screen.dart';

import '../../../../support/profile_pump.dart';

class _MockSecurity extends Mock implements AccountSecurityRepository {}

void main() {
  late _MockSecurity repo;

  setUp(() => repo = _MockSecurity());

  Future<GoRouter> abrir(WidgetTester tester) => pumpProfilePushed(
        tester,
        const ChangePasswordScreen(),
        overrides: [accountSecurityRepositoryProvider.overrideWithValue(repo)],
      );

  Finder campo(int i) => find.byType(TextFormField).at(i);

  Future<void> llenar(WidgetTester tester,
      {String actual = 'Actual123',
      String nueva = 'Nueva1234',
      String repetir = 'Nueva1234'}) async {
    await tester.enterText(campo(0), actual);
    await tester.enterText(campo(1), nueva);
    await tester.enterText(campo(2), repetir);
  }

  Future<void> guardar(WidgetTester tester) async {
    await tester.tap(find.text('Guardar contraseña'));
    await tester.pumpAndSettle();
  }

  void stubOk() => when(() => repo.changePassword(
        current: any(named: 'current'),
        nueva: any(named: 'nueva'),
      )).thenAnswer((_) async {});

  testWidgets('con el formulario vacío muestra los tres avisos',
      (tester) async {
    await abrir(tester);

    await guardar(tester);

    expect(find.text('Escribe tu contraseña actual'), findsOneWidget);
    expect(find.text('Crea una contraseña nueva'), findsOneWidget);
    verifyNever(() => repo.changePassword(
        current: any(named: 'current'), nueva: any(named: 'nueva')));
  });

  testWidgets('exige entre 8 y 128 caracteres, sin reglas de composición',
      (tester) async {
    await abrir(tester);

    await llenar(tester, nueva: 'corta', repetir: 'corta');
    await guardar(tester);
    expect(find.text('La contraseña debe tener entre 8 y 128 caracteres.'),
        findsOneWidget);

    await llenar(tester, nueva: 'a' * 129, repetir: 'a' * 129);
    await guardar(tester);
    expect(find.text('La contraseña debe tener entre 8 y 128 caracteres.'),
        findsOneWidget);

    stubOk();
    await llenar(tester, nueva: 'sinmayusculas', repetir: 'sinmayusculas');
    await guardar(tester);
    verify(() => repo.changePassword(
        current: 'Actual123', nueva: 'sinmayusculas')).called(1);
  });

  testWidgets('el mensaje del servidor sobre la clave sale en su campo',
      (tester) async {
    when(() => repo.changePassword(
          current: any(named: 'current'),
          nueva: any(named: 'nueva'),
        )).thenThrow(
        const CampoInvalido('new_password', 'Es una contraseña muy común.'));
    await abrir(tester);

    await llenar(tester);
    await guardar(tester);
    expect(find.text('Es una contraseña muy común.'), findsOneWidget);
    expect(find.byType(NcBanner), findsNothing);
    expect(tester.widget<TextFormField>(campo(0)).enabled, isTrue);

    await tester.enterText(campo(1), 'Otra123456');
    await tester.pump();
    expect(find.text('Es una contraseña muy común.'), findsNothing);
  });

  testWidgets('la nueva debe ser distinta a la actual', (tester) async {
    await abrir(tester);

    await llenar(tester,
        actual: 'Misma1234', nueva: 'Misma1234', repetir: 'Misma1234');
    await guardar(tester);

    expect(find.text('Debe ser distinta a la actual'), findsOneWidget);
  });

  testWidgets('la repetición debe coincidir', (tester) async {
    await abrir(tester);

    await llenar(tester, repetir: 'Otra12345');
    await guardar(tester);

    expect(find.text('Las contraseñas no coinciden'), findsOneWidget);
    verifyNever(() => repo.changePassword(
        current: any(named: 'current'), nueva: any(named: 'nueva')));
  });

  testWidgets('guarda, avisa y vuelve a la pantalla anterior', (tester) async {
    stubOk();
    await abrir(tester);

    await llenar(tester);
    await guardar(tester);

    verify(() => repo.changePassword(current: 'Actual123', nueva: 'Nueva1234'))
        .called(1);
    expect(find.text('Listo, tu contraseña quedó cambiada'), findsOneWidget);
    expect(find.text('INICIO'), findsOneWidget);
  });

  for (final falla in [false, true]) {
    testWidgets(
        'si se sale mientras guarda${falla ? ' y falla' : ''}, no pasa nada',
        (tester) async {
      final gate = Completer<void>();
      when(() => repo.changePassword(
            current: any(named: 'current'),
            nueva: any(named: 'nueva'),
          )).thenAnswer((_) async {
        await gate.future;
        if (falla) throw 'La contrasena actual no es correcta.';
      });
      final router = await abrir(tester);
      await llenar(tester);
      await tester.tap(find.text('Guardar contraseña'));
      await tester.pump();

      router.pop();
      await tester.pumpAndSettle();
      gate.complete();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('enviar desde el teclado en el último campo guarda',
      (tester) async {
    stubOk();
    await abrir(tester);

    await llenar(tester);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    verify(() => repo.changePassword(current: 'Actual123', nueva: 'Nueva1234'))
        .called(1);
  });

  testWidgets('traduce el mensaje sin tilde del backend', (tester) async {
    when(() => repo.changePassword(
          current: any(named: 'current'),
          nueva: any(named: 'nueva'),
        )).thenThrow('La contrasena actual no es correcta.');
    await abrir(tester);

    await llenar(tester);
    await guardar(tester);

    expect(find.text('La contraseña actual no es correcta.'), findsOneWidget);
    expect(find.text('INICIO'), findsNothing);
  });

  testWidgets('muestra otros errores tal cual y permite reintentar',
      (tester) async {
    when(() => repo.changePassword(
          current: any(named: 'current'),
          nueva: any(named: 'nueva'),
        )).thenThrow('Sin conexión con el servidor.');
    await abrir(tester);

    await llenar(tester);
    await guardar(tester);

    expect(find.text('Sin conexión con el servidor.'), findsOneWidget);
    expect(tester.widget<TextFormField>(campo(0)).enabled, isTrue);
  });

  testWidgets('si se sale mientras el servidor rechaza la clave, no pasa nada',
      (tester) async {
    final puerta = Completer<void>();
    when(() => repo.changePassword(
          current: any(named: 'current'),
          nueva: any(named: 'nueva'),
        )).thenAnswer((_) async {
      await puerta.future;
      throw const CampoInvalido('new_password', 'Muy común.');
    });
    await abrir(tester);
    await llenar(tester);
    await tester.tap(find.text('Guardar contraseña'));
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    puerta.complete();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('la pista de largo se actualiza al escribir', (tester) async {
    final handle = tester.ensureSemantics();
    await abrir(tester);
    Finder pista(String t) => find.bySemanticsLabel(t);
    expect(pista('La contraseña debe tener entre 8 y 128 caracteres'),
        findsOneWidget);

    await tester.enterText(campo(1), 'abcdefgh');
    await tester.pump();
    expect(pista('Contraseña con largo válido'), findsOneWidget);
    handle.dispose();
  });
}
