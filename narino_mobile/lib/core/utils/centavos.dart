import 'money.dart';

// Dinero en centavos enteros (V-0037): el backend manda "12345.67" y la app suma sin errores de redondeo.

/// Centavos de un valor del backend ("12345.67"), para sumar sin errores de redondeo.
int centavos(Object? valor) {
  final partes = '${valor ?? '0'}'.split('.');
  final pesos = int.tryParse(partes.first) ?? 0;
  final decimales = partes.length > 1 ? '${partes[1]}00'.substring(0, 2) : '00';
  return pesos * 100 + int.parse(decimales);
}

/// "12345.67", como lo espera el backend en `expected_total`.
String decimalDe(int centavos) => '${centavos ~/ 100}.${(centavos % 100).toString().padLeft(2, '0')}';

/// Pesos de unos centavos, para mostrarlos con [formatCOP].
String copDe(int centavos) => formatCOP(centavos / 100);
