import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

/// Lee los bytes de la foto elegida, para revisar su formato y su peso antes de subirla. Va en un provider para poder
/// cambiarlo en las pruebas (leer del disco necesita el reloj real).
final leerBytesProvider = Provider<Future<Uint8List> Function(XFile)>(
    (ref) => (foto) => foto.readAsBytes());

/// Arma la parte del formulario con la foto elegida, para subirla. También lee del disco: en las pruebas se cambia por
/// una que no lo toca, y así no hay que esperar a ciegas al reloj real.
final archivoParaSubirProvider = Provider<Future<MultipartFile> Function(XFile)>(
    (ref) => (foto) => MultipartFile.fromFile(foto.path, filename: foto.name));
