/// Pesos colombianos con separador de miles: `$1.250.000`, igual que `format_price` del backend y
/// `formatCurrency` de la web.
///
/// La mitad exacta va al par (ROUND_HALF_EVEN), como `Decimal` en el backend: 2,5 → `$2` y 3,5 → `$4`.
/// Los precios traen a lo sumo 2 decimales y ,50 es exacto en binario, así que la comparación con 0,5 es
/// exacta. Un negativo queda `$-5.000`, como en el backend; un casi cero (-0,2) queda `$0`.
String formatCOP(double value) {
  final abs = value.abs();
  final entero = abs.floor();
  final fraccion = abs - entero;
  final redondeado =
      fraccion > 0.5 || (fraccion == 0.5 && entero.isOdd) ? entero + 1 : entero;
  final miles = redondeado
      .toString()
      .replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]}.');
  return value < 0 && redondeado > 0 ? '\$-$miles' : '\$$miles';
}
