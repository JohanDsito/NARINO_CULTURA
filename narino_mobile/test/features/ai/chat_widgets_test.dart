import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/features/ai/data/ai_service.dart';
import 'package:narino_cultura/features/ai/presentation/screens/chatbot_screen.dart';
import 'package:narino_cultura/features/ai/presentation/screens/chatbot_screen/bienvenida_chat.dart';
import 'package:narino_cultura/features/ai/presentation/screens/chatbot_screen/burbuja_chat.dart';
import 'package:narino_cultura/features/ai/presentation/screens/chatbot_screen/compositor_chat.dart';
import 'package:narino_cultura/features/ai/presentation/screens/chatbot_screen/mensaje_chat.dart';
import 'package:narino_cultura/features/ai/presentation/screens/chatbot_screen/puntos_escribiendo.dart';
import 'package:narino_cultura/features/ai/presentation/screens/chatbot_screen/texto_asistente.dart';

class _Ai extends AiService {
  final preguntas = <String>[];
  Completer<String>? espera;
  Object? error;

  @override
  Future<String> chat({
    required String mensaje,
    List<Map<String, String>> history = const [],
  }) async {
    preguntas.add(mensaje);
    if (espera != null) return espera!.future;
    if (error != null) throw error!;
    return 'Respuesta a: $mensaje';
  }
}

Widget _app(Widget home) =>
    MaterialApp(theme: AppTheme.light, home: Scaffold(body: home));

/// Los tramos de texto (con texto propio) de un RichText.
List<TextSpan> _hojas(RichText r) {
  final out = <TextSpan>[];
  r.text.visitChildren((s) {
    if (s is TextSpan && s.text != null) out.add(s);
    return true;
  });
  return out;
}

