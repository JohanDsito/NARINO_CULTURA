import '../../../core/archivos/regla_de_archivo.dart';
import '../../../core/constants/limites.dart';

/// Lo que el backend acepta en «Fotos y videos»: fotos de hasta 10 MB y videos de hasta 50 MB, reconocidos por sus
/// bytes. El servidor vuelve a revisar el archivo; aquí se avisa antes de gastar datos subiéndolo.
///
/// Error del archivo elegido, con el mismo texto del backend, o `null` si se puede subir.
String? errorArchivoPortafolio(List<int> bytes) => ReglaDeArchivo.errorDe(
      bytes,
      const [ReglaDeArchivo.imagen, ReglaDeArchivo.video],
      mensajeTipo: Limites.subidaMensajeTipoPortafolio,
    );
