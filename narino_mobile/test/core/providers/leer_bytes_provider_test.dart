import 'dart:io';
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

  test('archivoParaSubirProvider arma la parte con la foto del disco y su nombre', () async {
    final dir = Directory.systemTemp.createTempSync('nc_subir_');
    addTearDown(() => dir.deleteSync(recursive: true));
    final foto = File('${dir.path}/portada.png')..writeAsBytesSync([1, 2, 3, 4]);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final parte = await c.read(archivoParaSubirProvider)(XFile(foto.path, name: 'portada.png'));
    expect((parte.filename, parte.length), ('portada.png', 4));
  });
}
