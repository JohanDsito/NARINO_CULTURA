import 'dart:io';

import 'package:flutter/painting.dart';

/// Lee las tablas de un documento de `docs/` (la fuente común de la web y la app) para que las pruebas comparen el
/// código con el documento y no con valores escritos a mano. Las pruebas corren desde `narino_mobile/`.
String leerDoc(String nombre) => File('../docs/$nombre').readAsStringSync();

/// Filas de todas las tablas cuyo encabezado es exactamente [encabezado], como mapas columna → valor (sin las
/// comillas invertidas de Markdown).
List<Map<String, String>> filasDeTablas(String markdown, List<String> encabezado) {
  List<String> celdas(String linea) => linea
      .trim()
      .replaceFirst(RegExp(r'^\|'), '')
      .replaceFirst(RegExp(r'\|$'), '')
      .split('|')
      .map((c) => c.trim().replaceAll('`', ''))
      .toList();

  final filas = <Map<String, String>>[];
  final lineas = markdown.split('\n');
  for (var i = 0; i + 1 < lineas.length; i++) {
    if (!lineas[i].trimLeft().startsWith('|')) continue;
    if (celdas(lineas[i]).join('|') != encabezado.join('|')) continue;
    // La línea siguiente es el separador |---|; después vienen las filas hasta que se acabe la tabla
    for (var j = i + 2; j < lineas.length && lineas[j].trimLeft().startsWith('|'); j++) {
      final c = celdas(lineas[j]);
      filas.add({for (var k = 0; k < encabezado.length; k++) encabezado[k]: c[k]});
    }
  }
  return filas;
}

/// `#RRGGBB` o `rgba(r, g, b, a)` del documento como el [Color] de Flutter (alfa redondeado a 0–255).
Color colorDeDoc(String valor) {
  final hex = RegExp(r'^#([0-9A-Fa-f]{6})$').firstMatch(valor);
  if (hex != null) return Color(int.parse('FF${hex[1]}', radix: 16));
  final rgba = RegExp(r'^rgba\((\d+),\s*(\d+),\s*(\d+),\s*([\d.]+)\)$').firstMatch(valor);
  if (rgba != null) {
    return Color.fromARGB((double.parse(rgba[4]!) * 255).round(), int.parse(rgba[1]!),
        int.parse(rgba[2]!), int.parse(rgba[3]!));
  }
  throw FormatException('Color que el documento no debería tener', valor);
}
