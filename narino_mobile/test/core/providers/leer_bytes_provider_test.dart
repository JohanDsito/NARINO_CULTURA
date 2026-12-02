import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:narino_cultura/core/providers/leer_bytes_provider.dart';

void main() {
  test('leerBytesProvider lee la foto elegida', () async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final bytes = await c.read(leerBytesProvider)(XFile.fromData(Uint8List.fromList([1, 2, 3]), name: 'a.png'));
    expect(bytes, [1, 2, 3]);
  });
}
