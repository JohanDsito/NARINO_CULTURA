import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/nc_theme.dart';
import 'package:narino_cultura/features/artworks/presentation/widgets/obra_ui/acento_estado_obra.dart';

/// NcAccent no define ==: se comparan sus cuatro colores, que es lo que se ve.
List<Object> colores(NcAccent a) => [a.fill, a.onFill, a.ink, a.tint];

void main() {
  test('cada estado de obra tiene un solo color, en claro y en oscuro', () {
    for (final nc in [NcColors.light, NcColors.dark]) {
      expect(colores(acentoEstadoObra(nc, 'en_subasta')), colores(nc.subastas));
      expect(colores(acentoEstadoObra(nc, 'vendida')), colores(nc.tomateA));
      expect(colores(acentoEstadoObra(nc, 'inactiva')), colores(nc.azulA));
      expect(colores(acentoEstadoObra(nc, 'disponible')), colores(nc.successA));
      // Un estado desconocido se ve como disponible, como antes
      expect(colores(acentoEstadoObra(nc, 'raro')), colores(nc.successA));
    }
  });
}
