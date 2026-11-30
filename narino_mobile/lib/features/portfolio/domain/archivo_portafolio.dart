/// Lo que el backend acepta en «Fotos y videos»: fotos de hasta 10 MB y videos de hasta 50 MB. El servidor vuelve
/// a revisar el archivo; aquí se avisa antes de gastar datos subiéndolo.
const _mb = 1024 * 1024;

/// Error del archivo elegido, con el mismo texto del backend, o `null` si se puede subir.
String? errorArchivoPortafolio({required bool esVideo, required int bytes}) {
  if (esVideo) {
    return bytes > 50 * _mb ? 'El video no puede pesar más de 50 MB.' : null;
  }
  return bytes > 10 * _mb ? 'La imagen no puede pesar más de 10 MB.' : null;
}
