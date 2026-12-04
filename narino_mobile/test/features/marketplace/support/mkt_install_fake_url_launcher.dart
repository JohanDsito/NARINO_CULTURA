import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _channel = MethodChannel('plugins.flutter.io/url_launcher');

/// Sustituye `url_launcher` por un doble: no abre nada. Devuelve la lista de
/// URL que la app intentó abrir; [abre] decide si "se pudo" abrir (`false`
/// simula que no hay navegador).
List<String> installMktFakeUrlLauncher({bool abre = true}) {
  final abiertas = <String>[];
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_channel, (call) async {
    switch (call.method) {
      case 'canLaunch':
        return abre;
      case 'launch':
        abiertas.add((call.arguments as Map)['url'] as String);
        return abre;
      default:
        return null;
    }
  });
  return abiertas;
}
