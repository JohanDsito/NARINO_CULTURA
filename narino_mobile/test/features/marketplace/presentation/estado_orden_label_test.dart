import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/marketplace/presentation/widgets/tienda_ui.dart';

void main() {
  test('cada estado de orden tiene su etiqueta y el desconocido es pendiente',
      () {
    expect(estadoOrdenLabel('completado'), 'Pagada');
    expect(estadoOrdenLabel('fallido'), 'Cancelada');
    expect(estadoOrdenLabel('reembolsado'), 'Reembolsada');
    expect(estadoOrdenLabel('pendiente'), 'Pendiente de pago');
    expect(estadoOrdenLabel('otro'), 'Pendiente');
  });
}
