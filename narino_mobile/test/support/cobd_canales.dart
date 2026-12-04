import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Canales de plataforma simulados: portapapeles, compartir, abrir enlaces y
/// vibración. Guarda lo que la app les pidió para poder comprobarlo.
class CobdCanales {
  CobdCanales(this.tester);

  final WidgetTester tester;

  /// Texto que la app copió al portapapeles (null = nada).
  String? copiado;

  /// Textos compartidos con la hoja del sistema.
  final List<String> compartidos = [];

  /// Enlaces que la app pidió abrir.
  final List<String> abiertos = [];

  /// Vibraciones pedidas.
  int vibraciones = 0;

  /// Qué responde el sistema a "abrir enlace" (false = no se pudo).
  bool puedeAbrir = true;

  void instalar() {
    final m = tester.binding.defaultBinaryMessenger;
    m.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      switch (call.method) {
        case 'Clipboard.setData':
          copiado = (call.arguments as Map)['text'] as String?;
          return null;
        case 'HapticFeedback.vibrate':
          vibraciones++;
          return null;
      }
      return null;
    });
    m.setMockMethodCallHandler(
        const MethodChannel('dev.fluttercommunity.plus/share'), (call) async {
      final args = call.arguments as Map;
      compartidos.add(args['text'] as String? ?? '');
      return call.method == 'shareWithResult' ? 'dev.fluttercommunity.plus/share/unavailable' : null;
    });
    m.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/url_launcher'), (call) async {
      if (call.method == 'launch') {
        abiertos.add((call.arguments as Map)['url'] as String);
        return puedeAbrir;
      }
      if (call.method == 'canLaunch') return puedeAbrir;
      return null;
    });
    addTearDown(() {
      m.setMockMethodCallHandler(SystemChannels.platform, null);
      m.setMockMethodCallHandler(
          const MethodChannel('dev.fluttercommunity.plus/share'), null);
      m.setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/url_launcher'), null);
    });
  }
}
