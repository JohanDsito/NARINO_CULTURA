import '../constants/limites.dart';
import 'tipo_real.dart';

const _mb = 1024 * 1024;

/// Lo que admite un campo de subida, con las reglas del backend (`utils/media.py`): los tipos, el tope y los
/// mensajes, que son los mismos del servidor. La app avisa antes de subir; el servidor vuelve a revisar.
class ReglaDeArchivo {
  const ReglaDeArchivo._({
    required this.tipos,
    required this.topeMb,
    required this.mensajeTipo,
    required this.mensajeTope,
  });

  /// Tipos MIME separados por comas, como el `accept` de la web.
  final String tipos;
  final int topeMb;
  final String mensajeTipo;
  final String mensajeTope;

  /// Foto de una obra o de un perfil.
  static const imagen = ReglaDeArchivo._(
    tipos: Limites.subidaTiposImagen,
    topeMb: Limites.subidaTopeImagenMb,
    mensajeTipo: Limites.subidaMensajeTipoImagen,
    mensajeTope: Limites.subidaMensajeTopeImagen,
  );

  /// Afiche de un evento.
  static const afiche = ReglaDeArchivo._(
    tipos: Limites.subidaTiposImagen,
    topeMb: Limites.subidaTopeAficheMb,
    mensajeTipo: Limites.subidaMensajeTipoAfiche,
    mensajeTope: Limites.subidaMensajeTopeAfiche,
  );

  /// Video del portafolio.
  static const video = ReglaDeArchivo._(
    tipos: Limites.subidaTiposVideo,
    topeMb: Limites.subidaTopeVideoMb,
    mensajeTipo: Limites.subidaMensajeTipoPortafolio,
    mensajeTope: Limites.subidaMensajeTopeVideo,
  );

  /// Error del archivo, con el mismo texto que daría el backend, o `null` si se puede subir.
  ///
  /// Como en el backend: con una sola regla el peso se revisa primero; con varias (el portafolio) primero se
  /// reconoce el tipo por los bytes y después se aplica su tope, y [mensajeTipo] dice qué se admite.
  static String? errorDe(List<int> bytes, List<ReglaDeArchivo> reglas,
      {String? mensajeTipo}) {
    if (reglas.length == 1 && bytes.length > reglas.single.topeMb * _mb) {
      return reglas.single.mensajeTope;
    }
    final tipo = tipoReal(bytes);
    final regla =
        reglas.where((r) => r.tipos.split(',').contains(tipo)).firstOrNull;
    if (regla == null) return mensajeTipo ?? reglas.first.mensajeTipo;
    return bytes.length > regla.topeMb * _mb ? regla.mensajeTope : null;
  }
}