void main() {
  group('TextoAsistente', () {
    testWidgets('negrita con ** y viñetas con *, - y •', (tester) async {
      await tester.pumpWidget(_app(const SingleChildScrollView(
        child: TextoAsistente('Hola **mundo**\n* uno\n- dos\n• tres'),
      )));
      expect(find.textContaining('**', findRichText: true), findsNothing);
      expect(find.text('•'), findsNWidgets(3));
      expect(find.textContaining('uno', findRichText: true), findsOneWidget);
      // La palabra entre ** va en negrita.
      final spans = _hojas(tester.widget<RichText>(
          find.textContaining('Hola', findRichText: true).first));
      expect(spans.first.text, 'Hola ');
      expect(spans.first.style!.fontWeight, isNot(FontWeight.w700));
      expect(spans[1].text, 'mundo');
      expect(spans[1].style!.fontWeight, FontWeight.w700);
    });

    testWidgets('listas numeradas conservan su número', (tester) async {
      await tester.pumpWidget(_app(const SingleChildScrollView(
          child: TextoAsistente('1. primero\n2. segundo'))));
      expect(find.text('1.'), findsOneWidget);
      expect(find.text('2.'), findsOneWidget);
    });

    testWidgets('los títulos # van en negrita sin la marca', (tester) async {
      await tester.pumpWidget(_app(
          const SingleChildScrollView(child: TextoAsistente('## Título'))));
      expect(find.textContaining('#', findRichText: true), findsNothing);
      final spans = _hojas(tester
          .widget<RichText>(find.textContaining('Título', findRichText: true)));
      expect(spans.single.text, 'Título');
      expect(spans.single.style!.fontWeight, FontWeight.w700);
    });

    testWidgets('las líneas en blanco separan párrafos', (tester) async {
      await tester.pumpWidget(_app(
          const SingleChildScrollView(child: TextoAsistente('Uno\n\n\nDos'))));
      expect(find.textContaining('Uno', findRichText: true), findsOneWidget);
      expect(find.textContaining('Dos', findRichText: true), findsOneWidget);
    });
  });

  group('PuntosEscribiendo', () {
    testWidgets('tres puntos con etiqueta para lectores de pantalla',
        (tester) async {
      await tester.pumpWidget(_app(const Center(child: PuntosEscribiendo())));
      expect(find.bySemanticsLabel('El asistente está escribiendo'),
          findsOneWidget);
      final antes = tester.getTopLeft(find
          .descendant(
              of: find.byType(PuntosEscribiendo),
              matching: find.byType(Container))
          .first);
      await tester.pump(const Duration(milliseconds: 300));
      final despues = tester.getTopLeft(find
          .descendant(
              of: find.byType(PuntosEscribiendo),
              matching: find.byType(Container))
          .first);
      expect(despues, isNot(antes), reason: 'los puntos rebotan');
    });
  });

  group('BurbujaChat', () {
    Widget burbuja(MensajeChat m,
            {bool avatar = true, VoidCallback? reintentar}) =>
        _app(SingleChildScrollView(
          child: BurbujaChat(m: m, conAvatar: avatar, onReintentar: reintentar),
        ));

    testWidgets('mensaje del usuario alineado a la derecha y seleccionable',
        (tester) async {
      await tester.pumpWidget(burbuja(MensajeChat.usuario('Hola')));
      expect(find.byType(SelectableText), findsOneWidget);
      expect(find.text('Hola'), findsOneWidget);
    });

    testWidgets('el bot escribiendo muestra los puntos', (tester) async {
      await tester.pumpWidget(burbuja(MensajeChat.bot('x')));
      expect(find.byType(PuntosEscribiendo), findsOneWidget);
    });

    testWidgets('respuesta lista: mantener pulsado copia el texto',
        (tester) async {
      String? copiado;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copiado = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });
      addTearDown(() => TestDefaultBinaryMessengerBinding
          .instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null));
      final m = MensajeChat.bot('x')
        ..texto = 'Contenido'
        ..estado = EstadoMensaje.listo;
      await tester.pumpWidget(burbuja(m));
      await tester
          .longPress(find.textContaining('Contenido', findRichText: true));
      await tester.pump();
      expect(copiado, 'Contenido');
      expect(find.text('Respuesta copiada'), findsOneWidget);
    });

    testWidgets('mantener pulsado un error no copia nada', (tester) async {
      final m = MensajeChat.bot('x')
        ..texto = 'Falló'
        ..estado = EstadoMensaje.error;
      await tester.pumpWidget(burbuja(m));
      await tester.longPress(find.text('Falló'));
      await tester.pump();
      expect(find.text('Respuesta copiada'), findsNothing);
    });

    testWidgets('error con reintento muestra el botón y lo dispara',
        (tester) async {
      var n = 0;
      final m = MensajeChat.bot('x')
        ..texto = 'Falló'
        ..estado = EstadoMensaje.error;
      await tester.pumpWidget(burbuja(m, reintentar: () => n++));
      await tester.tap(find.text('Reintentar'));
      expect(n, 1);
    });

    testWidgets('error sin reintento no muestra el botón', (tester) async {
      final m = MensajeChat.bot('x')
        ..texto = 'Falló'
        ..estado = EstadoMensaje.error;
      await tester.pumpWidget(burbuja(m));
      expect(find.text('Reintentar'), findsNothing);
    });

    testWidgets('sin avatar deja el hueco vacío', (tester) async {
      final m = MensajeChat.bot('x')
        ..texto = 'a'
        ..estado = EstadoMensaje.listo;
      await tester.pumpWidget(burbuja(m, avatar: false));
      expect(find.byIcon(Icons.auto_awesome_rounded), findsNothing);
      await tester.pumpWidget(burbuja(m));
      expect(find.byIcon(Icons.auto_awesome_rounded), findsOneWidget);
    });
  });

  group('CompositorChat', () {
    Future<void> montar(
      WidgetTester tester,
      TextEditingController ctrl, {
      bool enviando = false,
      VoidCallback? onEnviar,
    }) =>
        tester.pumpWidget(_app(Column(children: [
          const Spacer(),
          CompositorChat(
              ctrl: ctrl, enviando: enviando, onEnviar: onEnviar ?? () {}),
        ])));

    testWidgets('el botón Enviar solo funciona con texto', (tester) async {
      var n = 0;
      final ctrl = TextEditingController();
      await montar(tester, ctrl, onEnviar: () => n++);
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      expect(n, 0);
      await tester.enterText(find.byType(TextField), 'Hola');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      expect(n, 1);
    });

    testWidgets('con solo espacios no se puede enviar', (tester) async {
      var n = 0;
      final ctrl = TextEditingController();
      await montar(tester, ctrl, onEnviar: () => n++);
      await tester.enterText(find.byType(TextField), '    ');
      await tester.pump();
      await tester.tap(find.byIcon(Icons.arrow_upward_rounded));
      expect(n, 0);
    });

    testWidgets('mientras envía muestra el indicador y bloquea',
        (tester) async {
      var n = 0;
      final ctrl = TextEditingController(text: 'Hola');
      await montar(tester, ctrl, enviando: true, onEnviar: () => n++);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.tap(find.byType(CircularProgressIndicator));
      expect(n, 0);
    });

    testWidgets('enviar desde el teclado avisa', (tester) async {
      var n = 0;
      await montar(tester, TextEditingController(), onEnviar: () => n++);
      await tester.enterText(find.byType(TextField), 'Hola');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      expect(n, 1);
    });

    testWidgets('cerca del límite muestra el contador de caracteres',
        (tester) async {
      final ctrl = TextEditingController();
      await montar(tester, ctrl);
      await tester.enterText(find.byType(TextField), 'a' * 100);
      await tester.pump();
      expect(find.text('100/500'), findsNothing);
      await tester.enterText(find.byType(TextField), 'a' * 430);
      await tester.pump();
      expect(find.text('430/500'), findsOneWidget);
    });

    testWidgets('el límite de 500 caracteres se respeta', (tester) async {
      final ctrl = TextEditingController();
      await montar(tester, ctrl);
      await tester.enterText(find.byType(TextField), 'a' * 600);
      await tester.pump();
      expect(ctrl.text.length, 500);
    });
  });

  group('BienvenidaChat', () {
    testWidgets('las cuatro sugerencias envían su pregunta', (tester) async {
      tester.view.physicalSize = const Size(360, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final enviadas = <String>[];
      await tester.pumpWidget(_app(BienvenidaChat(onSugerencia: enviadas.add)));
      expect(find.text('¡Hola! Soy tu guía cultural'), findsOneWidget);
      for (final t in ['El Carnaval', 'Música', 'Artesanía', 'Eventos']) {
        await tester.tap(find.text(t));
      }
      expect(enviadas, hasLength(4));
      expect(enviadas.first, contains('Carnaval de Negros y Blancos'));
      expect(enviadas.last, contains('eventos culturales'));
    });
  });

  group('ChatbotScreen', () {
    Future<_Ai> abrir(WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final ai = _Ai();
      await tester.pumpWidget(
          MaterialApp(theme: AppTheme.light, home: ChatbotScreen(service: ai)));
      return ai;
    }

    Future<void> escribir(WidgetTester tester, String texto) async {
      await tester.enterText(find.byType(TextField), texto);
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    testWidgets('al inicio muestra la bienvenida y no la acción de nueva',
        (tester) async {
      await abrir(tester);
      expect(find.text('¡Hola! Soy tu guía cultural'), findsOneWidget);
      expect(find.byTooltip('Nueva conversación'), findsNothing);
      expect(find.text('Arte, música y eventos de Nariño'), findsOneWidget);
    });

    testWidgets('tocar una sugerencia envía esa pregunta', (tester) async {
      final ai = await abrir(tester);
      await tester.tap(find.text('Música'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(ai.preguntas.single, contains('música andina'));
      expect(find.textContaining('Respuesta a:', findRichText: true),
          findsOneWidget);
    });

    testWidgets('un mensaje vacío no se envía', (tester) async {
      final ai = await abrir(tester);
      await escribir(tester, '   ');
      expect(ai.preguntas, isEmpty);
    });

    testWidgets('mientras responde dice "Escribiendo…" y no admite otro envío',
        (tester) async {
      final ai = await abrir(tester);
      ai.espera = Completer();
      await escribir(tester, 'Primera');
      expect(find.text('Escribiendo…'), findsOneWidget);
      expect(find.byType(PuntosEscribiendo), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'Segunda');
      await tester.testTextInput.receiveAction(TextInputAction.send);
      await tester.pump();
      expect(ai.preguntas, ['Primera']);
      expect(find.byTooltip('Nueva conversación'), findsOneWidget);
      ai.espera!.complete('Listo');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Escribiendo…'), findsNothing);
      expect(find.text('Arte, música y eventos de Nariño'), findsOneWidget);
    });

    testWidgets('Nueva conversación borra mensajes e historial',
        (tester) async {
      final ai = await abrir(tester);
      await escribir(tester, 'Hola');
      expect(find.text('Hola'), findsOneWidget);
      await tester.tap(find.byTooltip('Nueva conversación'));
      await tester.pump();
      expect(find.text('Hola'), findsNothing);
      expect(find.text('¡Hola! Soy tu guía cultural'), findsOneWidget);
      await escribir(tester, 'Otra');
      expect(ai.preguntas, ['Hola', 'Otra']);
    });

    testWidgets(
        'un error que no es de formato se muestra como texto y se reintenta',
        (tester) async {
      final ai = await abrir(tester);
      ai.error = StateError('boom');
      await escribir(tester, 'Hola');
      expect(find.textContaining('boom'), findsOneWidget);
      ai.error = null;
      await tester.tap(find.text('Reintentar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Reintentar'), findsNothing);
      expect(ai.preguntas, ['Hola', 'Hola']);
      expect(find.textContaining('Respuesta a: Hola', findRichText: true),
          findsOneWidget);
    });

    testWidgets('cerrar la pantalla con una respuesta pendiente no falla',
        (tester) async {
      final ai = await abrir(tester);
      ai.espera = Completer();
      await escribir(tester, 'Hola');
      await tester.pumpWidget(const SizedBox());
      ai.espera!.complete('tarde');
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('cerrar la pantalla con una respuesta que falla no falla',
        (tester) async {
      final ai = await abrir(tester);
      ai.espera = Completer();
      await escribir(tester, 'Hola');
      await tester.pumpWidget(const SizedBox());
      ai.espera!.completeError(Exception('sin red'));
      await tester.pump();
      expect(tester.takeException(), isNull);
    });

    testWidgets('sin servicio inyectado usa el AiService real', (tester) async {
      await tester.pumpWidget(
          MaterialApp(theme: AppTheme.light, home: const ChatbotScreen()));
      expect(find.text('Asistente cultural'), findsOneWidget);
    });
  });
}
