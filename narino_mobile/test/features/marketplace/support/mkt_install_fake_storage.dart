import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _channel = MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

/// Reemplaza `flutter_secure_storage` por un mapa en memoria (claves de
/// `StorageUtils`: `jwt_access_token` / `jwt_refresh_token`) y lo devuelve.
Map<String, String> installMktFakeStorage() {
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
      case 'containsKey':
        return storage.containsKey(args['key']);
      default:
        return null;
    }
  });
  return storage;
}
