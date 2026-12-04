import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/bootstrap.dart';

void main() {
  late DebugPrintCallback original;
  late List<String> avisos;

  setUp(() {
    original = debugPrint;
    avisos = [];
    debugPrint = (String? m, {int? wrapWidth}) => avisos.add(m ?? '');
  });

  tearDown(() => debugPrint = original);

  // `ApiClient.init()` solo puede llamarse una vez por proceso: un único
  // arranque por archivo de pruebas.
  test('si no se puede instalar la raíz, avisa y arranca igual', () async {
    var intentos = 0;
    await prepararArranque(instalarRaiz: () async {
      intentos++;
      throw Exception('sin certificado');
    });
    expect(intentos, 1);
    expect(avisos.single, contains('No se pudo instalar ISRG Root X1'));
    expect(avisos.single, contains('sin certificado'));
  });
}
