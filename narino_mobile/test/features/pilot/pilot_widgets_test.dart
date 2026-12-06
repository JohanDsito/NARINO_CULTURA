import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/features/pilot/presentation/providers/pilot_provider.dart';
import 'package:narino_cultura/features/pilot/presentation/widgets/pilot_frame.dart';
import 'package:narino_cultura/features/pilot/presentation/widgets/pilot_join_dialog.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';

import '../../support/pilot_falso.dart';

void main() {
  late PilotServiceFalso servicio;
  late List<String> rutas;

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    servicio = PilotServiceFalso();
    rutas = [];
  });

  Future<void> montar(WidgetTester tester) async {
    await tester.pumpWidget(ProviderScope(
      overrides: [
        pilotServiceProvider.overrideWithValue(servicio),
        pilotNavegarProvider.overrideWithValue(rutas.add),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => PilotFrame(child: child!),
        home: Scaffold(
          body: Builder(
            builder: (context) => Column(
              children: [
                TextButton(onPressed: () => PilotJoinDialog.abrir(context), child: const Text('PANTALLA')),
                const TextField(key: ValueKey('nota')),
              ],
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  /// Entra a la prueba desde el diálogo, con la sesión que [servicio] tenga preparada.
  Future<void> entrar(WidgetTester tester) async {
    await tester.tap(find.text('PANTALLA'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Código de la prueba'), 'abc234');
    await tester.tap(find.text('Entrar'));
    await tester.pump();
    await tester.pump();
    // Deja terminar el cierre del diálogo (con una tarea en curso hay relojes y no se puede asentar)
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('al entrar y salir del modo piloto la pantalla abierta conserva lo escrito', (tester) async {
    servicio.siguiente = sesionPilotoJson(actual: null, terminada: true, respondida: true);
    await montar(tester);
    await tester.enterText(find.byKey(const ValueKey('nota')), 'lo que iba escribiendo');
    await entrar(tester);
    await tester.pumpAndSettle();
    expect(find.text('Prueba piloto P01'), findsOneWidget);
    expect(find.text('lo que iba escribiendo'), findsOneWidget);
    await tester.tap(find.text('Salir del modo piloto'));
    await tester.pumpAndSettle();
    expect(find.text('lo que iba escribiendo'), findsOneWidget);
  });

  testWidgets('fuera de una prueba no hay franja', (tester) async {
    await montar(tester);
    expect(find.textContaining('Prueba piloto'), findsNothing);
    expect(find.text('PANTALLA'), findsOneWidget);
  });

  group('el código de ingreso', () {
    testWidgets('vacío no hace nada y Cancelar cierra', (tester) async {
      await montar(tester);
      await tester.tap(find.text('PANTALLA'));
      await tester.pumpAndSettle();
      expect(find.text('Te lo da quien te acompaña.'), findsOneWidget);
      await tester.tap(find.text('Entrar'));
      await tester.pump();
      expect(servicio.llamadas, isEmpty);
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    });

    testWidgets('uno que no sirve muestra el motivo y el dialogo sigue abierto', (tester) async {
      servicio.falla = errorPiloto(404, 'El código de la prueba no es válido o ya venció.');
      await montar(tester);
      await entrar(tester);
      expect(find.text('El código de la prueba no es válido o ya venció.'), findsOneWidget);
      expect(find.byType(AlertDialog), findsOneWidget);
    });

    testWidgets('el correcto cierra el diálogo y muestra la primera tarea con su instrucción', (tester) async {
      await montar(tester);
      await entrar(tester);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Prueba piloto · Tarea 1 de 2'), findsOneWidget);
      expect(find.text('Registrarse y verificar la cuenta'), findsOneWidget);
      expect(find.text('Instrucción de T1.'), findsOneWidget);
      expect(rutas, isEmpty);
    });

    testWidgets('sin el consentimiento firmado lleva a firmarlo', (tester) async {
      servicio.siguiente = sesionPilotoJson(consentida: false);
      await montar(tester);
      await entrar(tester);
      await tester.pumpAndSettle();
      expect(rutas, ['/piloto/consentimiento']);
    });

    testWidgets('enviar con el teclado también entra', (tester) async {
      await montar(tester);
      await tester.tap(find.text('PANTALLA'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'Código de la prueba'), 'abc234');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(servicio.llamadas, ['ver ABC234']);
    });
  });

  group('la franja', () {
    testWidgets('Empezar arranca la tarea y muestra su tiempo', (tester) async {
      await montar(tester);
      await entrar(tester);
      await tester.pumpAndSettle();
      servicio.siguiente = sesionPilotoJson(estados: {'T1': 'en_curso'});
      await tester.tap(find.text('Empezar'));
      await tester.pump();
      await tester.pump();
      expect(servicio.llamadas.last, 'start ABC234');
      expect(find.textContaining('de 4:00'), findsOneWidget);
      // La instrucción se oculta para dejar ver la pantalla; se puede volver a ver
      expect(find.text('Instrucción de T1.'), findsNothing);
      await tester.tap(find.text('Ver la instrucción'));
      await tester.pump();
      expect(find.text('Instrucción de T1.'), findsOneWidget);
      await tester.tap(find.text('Ocultar la instrucción'));
      await tester.pump();
      expect(find.text('Instrucción de T1.'), findsNothing);
      // El reloj avanza solo
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('Necesito ayuda cuenta y No pude pide confirmar', (tester) async {
      servicio.siguiente = sesionPilotoJson(estados: {'T1': 'en_curso'});
      await montar(tester);
      await entrar(tester);
      servicio.siguiente = sesionPilotoJson(estados: {'T1': 'en_curso'}, ayudas: 1);
      await tester.tap(find.text('Necesito ayuda'));
      await tester.pump();
      await tester.pump();
      expect(servicio.llamadas.last, 'help ABC234');
      expect(find.text('Necesito ayuda (1)'), findsOneWidget);

      await tester.tap(find.text('No pude'));
      await tester.pump();
      expect(find.text('¿Pasar a la siguiente tarea?'), findsOneWidget);
      await tester.tap(find.text('Seguir intentando'));
      await tester.pump();
      expect(find.text('¿Pasar a la siguiente tarea?'), findsNothing);

      await tester.tap(find.text('No pude'));
      await tester.pump();
      servicio.siguiente = sesionPilotoJson(actual: 'T4', estados: {'T1': 'no_pudo'});
      await tester.tap(find.text('Sí, no pude'));
      await tester.pump();
      await tester.pump();
      expect(servicio.llamadas.last, 'give-up ABC234');
      // Pasa a la siguiente tarea, sin la confirmación de la anterior
      expect(find.text('Prueba piloto · Tarea 2 de 2'), findsOneWidget);
      expect(find.text('¿Pasar a la siguiente tarea?'), findsNothing);
      expect(find.text('Empezar'), findsOneWidget);
    });

    testWidgets('6-dic: «Tarea finalizada, siguiente» pasa si se cumplió; si no, dice qué falta y deja pasar',
        (tester) async {
      servicio.siguiente = sesionPilotoJson(estados: {'T1': 'en_curso'});
      await montar(tester);
      await entrar(tester);

      // La plataforma no la encuentra hecha: dice qué falta y pregunta
      servicio.falla = errorPiloto(409, 'Todavía no vemos la tarea terminada. La cuenta todavía no está verificada.');
      await tester.tap(find.text('Tarea finalizada, siguiente'));
      await tester.pump();
      await tester.pump();
      expect(servicio.llamadas.last, 'finish ABC234');
      expect(find.textContaining('La cuenta todavía no está verificada.'), findsOneWidget);
      expect(find.text('¿Pasar a la siguiente tarea?'), findsOneWidget);
      expect(find.text('Pasar a la siguiente'), findsOneWidget);
      await tester.tap(find.text('Seguir intentando'));
      await tester.pump();

      // Ya hecha: pasa a la siguiente tarea
      servicio
        ..falla = null
        ..siguiente = sesionPilotoJson(actual: 'T4', estados: {'T1': 'terminada'});
      await tester.tap(find.text('Tarea finalizada, siguiente'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Prueba piloto · Tarea 2 de 2'), findsOneWidget);
      expect(find.text('Empezar'), findsOneWidget);
    });

    testWidgets('mientras un botón va al servidor, los otros esperan', (tester) async {
      await montar(tester);
      await entrar(tester);
      await tester.pumpAndSettle();
      final puerta = Completer<void>();
      servicio.puerta = puerta.future;
      await tester.tap(find.text('Empezar'));
      await tester.pump();
      expect(tester.widget<NcPrimaryButton>(find.widgetWithText(NcPrimaryButton, 'Empezar')).onPressed, isNull);
      servicio.siguiente = sesionPilotoJson(estados: {'T1': 'en_curso'});
      puerta.complete();
      await tester.pump();
      await tester.pump();

      final otra = Completer<void>();
      servicio.puerta = otra.future;
      await tester.tap(find.text('Necesito ayuda'));
      await tester.pump();
      expect(tester.widget<NcSecondaryButton>(find.widgetWithText(NcSecondaryButton, 'Necesito ayuda')).onPressed,
          isNull);
      await tester.tap(find.text('No pude'));
      await tester.pump();
      expect(tester.widget<TextButton>(find.widgetWithText(TextButton, 'Sí, no pude')).onPressed, isNull);
      otra.complete();
      await tester.pump();
      await tester.pump();
      expect(tester.widget<TextButton>(find.widgetWithText(TextButton, 'Sí, no pude')).onPressed, isNotNull);
      expect(servicio.llamadas.skip(1), ['start ABC234', 'help ABC234']);
    });

    testWidgets('pasado el máximo avisa que se acabó el tiempo', (tester) async {
      servicio.siguiente = sesionPilotoJson(estados: {'T1': 'en_curso'}, inicio: '2026-12-02T14:00:00Z');
      await montar(tester);
      await entrar(tester);
      expect(find.text('Se acabó el tiempo'), findsOneWidget);
    });

    testWidgets('un error del backend se muestra en la franja', (tester) async {
      servicio.siguiente = sesionPilotoJson(estados: {'T1': 'en_curso'});
      await montar(tester);
      await entrar(tester);
      servicio.falla = errorPiloto(409, 'No hay una tarea en curso.');
      await tester.tap(find.text('Necesito ayuda'));
      await tester.pump();
      await tester.pump();
      expect(find.text('No hay una tarea en curso.'), findsOneWidget);
    });

    testWidgets('antes de la T1 pide firmar el consentimiento', (tester) async {
      servicio.siguiente = sesionPilotoJson(consentida: false);
      await montar(tester);
      await entrar(tester);
      await tester.pumpAndSettle();
      expect(find.text('Prueba piloto P01'), findsOneWidget);
      expect(find.text('Empezar'), findsNothing);
      expect(find.text('Antes de empezar, lea y firme el consentimiento informado.'), findsOneWidget);
      rutas.clear();
      await tester.tap(find.text('Leer y firmar'));
      expect(rutas, ['/piloto/consentimiento']);
    });

    testWidgets('al terminar las tareas lleva al cuestionario', (tester) async {
      servicio.siguiente = sesionPilotoJson(actual: null, terminada: true);
      await montar(tester);
      await entrar(tester);
      await tester.pumpAndSettle();
      expect(find.text('Terminaste las tareas. Ahora responde el cuestionario: son unos minutos.'), findsOneWidget);
      await tester.tap(find.text('Responder el cuestionario'));
      expect(rutas, ['/piloto/cuestionario']);
    });

    testWidgets('con el cuestionario respondido agradece y deja salir del modo piloto', (tester) async {
      servicio.siguiente = sesionPilotoJson(actual: null, terminada: true, respondida: true);
      await montar(tester);
      await entrar(tester);
      await tester.pumpAndSettle();
      expect(find.text('Prueba piloto P01'), findsOneWidget);
      expect(find.text('Terminaste la prueba. ¡Gracias por participar!'), findsOneWidget);
      await tester.tap(find.text('Salir del modo piloto'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Prueba piloto'), findsNothing);
    });
  });
  group('«Datos para esta tarea» (V-0036)', () {
    const canal = MethodChannel('plugins.flutter.io/url_launcher');
    late List<String> abiertas;
    late bool abre;

    setUp(() {
      abiertas = [];
      abre = true;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(canal, (call) async {
        if (call.method == 'launch') {
          abiertas.add((call.arguments as Map)['url'] as String);
          return abre;
        }
        return true;
      });
    });
    tearDown(() =>
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(canal, null));

    Future<void> tocar(WidgetTester tester, String texto) async {
      await tester.ensureVisible(find.text(texto));
      await tester.tap(find.text(texto));
      await tester.pump();
      await tester.pump();
    }

    testWidgets('antes de empezar se ven bajo la instrucción, con el pago de prueba y la obra', (tester) async {
      servicio.siguiente = sesionPilotoJson(datos: {'T1': datosT5Json()});
      await montar(tester);
      await entrar(tester);
      await tester.pumpAndSettle();
      expect(find.text('Instrucción de T1.'), findsOneWidget);
      expect(find.text('Datos para esta tarea'), findsOneWidget);
      expect(find.textContaining('Cuy de barro', findRichText: true), findsOneWidget);
      expect(find.text('Pago de prueba: no se cobra dinero real'), findsOneWidget);
      expect(find.textContaining('4242 4242 4242 4242', findRichText: true), findsOneWidget);
      expect(find.text('Wompi se abre en otra página, donde no ves estos datos.'), findsOneWidget);
      expect(find.textContaining('¡Pago confirmado!'), findsOneWidget);
      // La obra se abre en la app, con su ruta
      await tocar(tester, 'Ver la obra');
      expect(rutas, ['/artworks/obra-1']);
    });

    testWidgets('con la tarea en curso siguen a la vista, aunque la instrucción se oculte', (tester) async {
      servicio.siguiente = sesionPilotoJson(estados: {'T1': 'en_curso'}, datos: {'T1': datosT5Json()});
      await montar(tester);
      await entrar(tester);
      expect(find.text('Instrucción de T1.'), findsNothing);
      expect(find.text('Datos para esta tarea'), findsOneWidget);
      expect(find.textContaining('Cuy de barro', findRichText: true), findsOneWidget);
    });

    testWidgets('la T1 y la T2 no traen datos: no hay recuadro', (tester) async {
      servicio.siguiente = sesionPilotoJson();
      await montar(tester);
      await entrar(tester);
      await tester.pumpAndSettle();
      expect(find.text('Datos para esta tarea'), findsNothing);
    });

    testWidgets('el material de ejemplo se abre en el navegador, solo si es http(s), y avisa si no se pudo',
        (tester) async {
      servicio.siguiente = sesionPilotoJson(datos: {
        'T1': {
          'items': [],
          'notes': ['Usa una foto de tu galería.'],
          'payment': null,
          'links': [
            {'label': 'Imagen de ejemplo 1', 'url': 'https://narinocultura.uk/material-piloto/obra-ejemplo-1.jpg'},
            {'label': 'Peligroso', 'url': 'javascript:alert(1)'},
          ],
          // Una pantalla que no es de la app no se ofrece
          'page': {'label': 'Ver la obra', 'path': '//otro.sitio/artworks/1'},
        },
      });
      await montar(tester);
      await entrar(tester);
      await tester.pumpAndSettle();
      expect(find.text('Usa una foto de tu galería.'), findsOneWidget);
      expect(find.text('Peligroso'), findsNothing);
      expect(find.text('Ver la obra'), findsNothing);
      await tocar(tester, 'Imagen de ejemplo 1');
      expect(abiertas, ['https://narinocultura.uk/material-piloto/obra-ejemplo-1.jpg']);
      expect(find.text('No se pudo abrir el enlace.'), findsNothing);

      abre = false;
      await tocar(tester, 'Imagen de ejemplo 1');
      expect(find.text('No se pudo abrir el enlace.'), findsOneWidget);
    });
  });
}
