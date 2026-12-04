import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

/// Instala un `flutter_secure_storage` en memoria (lo usa AuthInterceptor y
/// StorageUtils). Devuelve el mapa que hace de almacenamiento.
Map<String, String> installProfileFakeSecureStorage() {
  final storage = <String, String>{};
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_channel, (call) async {
    final args = (call.arguments as Map?)?.cast<String, dynamic>() ?? {};
    switch (call.method) {
      case 'read':
        return storage[args['key']];
      case 'write':
        storage[args['key'] as String] = args['value'] as String;
        return null;
      case 'delete':
        storage.remove(args['key']);
        return null;
      case 'deleteAll':
        storage.clear();
        return null;
      case 'containsKey':
        return storage.containsKey(args['key']);
      case 'readAll':
        return storage;
      default:
        return null;
    }
  });
  return storage;
}
