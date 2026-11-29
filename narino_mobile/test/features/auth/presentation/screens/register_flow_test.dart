import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/features/auth/presentation/providers/auth_provider.dart';
import 'package:narino_cultura/features/auth/presentation/screens/register_screen.dart';

import '../../../../support/cobd_auth.dart';
import '../../../../support/cobd_harness.dart';

void main() {
  late CobdRepoAuth repo;

  setUpAll(() => ApiClient.instance.init());

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    repo = CobdRepoAuth();
  });

  Future<void> abrir(WidgetTester tester) async {
    cobdPantalla(tester, alto: 2200);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(cobdApp(
      const RegisterScreen(),
      destinos: ['/login', '/verify-email-pending'],
      overrides: [authRepositoryProvider.overrideWithValue(repo)],
    ));
    await cobdAsentar(tester);
  }

  Finder campo(String etiqueta) => find.widgetWithText(TextFormField, etiqueta);

  Future<void> llenar(WidgetTester tester,
      {String nombre = 'Ana Pérez',
      String correo = 'ana@correo.co',
      String clave = 'Clave1234',
      String? confirma}) async {
    await tester.enterText(campo('Nombre completo'), nombre);
    await tester.enterText(campo('Correo electrónico'), correo);
    await tester.enterText(campo('Contraseña'), clave);
    await tester.enterText(campo('Confirmar contraseña'), confirma ?? clave);
    await tester.pump();
  }

  Future<void> crear(WidgetTester tester) async {
    await tester.tap(find.text('Crear cuenta').last);
    await cobdAsentar(tester);
  }

  testWidgets('ofrece elegir entre artista y comprador', (tester) async {
    await abrir(tester);
    expect(find.text('Crear y vender'), findsOneWidget);
    expect(find.text('Descubrir y comprar'), findsOneWidget);
  });

  testWidgets('enviar vacío marca rol, campos y términos en el primer envío',
      (tester) async {
    await abrir(tester);
    await crear(tester);
    expect(find.text('Elige una opción para continuar'), findsOneWidget);
    expect(find.text('Debes aceptar los términos para registrarte'),
        findsOneWidget);
    expect(find.text('Ingresa tu nombre'), findsOneWidget);
    expect(find.text('Ingresa tu correo'), findsOneWidget);
    expect(find.text('Crea una contraseña'), findsOneWidget);
    expect(find.text('Repite tu contraseña'), findsOneWidget);
    expect(repo.registros, isEmpty);
  });

  testWidgets('valida nombre corto, correo, contraseña débil y confirmación',
      (tester) async {
    await abrir(tester);
    await llenar(tester,
        nombre: 'An', correo: 'ana', clave: 'corta', confirma: 'otra');
    await crear(tester);

    expect(find.text('Mínimo 3 caracteres'), findsOneWidget);
    expect(find.text('Revisa el formato del correo'), findsOneWidget);
    expect(find.text('Cumple los tres requisitos de abajo'), findsOneWidget);
    expect(find.text('Las contraseñas no coinciden'), findsOneWidget);
  });

  testWidgets('el medidor refleja las reglas de la contraseña', (tester) async {
    await abrir(tester);
    expect(find.text('8+ caracteres'), findsOneWidget);

    Finder icono(IconData i) => find.byIcon(i);
    expect(icono(Icons.check_circle_rounded), findsNothing);

    await tester.enterText(campo('Contraseña'), 'abcdefgh');
    await tester.pump();
    expect(icono(Icons.check_circle_rounded), findsOneWidget);

    await tester.enterText(campo('Contraseña'), 'Abcdefg1');
    await tester.pump();
    expect(icono(Icons.check_circle_rounded), findsNWidgets(3));
  });

  testWidgets('un artista se registra y pasa a verificar el correo',
      (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Crear y vender'));
    await tester.pump();
    await llenar(tester, correo: ' ana@correo.co ');
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await crear(tester);

    expect(repo.registros.single, {
      'nombre': 'Ana Pérez',
      'email': 'ana@correo.co',
      'password': 'Clave1234',
      'rol': 'ARTISTA',
    });
    expect(find.text('DESTINO /verify-email-pending'), findsOneWidget);
    expect(find.text('EXTRA ana@correo.co'), findsOneWidget);
  });

  testWidgets('un comprador se registra con el rol COMPRADOR', (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Descubrir y comprar'));
    await tester.pump();
    await llenar(tester);
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await crear(tester);
    expect(repo.registros.single['rol'], 'COMPRADOR');
  });

  testWidgets('sin elegir rol o sin aceptar términos no se envía',
      (tester) async {
    await abrir(tester);
    await llenar(tester);
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await crear(tester);
    expect(find.text('Elige una opción para continuar'), findsOneWidget);
    expect(repo.registros, isEmpty);

    await tester.tap(find.text('Crear y vender'));
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await crear(tester);
    expect(
        find.text('Debes aceptar los términos para registrarte'), findsWidgets);
    expect(repo.registros, isEmpty);
  });

  testWidgets('un error del servidor se muestra y se borra al escribir',
      (tester) async {
    repo.error = const FormatException('Ya existe una cuenta con este correo.');
    await abrir(tester);
    await tester.tap(find.text('Crear y vender'));
    await llenar(tester);
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await crear(tester);
    expect(find.text('Ya existe una cuenta con este correo.'), findsOneWidget);

    await tester.enterText(campo('Nombre completo'), 'Ana María');
    await tester.pump();
    expect(find.text('Ya existe una cuenta con este correo.'), findsNothing);
  });

  testWidgets('mientras se registra se bloquean roles, campos y enlace',
      (tester) async {
    final puerta = Completer<void>();
    repo.puerta = puerta.future;
    await abrir(tester);
    await tester.tap(find.text('Crear y vender'));
    await llenar(tester);
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.tap(find.text('Crear cuenta').last);
    await tester.pump();
    await tester.pump();

    // Con la petición en curso, elegir otro rol no hace nada.
    await tester.tap(find.text('Descubrir y comprar'));
    await tester.pump();
    puerta.complete();
    await cobdAsentar(tester);
    expect(repo.registros.single['rol'], 'ARTISTA');
  });

  testWidgets('"siguiente" recorre nombre, correo, contraseña y confirmación',
      (tester) async {
    await abrir(tester);
    for (final e in [
      'Nombre completo',
      'Correo electrónico',
      'Contraseña',
    ]) {
      await tester.tap(campo(e));
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pump();
    }
    final confirma = tester.widget<EditableText>(find.descendant(
        of: campo('Confirmar contraseña'),
        matching: find.byType(EditableText)));
    expect(confirma.focusNode.hasFocus, isTrue);

    await llenar(tester);
    await tester.tap(find.text('Crear y vender'));
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await cobdAsentar(tester);
    expect(repo.registros, hasLength(1));
  });

  testWidgets('volver y "Inicia sesión" llevan al login', (tester) async {
    await abrir(tester);
    await tester.tap(find.byTooltip('Volver'));
    await cobdAsentar(tester);
    expect(find.text('DESTINO /login'), findsOneWidget);

    await abrir(tester);
    await tester.tap(find.text('Inicia sesión'));
    await cobdAsentar(tester);
    expect(find.text('DESTINO /login'), findsOneWidget);
  });
}
