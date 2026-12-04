import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/utils/categorias_recientes.dart';

/// Un almacenamiento que siempre falla (teléfono sin llavero disponible).
class _AlmacenRoto implements FlutterSecureStorage {
  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw Exception('sin almacenamiento');
}

void main() {
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('la más reciente va primero, sin repetir y como máximo 5', () async {
    const c = CategoriasRecientes();
    for (final id in [1, 2, 3, 2, '4', 5, 6]) {
      await c.recordar(id);
    }
    expect(await c.leer(), [6, 5, 4, 2, 3]);
  });

  test('ignora lo que no es una categoría', () async {
    const c = CategoriasRecientes();
    for (final id in [null, '', 'pintura', 1.5]) {
      await c.recordar(id);
    }
    expect(await c.leer(), isEmpty);
  });

  test('un valor dañado en el teléfono no rompe nada', () async {
    const c = CategoriasRecientes();
    for (final (raw, esperado) in [
      ('{roto', <int>[]),
      ('{"a":1}', <int>[]),
      ('[3,"x",7]', [3, 7]),
    ]) {
      FlutterSecureStorage.setMockInitialValues(
          {CategoriasRecientes.clave: raw});
      expect(await c.leer(), esperado, reason: raw);
    }
  });

  test('si el almacenamiento falla, leer da vacío y recordar no lanza',
      () async {
    final c = CategoriasRecientes(_AlmacenRoto());
    expect(await c.leer(), isEmpty);
    await c.recordar(3);
  });
}
