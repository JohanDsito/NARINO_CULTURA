import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:narino_cultura/features/pilot/presentation/providers/pilot_controller.dart';
import 'package:narino_cultura/features/pilot/presentation/providers/pilot_provider.dart';
import 'package:narino_cultura/features/pilot/presentation/screens/pilot_consent_screen.dart';
import 'package:narino_cultura/features/pilot/presentation/screens/pilot_link_screen.dart';
import 'package:narino_cultura/features/pilot/presentation/screens/pilot_questionnaire_screen.dart';
import 'package:narino_cultura/features/pilot/presentation/widgets/pilot_options.dart';
import 'package:narino_cultura/features/pilot/presentation/widgets/pilot_signature_pad.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';

import '../../support/cobd_harness.dart';
import '../../support/pilot_falso.dart';

const _sinPrueba = 'Esta pantalla es de la prueba piloto. Entra con el QR o con el código que te da quien te acompaña.';

void main() {
  late PilotServiceFalso servicio;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    servicio = PilotServiceFalso();
  });

  /// Con [enPrueba], el celular ya tenía el código guardado y entra a la sesión que [servicio] tenga preparada.
  Future<void> montar(WidgetTester tester, Widget pantalla, {bool enPrueba = true}) async {
    if (enPrueba) FlutterSecureStorage.setMockInitialValues({PilotController.clave: 'ABC234'});
    cobdPantalla(tester, alto: 4000);
    await tester.pumpWidget(cobdApp(
      pantalla,
      overrides: [pilotServiceProvider.overrideWithValue(servicio)],
      destinos: ['/login', '/piloto/consentimiento'],
    ));
    await tester.pumpAndSettle();
  }

  Finder campo(String etiqueta) => find.widgetWithText(TextField, etiqueta);

  group('fuera de una prueba', () {
    for (final (nombre, pantalla) in [
      ('el consentimiento', const PilotConsentScreen()),
      ('el cuestionario', const PilotQuestionnaireScreen()),
    ]) {
      testWidgets('$nombre lo dice y lleva al inicio de sesión', (tester) async {
        await montar(tester, pantalla, enPrueba: false);
        expect(find.text(_sinPrueba), findsOneWidget);
        await tester.tap(find.text('Ir al inicio de sesión'));
        await tester.pumpAndSettle();
        expect(find.text('DESTINO /login'), findsOneWidget);
      });
    }
  });

  group('el consentimiento', () {
    testWidgets('ya firmado no se vuelve a firmar', (tester) async {
      await montar(tester, const PilotConsentScreen());
      expect(find.text('Ya firmó el consentimiento. Siga con la tarea que indica la franja de arriba.'), findsOneWidget);
      await tester.tap(find.text('Ir al inicio'));
      await tester.pumpAndSettle();
      expect(find.text('DESTINO /login'), findsOneWidget);
    });

    testWidgets('sin los textos dice que no hay conexión', (tester) async {
      servicio
        ..siguiente = sesionPilotoJson(consentida: false)
        ..fallaCuestionario = sinConexionPiloto();
      await montar(tester, const PilotConsentScreen());
      expect(find.text(PilotController.sinConexion), findsOneWidget);
    });

    testWidgets('muestra el error de cada campo y el general', (tester) async {
      servicio.siguiente = sesionPilotoJson(consentida: false);
      await montar(tester, const PilotConsentScreen());
      expect(find.text('Declaro que estudiantes de Ingeniería de Software…'), findsOneWidget);
      servicio.falla = errorPiloto(400, null, {
        for (final c in ['autorizo', 'nombre', 'documento', 'nombreEnDocumento', 'fotos', 'firma']) c: ['Falta $c.'],
      });
      await tester.tap(find.text('Firmar y empezar'));
      await tester.pumpAndSettle();
      for (final c in ['autorizo', 'nombre', 'documento', 'nombreEnDocumento', 'fotos', 'firma']) {
        expect(find.text('Falta $c.'), findsOneWidget);
      }
      // Sin firma ni respuestas, va lo vacío: el servidor dice qué falta
      expect(servicio.enviado, {
        'autorizo': false,
        'nombre': '',
        'documento': '',
        'nombreEnDocumento': null,
        'fotos': '',
        'firma': null,
      });

      servicio.falla = errorPiloto(409, 'El consentimiento ya está firmado.');
      await tester.tap(find.text('Firmar y empezar'));
      await tester.pumpAndSettle();
      expect(find.text('El consentimiento ya está firmado.'), findsOneWidget);
      expect(find.text('Falta nombre.'), findsNothing);
    });

    testWidgets('firmado con todo, lo guarda y sigue al inicio de sesión', (tester) async {
      servicio.siguiente = sesionPilotoJson(consentida: false);
      await montar(tester, const PilotConsentScreen());
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      await tester.tap(find.byType(Checkbox));
      await tester.enterText(campo('Nombre completo'), ' Ana Pérez ');
      await tester.enterText(campo('Número de documento'), '1085123456');
      await tester.tap(find.text('No'));
      await tester.tap(find.text('No autorizo fotos'));
      await tester.pump();
      final recuadro = find.descendant(of: find.byType(PilotSignaturePad), matching: find.byType(CustomPaint)).first;
      await tester.drag(recuadro, const Offset(120, 30));
      await tester.tap(find.text('Borrar la firma'));
      await tester.drag(recuadro, const Offset(150, -20));
      await tester.pump();

      final puerta = Completer<void>();
      servicio
        ..siguiente = sesionPilotoJson()
        ..puerta = puerta.future;
      await tester.runAsync(() async {
        await tester.tap(find.text('Firmar y empezar'));
        // La imagen de la firma se arma fuera del reloj de la prueba
        await Future<void>.delayed(const Duration(milliseconds: 200));
      });
      await tester.pump();
      final boton = tester.widget<NcPrimaryButton>(find.byType(NcPrimaryButton));
      expect((boton.loading, boton.onPressed), (true, null));
      puerta.complete();
      await tester.pumpAndSettle();

      expect(find.text('DESTINO /login'), findsOneWidget);
      expect(servicio.llamadas.last, 'consent ABC234');
      final enviado = servicio.enviado!;
      expect((enviado['autorizo'], enviado['nombre'], enviado['documento']), (true, 'Ana Pérez', '1085123456'));
      expect((enviado['nombreEnDocumento'], enviado['fotos']), (false, 'No autorizo fotos'));
      expect(enviado['firma'], startsWith('data:image/png;base64,'));
    });

    testWidgets('si se sale mientras firma, la respuesta no toca la pantalla', (tester) async {
      servicio.siguiente = sesionPilotoJson(consentida: false);
      await montar(tester, const PilotConsentScreen());
      final puerta = Completer<void>();
      servicio.puerta = puerta.future;
      await tester.tap(find.text('Firmar y empezar'));
      await tester.pump();
      GoRouter.of(tester.element(find.byType(PilotConsentScreen))).go('/login');
      await tester.pumpAndSettle();
      puerta.complete();
      await tester.pumpAndSettle();
      expect(servicio.llamadas.last, 'consent ABC234');
    });
  });

  group('el cuestionario', () {
    testWidgets('respondido agradece y deja salir del modo piloto', (tester) async {
      servicio.siguiente = sesionPilotoJson(actual: null, terminada: true, respondida: true);
      await montar(tester, const PilotQuestionnaireScreen());
      expect(find.text('Sus respuestas quedaron guardadas. ¡Gracias por participar!'), findsOneWidget);
      await tester.tap(find.text('Salir del modo piloto'));
      await tester.pumpAndSettle();
      expect(find.text(_sinPrueba), findsOneWidget);
      expect(await const FlutterSecureStorage().read(key: PilotController.clave), isNull);
    });

    testWidgets('antes de terminar las tareas no se responde', (tester) async {
      await montar(tester, const PilotQuestionnaireScreen());
      expect(
        find.text('El cuestionario se responde al terminar las tareas. Siga con la que indica la franja de arriba.'),
        findsOneWidget,
      );
      expect(find.text('Enviar mis respuestas'), findsNothing);
    });

    testWidgets('sin los textos dice que no hay conexión', (tester) async {
      servicio
        ..siguiente = sesionPilotoJson(actual: null, terminada: true)
        ..fallaCuestionario = sinConexionPiloto();
      await montar(tester, const PilotQuestionnaireScreen());
      expect(find.text(PilotController.sinConexion), findsOneWidget);
    });

    testWidgets('solo pregunta los minutos de lo que hace su perfil', (tester) async {
      servicio.siguiente = sesionPilotoJson(actual: null, terminada: true, perfil: 'Comprador');
      await montar(tester, const PilotQuestionnaireScreen());
      expect(campo('Minutos para encontrar un músico'), findsOneWidget);
      expect(campo('Minutos para publicar una obra'), findsNothing);
    });

    testWidgets('un perfil sin preguntas de minutos no tiene ninguna', (tester) async {
      servicio.siguiente = sesionPilotoJson(actual: null, terminada: true, perfil: 'Gestor');
      await montar(tester, const PilotQuestionnaireScreen());
      expect(find.textContaining('Minutos para'), findsNothing);
      expect(find.text('Su forma de trabajar hoy'), findsOneWidget);
    });

    testWidgets('muestra el error de cada campo y el general', (tester) async {
      servicio.siguiente = sesionPilotoJson(actual: null, terminada: true);
      await montar(tester, const PilotQuestionnaireScreen());
      const campos = ['municipio', 'usoApps', 'minObra', 'sus', 'util', 'usaria', 'utilPorque', 'comentarios'];
      servicio.falla = errorPiloto(400, null, {for (final c in campos) c: ['Revise $c.']});
      await tester.tap(find.text('Enviar mis respuestas'));
      await tester.pumpAndSettle();
      for (final c in campos) {
        expect(find.text('Revise $c.'), findsOneWidget);
      }
      expect(servicio.enviado, {
        'municipio': '',
        'usoApps': '',
        'minObra': '',
        'minEvento': '',
        'minMusico': '',
        'minVenta': '',
        'sus': List<int?>.filled(10, null),
        'util': '',
        'usaria': '',
        'utilPorque': '',
        'usariaPorque': '',
        'masUtil': '',
        'masDificil': '',
        'comentarios': '',
      });

      servicio.falla = sinConexionPiloto();
      await tester.tap(find.text('Enviar mis respuestas'));
      await tester.pumpAndSettle();
      expect(find.text(PilotController.sinConexion), findsOneWidget);
    });

    testWidgets('respondido con todo, lo guarda y agradece', (tester) async {
      servicio.siguiente = sesionPilotoJson(actual: null, terminada: true);
      await montar(tester, const PilotQuestionnaireScreen());
      await tester.enterText(campo('Municipio donde vive'), ' Pasto ');
      await tester.tap(find.text('Mucho'));
      await tester.enterText(campo('Minutos para publicar una obra'), ' 30 ');
      final escalas = find.byType(PilotOptions<int>);
      for (var n = 0; n < 10; n++) {
        await tester.tap(find.descendant(of: escalas.at(n), matching: find.text('${n % 5 + 1}')));
      }
      await tester.tap(find.text('Sí').first);
      await tester.tap(find.text('Tal vez').last);
      await tester.enterText(campo('¿Por qué le sería útil o no?'), 'Me sirve.');
      await tester.enterText(campo('Comentarios y sugerencias'), ' Bien. ');
      await tester.pump();

      final puerta = Completer<void>();
      servicio
        ..siguiente = sesionPilotoJson(actual: null, terminada: true, respondida: true)
        ..puerta = puerta.future;
      await tester.tap(find.text('Enviar mis respuestas'));
      await tester.pump();
      final boton = tester.widget<NcPrimaryButton>(find.byType(NcPrimaryButton));
      expect((boton.loading, boton.onPressed), (true, null));
      puerta.complete();
      await tester.pumpAndSettle();

      expect(find.text('Sus respuestas quedaron guardadas. ¡Gracias por participar!'), findsOneWidget);
      expect(servicio.llamadas.last, 'answers ABC234');
      final enviado = servicio.enviado!;
      expect((enviado['municipio'], enviado['usoApps'], enviado['minObra'], enviado['minVenta']), ('Pasto', 'Mucho', '30', ''));
      expect(enviado['sus'], [1, 2, 3, 4, 5, 1, 2, 3, 4, 5]);
      expect((enviado['util'], enviado['usaria']), ('Sí', 'Tal vez'));
      expect((enviado['utilPorque'], enviado['comentarios']), ('Me sirve.', 'Bien.'));
    });

    testWidgets('si se sale mientras envía, la respuesta no toca la pantalla', (tester) async {
      servicio.siguiente = sesionPilotoJson(actual: null, terminada: true);
      await montar(tester, const PilotQuestionnaireScreen());
      final puerta = Completer<void>();
      servicio.puerta = puerta.future;
      await tester.tap(find.text('Enviar mis respuestas'));
      await tester.pump();
      GoRouter.of(tester.element(find.byType(PilotQuestionnaireScreen))).go('/login');
      await tester.pumpAndSettle();
      puerta.complete();
      await tester.pumpAndSettle();
      expect(servicio.llamadas.last, 'answers ABC234');
    });
  });

  group('el enlace del QR', () {
    testWidgets('sin el consentimiento firmado entra y lleva a firmarlo', (tester) async {
      servicio.siguiente = sesionPilotoJson(consentida: false);
      await montar(tester, const PilotLinkScreen(token: 'tok-1'), enPrueba: false);
      expect(servicio.llamadas, ['canjear tok-1']);
      expect(find.text('DESTINO /piloto/consentimiento'), findsOneWidget);
    });

    testWidgets('ya firmado lleva al inicio de sesión', (tester) async {
      await montar(tester, const PilotLinkScreen(token: 'tok-1'), enPrueba: false);
      expect(find.text('DESTINO /login'), findsOneWidget);
    });

    testWidgets('mientras entra lo dice', (tester) async {
      final puerta = Completer<void>();
      servicio.puerta = puerta.future;
      cobdPantalla(tester);
      await tester.pumpWidget(cobdApp(
        const PilotLinkScreen(token: 'tok-1'),
        overrides: [pilotServiceProvider.overrideWithValue(servicio)],
        destinos: ['/login', '/otra'],
      ));
      await tester.pump();
      expect(find.text('Entrando a la prueba…'), findsOneWidget);
      // Si se va de la pantalla antes de la respuesta, no lo saca de donde esté
      GoRouter.of(tester.element(find.byType(PilotLinkScreen))).go('/otra');
      await tester.pumpAndSettle();
      puerta.complete();
      await tester.pumpAndSettle();
      expect(find.text('DESTINO /otra'), findsOneWidget);
    });

    testWidgets('usado o vencido ofrece el código y el inicio de sesión', (tester) async {
      servicio.falla = errorPiloto(404, 'Este enlace ya se usó o venció.');
      await montar(tester, const PilotLinkScreen(token: 'tok-1'), enPrueba: false);
      expect(find.text('Este enlace ya se usó o venció.'), findsOneWidget);
      await tester.tap(find.text('Vengo a la prueba piloto'));
      await tester.pumpAndSettle();
      expect(find.text('Código de la prueba'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Ir al inicio de sesión'));
      await tester.pumpAndSettle();
      expect(find.text('DESTINO /login'), findsOneWidget);
    });
  });
}
