import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/providers/sin_estado_tras_desechar.dart';

class _Contador extends StateNotifier<int> with SinEstadoTrasDesechar<int> {
  _Contador() : super(0);

  void poner(int valor) => state = valor;
}

void main() {
  test('mientras vive, asigna el estado y avisa a quien escucha', () {
    final contador = _Contador();
    final vistos = <int>[];
    contador.addListener(vistos.add, fireImmediately: false);

    contador.poner(3);

    expect(contador.state, 3);
    expect(vistos, [3]);
    contador.dispose();
  });

  test('después de desecharse, una asignación tardía se descarta sin error', () {
    final contador = _Contador();
    contador.dispose();

    // Sin el mixin esto lanzaba «Tried to use _Contador after `dispose`»
    expect(() => contador.poner(5), returnsNormally);
    expect(contador.mounted, isFalse);
  });
}
