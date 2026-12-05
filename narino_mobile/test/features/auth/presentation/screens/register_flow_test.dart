import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/core/network/campo_invalido.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';
import 'package:narino_cultura/features/auth/presentation/providers/auth_provider.dart';
import 'package:narino_cultura/features/auth/presentation/screens/register_screen.dart';
import 'package:narino_cultura/features/legal/domain/textos_legales.dart';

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
    cobdPantalla(tester, alto: 3200);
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
      {String nombre = 'Ana',
      String apellido = 'Pérez',
      String telefono = '',
      String correo = 'ana@correo.co',
      String clave = 'Clave1234',
      String? confirma}) async {
    await tester.enterText(campo('Nombre'), nombre);
    await tester.enterText(campo('Apellido'), apellido);
    await tester.enterText(campo('Correo electrónico'), correo);
    await tester.enterText(campo('Teléfono (opcional)'), telefono);
    await tester.enterText(campo('Contraseña'), clave);
    await tester.enterText(campo('Confirmar contraseña'), confirma ?? clave);
    await tester.pump();
  }

  /// Marca (o desmarca) las dos casillas: la de la privacidad y la de los Términos (V-0037, G).
  Future<void> casillas(WidgetTester tester) async {
    await tester.tap(find.byType(Checkbox).first);
    await tester.tap(find.byType(Checkbox).last);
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
    expect(find.text(kAceptarPrivacidad), findsOneWidget);
    expect(find.text(kAceptarTerminos), findsOneWidget);
    expect(find.text('Ingresa tu nombre'), findsOneWidget);
    expect(find.text('Ingresa tu apellido'), findsOneWidget);
    expect(find.text('Ingresa tu correo'), findsOneWidget);
    expect(find.text('Crea una contraseña'), findsOneWidget);
    expect(find.text('Repite tu contraseña'), findsOneWidget);
    expect(repo.registros, isEmpty);
  });

  testWidgets('valida nombre y apellido cortos, correo, clave corta y confirmación',
      (tester) async {
    await abrir(tester);
    await llenar(tester,
        nombre: 'A',
        apellido: 'P',
        correo: 'ana',
        clave: 'corta',
        confirma: 'otra');
    await crear(tester);

    expect(find.text('Mínimo 2 caracteres'), findsNWidgets(2));
    expect(find.text('Revisa el formato del correo'), findsOneWidget);
    expect(find.text('La contraseña debe tener entre 8 y 128 caracteres.'),
        findsOneWidget);
    expect(find.text('Las contraseñas no coinciden'), findsOneWidget);
  });

  testWidgets('la pista de clave solo pide el largo (8 a 128)',
      (tester) async {
    await abrir(tester);
    expect(find.text('Entre 8 y 128 caracteres'), findsOneWidget);
    expect(find.byIcon(Icons.check_circle_rounded), findsNothing);

    // Sin mayúsculas ni números: con 8 caracteres basta.
    await tester.enterText(campo('Contraseña'), 'abcdefgh');
    await tester.pump();
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
  });

  testWidgets('un artista se registra y pasa a verificar el correo',
      (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Crear y vender'));
    await tester.pump();
    await llenar(tester, correo: ' ana@correo.co ');
    await casillas(tester);
    await crear(tester);

    expect(repo.registros.single, {
      'nombre': 'Ana',
      'apellido': 'Pérez',
      'telefono': '',
      'email': 'ana@correo.co',
      'password': 'Clave1234',
      'rol': 'ARTISTA',
    });
    expect(find.text('DESTINO /verify-email-pending'), findsOneWidget);
    expect(find.text('EXTRA ana@correo.co'), findsOneWidget);
  });

  testWidgets('el teléfono opcional se envía cuando se escribe',
      (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Crear y vender'));
    await llenar(tester, telefono: ' 3001234567 ');
    await casillas(tester);
    await crear(tester);
    expect(repo.registros.single['telefono'], '3001234567');
  });

  testWidgets('el teléfono, si se escribe, debe tener 7 a 15 dígitos válidos',
      (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Crear y vender'));
    await casillas(tester);
    const mensaje = 'Escribe un teléfono válido (7 a 15 dígitos)';
    for (final malo in [
      '123456',
      '1' * 21,
      '1' * 16,
      '-------',
      '+++++++',
      '       1',
      '300abc4567',
      '300.123.4567',
      '${'1 ' * 13}1', // 27 caracteres
    ]) {
      await llenar(tester, telefono: malo);
      await crear(tester);
      expect(find.text(mensaje), findsOneWidget, reason: malo);
      expect(repo.registros, isEmpty);
    }
    // 22 caracteres con espacios y 11 dígitos: válido (el tope es 25 caracteres).
    const largoValido = '+3 0 0 1 2 3 4 5 6 7 8';
    expect(largoValido.length, 22);
    await llenar(tester, telefono: largoValido);
    await crear(tester);
    expect(find.text(mensaje), findsNothing);
    expect(repo.registros.single['telefono'], largoValido);
  });

  testWidgets('un comprador se registra con el rol COMPRADOR', (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Descubrir y comprar'));
    await tester.pump();
    await llenar(tester);
    await casillas(tester);
    await crear(tester);
    expect(repo.registros.single['rol'], 'COMPRADOR');
  });

  testWidgets('sin elegir rol o sin aceptar términos no se envía',
      (tester) async {
    await abrir(tester);
    await llenar(tester);
    await casillas(tester);
    await crear(tester);
    expect(find.text('Elige una opción para continuar'), findsOneWidget);
    expect(repo.registros, isEmpty);

    await tester.tap(find.text('Crear y vender'));
    await casillas(tester);
    await crear(tester);
    expect(find.text(kAceptarPrivacidad), findsOneWidget);
    expect(find.text(kAceptarTerminos), findsOneWidget);
    expect(repo.registros, isEmpty);
  });

  testWidgets('V-0037 (G): con una sola de las dos casillas no se envía y dice cuál falta', (tester) async {
    await abrir(tester);
    await llenar(tester);
    await tester.tap(find.text('Descubrir y comprar'));
    await tester.tap(find.byType(Checkbox).first);
    await tester.pump();
    await crear(tester);
    expect(find.text(kAceptarPrivacidad), findsNothing);
    expect(find.text(kAceptarTerminos), findsOneWidget);
    expect(repo.registros, isEmpty);

    await tester.tap(find.byType(Checkbox).first);
    await tester.tap(find.byType(Checkbox).last);
    await tester.pump();
    await crear(tester);
    expect(find.text(kAceptarPrivacidad), findsOneWidget);
    expect(find.text(kAceptarTerminos), findsNothing);
    expect(repo.registros, isEmpty);

    await tester.tap(find.byType(Checkbox).first);
    await tester.pump();
    await crear(tester);
    expect(repo.registros, hasLength(1));
  });

  testWidgets('un error del servidor se muestra y se borra al escribir',
      (tester) async {
    repo.error = const FormatException('Ya existe una cuenta con este correo.');
    await abrir(tester);
    await tester.tap(find.text('Crear y vender'));
    await llenar(tester);
    await casillas(tester);
    await crear(tester);
    expect(find.text('Ya existe una cuenta con este correo.'), findsOneWidget);

    await tester.enterText(campo('Nombre'), 'Ana María');
    await tester.pump();
    expect(find.text('Ya existe una cuenta con este correo.'), findsNothing);
  });

  testWidgets('el mensaje del servidor sobre la clave sale en el campo, no en un aviso',
      (tester) async {
    repo.error = const CampoInvalido(
        'password', 'Esta contraseña es demasiado común.');
    await abrir(tester);
    await tester.tap(find.text('Crear y vender'));
    await llenar(tester, clave: 'password1');
    await casillas(tester);
    await crear(tester);

    expect(find.text('Esta contraseña es demasiado común.'), findsOneWidget);
    expect(find.byType(NcBanner), findsNothing);

    await tester.enterText(campo('Contraseña'), 'otraclave99');
    await tester.pump();
    expect(find.text('Esta contraseña es demasiado común.'), findsNothing);
  });

  testWidgets('mientras se registra se bloquean roles, campos y enlace',
      (tester) async {
    final puerta = Completer<void>();
    repo.puerta = puerta.future;
    await abrir(tester);
    await tester.tap(find.text('Crear y vender'));
    await llenar(tester);
    await casillas(tester);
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

  testWidgets('"siguiente" recorre nombre, apellido, correo, teléfono, contraseña y confirmación',
      (tester) async {
    await abrir(tester);
    for (final e in [
      'Nombre',
      'Apellido',
      'Correo electrónico',
      'Teléfono (opcional)',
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
    await casillas(tester);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await cobdAsentar(tester);
    expect(repo.registros, hasLength(1));
  });

  testWidgets('volver y "Iniciar sesión" llevan al login', (tester) async {
    await abrir(tester);
    await tester.tap(find.byTooltip('Volver'));
    await cobdAsentar(tester);
    expect(find.text('DESTINO /login'), findsOneWidget);

    await abrir(tester);
    await tester.tap(find.text('Iniciar sesión'));
    await cobdAsentar(tester);
    expect(find.text('DESTINO /login'), findsOneWidget);
  });

  for (final c in <(String, String, String)>[
    ('first_name', 'Nombre', 'Este campo no puede estar en blanco.'),
    ('last_name', 'Apellido', 'Muy corto para el servidor.'),
    ('email', 'Correo electrónico', 'Ya existe un usuario con este correo.'),
    ('phone', 'Teléfono (opcional)', 'Teléfono no válido para el servidor.'),
  ]) {
    testWidgets('el error del servidor sobre ${c.$1} sale en su campo',
        (tester) async {
      repo.error = CampoInvalido(c.$1, c.$3);
      await abrir(tester);
      await tester.tap(find.text('Crear y vender'));
      await llenar(tester);
      await casillas(tester);
      await tester.pump();
      await crear(tester);

      expect(find.text(c.$3), findsOneWidget);
      expect(find.byType(NcBanner), findsNothing);

      await tester.enterText(campo(c.$2), 'cambio');
      await tester.pump();
      expect(find.text(c.$3), findsNothing);
    });
  }

  testWidgets('si el servidor rechaza varios campos, cada uno muestra su error',
      (tester) async {
    repo.error = const CampoInvalido('email', 'Ya existe un usuario con este correo.',
        otros: {
          'phone': 'Teléfono no válido para el servidor.',
          'last_name': 'Apellido no válido para el servidor.',
        });
    await abrir(tester);
    await tester.tap(find.text('Crear y vender'));
    await llenar(tester);
    await casillas(tester);
    await crear(tester);

    expect(find.text('Ya existe un usuario con este correo.'), findsOneWidget);
    expect(find.text('Teléfono no válido para el servidor.'), findsOneWidget);
    expect(find.text('Apellido no válido para el servidor.'), findsOneWidget);
    expect(find.byType(NcBanner), findsNothing);

    // Escribir en un campo limpia solo el error de ese campo.
    await tester.enterText(campo('Correo electrónico'), 'otro@correo.co');
    await tester.pump();
    expect(find.text('Ya existe un usuario con este correo.'), findsNothing);
    expect(find.text('Teléfono no válido para el servidor.'), findsOneWidget);
    expect(find.text('Apellido no válido para el servidor.'), findsOneWidget);
  });

  testWidgets('lo que el formulario no muestra sale en el aviso, junto a los campos',
      (tester) async {
    repo.error = const CampoInvalido('email', 'Ya existe un usuario con este correo.',
        otros: {'phone': 'Teléfono no válido para el servidor.'},
        general: 'Debes aceptar la política de privacidad.');
    await abrir(tester);
    await tester.tap(find.text('Crear y vender'));
    await llenar(tester);
    await casillas(tester);
    await crear(tester);

    expect(find.text('Ya existe un usuario con este correo.'), findsOneWidget);
    expect(find.text('Teléfono no válido para el servidor.'), findsOneWidget);
    expect(find.text('Debes aceptar la política de privacidad.'), findsOneWidget);

    // Escribir en un campo limpia solo el error de ese campo.
    await tester.enterText(campo('Correo electrónico'), 'otro@correo.co');
    await tester.pump();
    expect(find.text('Ya existe un usuario con este correo.'), findsNothing);
    expect(find.text('Teléfono no válido para el servidor.'), findsOneWidget);
    expect(find.text('Debes aceptar la política de privacidad.'), findsOneWidget);

    await tester.enterText(campo('Teléfono (opcional)'), '3001234567');
    await tester.pump();
    expect(find.text('Teléfono no válido para el servidor.'), findsNothing);
    // El aviso general no se va solo.
    expect(find.text('Debes aceptar la política de privacidad.'), findsOneWidget);
  });
}
