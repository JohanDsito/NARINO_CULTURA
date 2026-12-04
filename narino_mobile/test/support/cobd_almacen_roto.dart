import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Hace que el llavero seguro (`flutter_secure_storage`) falle siempre, como
/// pasa en Android tras restaurar una copia de seguridad. Solo funciona en
/// archivos de prueba que NO llamen a `setMockInitialValues`.
void cobdRomperAlmacen() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  binding.defaultBinaryMessenger.setMockMethodCallHandler(
    const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
    (call) async => throw PlatformException(code: 'keystore', message: 'roto'),
  );
  addTearDown(() => binding.defaultBinaryMessenger.setMockMethodCallHandler(
      const MethodChannel('plugins.it_nomads.com/flutter_secure_storage'),
      null));
}
