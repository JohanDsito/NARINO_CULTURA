import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Ruta de una foto falsa con el separador del sistema: así `XFile.name` da solo el nombre también en Windows.
String fotoFalsa(String nombre) => ['', 'fotos', nombre].join(Platform.pathSeparator);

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
