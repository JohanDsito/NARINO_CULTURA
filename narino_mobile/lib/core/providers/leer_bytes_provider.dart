import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

/// Lee los bytes de la foto elegida, para revisar su formato y su peso antes de subirla. Va en un provider para poder
/// cambiarlo en las pruebas (leer del disco necesita el reloj real).
final leerBytesProvider = Provider<Future<Uint8List> Function(XFile)>(
    (ref) => (foto) => foto.readAsBytes());
