import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/utils/enumerar.dart';

void main() {
  test('une la lista con comas y una "y" antes del último', () {
    expect(enumerarEnEspanol([]), '');
    expect(enumerarEnEspanol(['el nombre']), 'el nombre');
    expect(enumerarEnEspanol(['el nombre', 'el lugar']), 'el nombre y el lugar');
    expect(enumerarEnEspanol(['el nombre', 'el lugar', 'la fecha']),
        'el nombre, el lugar y la fecha');
  });
}
