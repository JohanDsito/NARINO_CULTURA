import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show StringCharacters;

/// Límite de largo que no recorta lo que ya estaba escrito.
///
/// `maxLength` de Flutter recorta el texto entero en cuanto la persona cambia algo: un texto guardado antes con más
/// caracteres que el límite perdería el resto en silencio. Con este formateador:
/// - un texto nuevo se corta en [maximo], como con `maxLength`;
/// - un texto anterior más largo se conserva, se puede corregir y borrar, pero no crece.
///
/// Se usa con `maxLength` (para el contador) y `maxLengthEnforcement: MaxLengthEnforcement.none`.
class LimiteSinRecortar extends TextInputFormatter {
  const LimiteSinRecortar(this.maximo);

  final int maximo;

  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue anterior, TextEditingValue nuevo) {
    final largoNuevo = nuevo.text.characters.length;
    final largoAnterior = anterior.text.characters.length;
    if (largoNuevo <= max(maximo, largoAnterior)) return nuevo;
    // Crece por encima del límite: un texto que ya lo pasaba no crece más
    if (largoAnterior > maximo) return anterior;
    // Un texto que cabía: igual que `maxLength`
    return LengthLimitingTextInputFormatter(maximo)
        .formatEditUpdate(anterior, nuevo);
  }
}
