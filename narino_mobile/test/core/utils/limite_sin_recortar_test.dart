import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/utils/limite_sin_recortar.dart';

TextEditingValue _v(String t) =>
    TextEditingValue(text: t, selection: TextSelection.collapsed(offset: t.length));

void main() {
  const f = LimiteSinRecortar(5);
  String aplicar(String antes, String despues) =>
      f.formatEditUpdate(_v(antes), _v(despues)).text;

  test('un texto que cabe pasa igual', () {
    expect(aplicar('abc', 'abcd'), 'abcd');
    expect(aplicar('abcd', 'abcde'), 'abcde');
  });

  test('un texto nuevo se corta en el máximo, como maxLength', () {
    expect(aplicar('', 'abcdefgh'), 'abcde'); // pegar algo largo
    expect(aplicar('abcde', 'abcdef'), 'abcde'); // escribir con el campo lleno
  });

  test('MO-EXP-02: un texto anterior más largo no se recorta: se corrige y se borra, pero no crece', () {
    expect(aplicar('abcdefgh', 'abcdefg'), 'abcdefg'); // borrar uno
    expect(aplicar('abcdefgh', 'abXdefgh'), 'abXdefgh'); // corregir una letra
    expect(aplicar('abcdefgh', 'abcdefghi'), 'abcdefgh'); // no crece
    expect(aplicar('abcdefgh', 'abc'), 'abc');
  });

  test('cuenta caracteres visibles, no unidades de código', () {
    expect(aplicar('', '👩‍👩‍👧😀ñ'), '👩‍👩‍👧😀ñ');
    expect(aplicar('', '👩‍👩‍👧😀ñabc'), '👩‍👩‍👧😀ñab');
  });
}
