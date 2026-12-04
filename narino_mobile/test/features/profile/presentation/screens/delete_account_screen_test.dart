import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/features/profile/data/account_security_repository.dart';
import 'package:narino_cultura/features/profile/domain/pendientes_de_la_cuenta.dart';
import 'package:narino_cultura/features/profile/presentation/providers/account_security_provider.dart';
import 'package:narino_cultura/features/profile/presentation/screens/delete_account_screen.dart';

import '../../../../support/profile_fake_secure_storage.dart';
import '../../../../support/profile_pump.dart';

class _MockSecurity extends Mock implements AccountSecurityRepository {}

void main() {
  late _MockSecurity security;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    installProfileFakeSecureStorage();
    ApiClient.instance.init();
  });

  setUp(() {
    security = _MockSecurity();
  });

  Future<void> abrir(WidgetTester tester) => pumpProfilePushed(
        tester,
        const DeleteAccountScreen(),
        overrides: [
          accountSecurityRepositoryProvider.overrideWithValue(security),
        ],
      );

  Future<void> eliminar(WidgetTester tester) async {
    await tester.tap(find.text('Eliminar'));
    await tester.pumpAndSettle();
  }

  testWidgets('explica las consecuencias antes de eliminar', (tester) async {
    await abrir(tester);

    expect(find.text('Antes de irte'), findsOneWidget);
    expect(find.text('Se borran tu perfil, foto y redes.'), findsOneWidget);
    expect(
        find.text('Si tienes ventas o compras sin entregar, reclamos o subastas en curso, primero deben cerrarse.'),
        findsOneWidget);
  });

  testWidgets('sin contraseña ni casilla marcada no pide confirmación',
      (tester) async {
    await abrir(tester);

    await eliminar(tester);

    expect(find.text('Escribe tu contraseña para continuar'), findsOneWidget);
    expect(find.text('Marca la casilla para continuar'), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('marcar la casilla quita su aviso', (tester) async {
    await abrir(tester);
    await eliminar(tester);

    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();

    expect(tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
        isTrue);
  });

  testWidgets('cancelar el diálogo no elimina la cuenta', (tester) async {
    await abrir(tester);
    await tester.enterText(find.byType(TextFormField), 'MiClave1');
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();

    await eliminar(tester);
    expect(find.text('¿Eliminar tu cuenta?'), findsOneWidget);
    await tester.tap(find.text('Cancelar').last);
    await tester.pumpAndSettle();

    verifyNever(() => security.deleteAccount(password: any(named: 'password')));
    expect(find.text('¿Eliminar tu cuenta?'), findsNothing);
  });

  testWidgets('confirmar elimina, avisa y manda a /login', (tester) async {
    when(() => security.deleteAccount(password: any(named: 'password')))
        .thenAnswer((_) async {});
    await abrir(tester);
    await tester.enterText(find.byType(TextFormField), 'MiClave1');
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();

    await eliminar(tester);
    await tester.tap(find.text('Sí, eliminar'));
    await tester.pumpAndSettle();

    verify(() => security.deleteAccount(password: 'MiClave1')).called(1);
    expect(find.text('Tu cuenta fue eliminada. Gracias por ser parte.'),
        findsOneWidget);
    expect(find.text('RUTA /login'), findsOneWidget);
  });

  testWidgets('si el servidor rechaza, muestra el error y se queda',
      (tester) async {
    when(() => security.deleteAccount(password: any(named: 'password')))
        .thenThrow('La contraseña es incorrecta.');
    await abrir(tester);
    await tester.enterText(find.byType(TextFormField), 'mala');
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();

    await eliminar(tester);
    await tester.tap(find.text('Sí, eliminar'));
    await tester.pumpAndSettle();

    expect(find.text('La contraseña es incorrecta.'), findsOneWidget);
    expect(find.text('Antes de irte'), findsOneWidget);
    expect(find.textContaining('RUTA'), findsNothing);
  });

  // V-0037: el 409 del backend trae lo que falta cerrar; se muestra completo
  testWidgets('con algo por cerrar muestra la lista y se queda', (tester) async {
    when(() => security.deleteAccount(password: any(named: 'password'))).thenThrow(const PendientesDeLaCuenta(
        'Antes de eliminar tu cuenta, cierra lo que tienes pendiente.', [
      'Tienes 2 ventas por entregar: entrégalas antes de eliminar tu cuenta.',
      'Tienes 1 subasta activa: espera a que termine antes de eliminar tu cuenta.',
    ]));
    await abrir(tester);
    await tester.enterText(find.byType(TextFormField), 'clave');
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();

    await eliminar(tester);
    await tester.tap(find.text('Sí, eliminar'));
    await tester.pumpAndSettle();

    expect(
        find.text('Antes de eliminar tu cuenta, cierra lo que tienes pendiente.\n'
            '• Tienes 2 ventas por entregar: entrégalas antes de eliminar tu cuenta.\n'
            '• Tienes 1 subasta activa: espera a que termine antes de eliminar tu cuenta.'),
        findsOneWidget);
    expect(find.textContaining('RUTA'), findsNothing);
  });

  testWidgets('"Cancelar" de la barra inferior vuelve atrás', (tester) async {
    await abrir(tester);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(find.text('INICIO'), findsOneWidget);
  });

  testWidgets('mientras elimina bloquea los botones y muestra carga',
      (tester) async {
    when(() => security.deleteAccount(password: any(named: 'password')))
        .thenAnswer((_) async {
      await Future<void>.delayed(const Duration(seconds: 1));
    });
    await abrir(tester);
    await tester.enterText(find.byType(TextFormField), 'MiClave1');
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await eliminar(tester);

    await tester.tap(find.text('Sí, eliminar'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
        tester
            .widget<CheckboxListTile>(find.byType(CheckboxListTile))
            .onChanged,
        isNull);

    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  });
}
