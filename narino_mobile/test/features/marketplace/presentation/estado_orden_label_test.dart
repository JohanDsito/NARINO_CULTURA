import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/marketplace/presentation/widgets/tienda_ui.dart';

void main() {
  test('cada estado de orden tiene su etiqueta y el desconocido es pendiente',
      () {
    expect(estadoOrdenLabel('completado'), 'Pagado');
    expect(estadoOrdenLabel('fallido'), 'Cancelado');
    expect(estadoOrdenLabel('reembolsado'), 'Reembolsado');
    expect(estadoOrdenLabel('pendiente'), 'Pendiente');
    expect(estadoOrdenLabel('otro'), 'Pendiente');
  });
}
