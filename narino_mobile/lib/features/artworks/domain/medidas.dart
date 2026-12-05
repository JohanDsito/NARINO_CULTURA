// Medidas de la obra para el envío (V-0037), con las reglas de la web (`utils/medidas.ts`). Son opcionales:
// `DecimalField(max_digits=6)` con un decimal los centímetros (hasta 99999,9) y dos el peso (hasta 9999,99). Se
// aceptan con coma o con punto.

final _cm = RegExp(r'^\d{1,5}([.,]\d)?$');
final _kg = RegExp(r'^\d{1,4}([.,]\d{1,2})?$');

const mensajeCentimetros = 'Escribe los centímetros con un decimal como máximo (ej.: 60 o 60,5).';
const mensajeKilos = 'Escribe los kilos con dos decimales como máximo (ej.: 2 o 2,35).';
const mensajeMayorQueCero = 'Debe ser mayor que 0.';

String? _error(String? valor, RegExp formato, String mensaje) {
  final v = valor?.trim() ?? '';
  if (v.isEmpty) return null;
  if (!formato.hasMatch(v)) return mensaje;
  return double.parse(v.replaceAll(',', '.')) > 0 ? null : mensajeMayorQueCero;
}

/// Error de un campo en centímetros (alto, ancho, fondo); `null` si está bien o vacío.
String? errorDeCentimetros(String? valor) => _error(valor, _cm, mensajeCentimetros);

/// Error del peso en kilos; `null` si está bien o vacío.
String? errorDeKilos(String? valor) => _error(valor, _kg, mensajeKilos);

/// 60.0 → «60»; 2.35 → «2,35»: como la persona la escribiría. Sin medida, vacío.
String medidaATexto(double? valor) {
  if (valor == null) return '';
  final texto = valor == valor.truncateToDouble() ? valor.toInt().toString() : valor.toString();
  return texto.replaceAll('.', ',');
}

/// Lo que va al backend en el multipart: la medida con punto, o vacío para borrarla (DRF lo lee como `null`).
String medidaAlBackend(String valor) => valor.trim().replaceAll(',', '.');
