import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _channel = MethodChannel('plugins.flutter.io/image_picker');

/// Simula `image_picker`: devuelve [imagePath] / [videoPath] (o `null` si el
/// usuario cancela). Devuelve las llamadas recibidas para poder verificarlas.
List<MethodCall> installProfileFakeImagePicker({
  String? imagePath,
  String? videoPath,
}) {
  final calls = <MethodCall>[];
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_channel, (call) async {
    calls.add(call);
    switch (call.method) {
      case 'pickImage':
        return imagePath;
      case 'pickVideo':
        return videoPath;
      default:
        return null;
    }
  });
  addTearDown(() => TestDefaultBinaryMessengerBinding
      .instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_channel, null));
  return calls;
}
