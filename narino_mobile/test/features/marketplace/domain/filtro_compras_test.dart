import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/marketplace/domain/filtro_compras.dart';

void main() {
  group('FiltroCompras (HU-24)', () {
    test('sin filtros no manda nada y no está activo', () {
      const f = FiltroCompras();
      expect(f.comoParametros(), isEmpty);
      expect((f.activo, f.tieneFechas), (false, false));
    });

    test('cada estado de la app va con el del backend', () {
      expect(
        {for (final e in ['completado', 'pendiente', 'fallido', 'reembolsado', 'otro'])
          e: const FiltroCompras().conEstado(e).comoParametros()['status']},
        {'completado': 'PAGADO', 'pendiente': 'PENDIENTE', 'fallido': 'CANCELADO', 'reembolsado': 'REEMBOLSADO',
          'otro': null},
      );
      expect(const FiltroCompras(estado: 'pendiente').activo, isTrue);
    });

    test('las fechas van como AAAA-MM-DD y se pueden poner y quitar sin tocar el estado', () {
      final f = const FiltroCompras(estado: 'completado').conFechas(DateTime(2026, 3, 5), null);
      expect(f.comoParametros(), {'status': 'PAGADO', 'date_from': '2026-03-05'});
      expect((f.activo, f.tieneFechas), (true, true));
      final hasta = f.conFechas(null, DateTime(2026, 12, 31));
      expect(hasta.comoParametros(), {'status': 'PAGADO', 'date_to': '2026-12-31'});
      expect(hasta.conFechas(null, null), const FiltroCompras(estado: 'completado'));
    });

    test('dos filtros iguales son el mismo (la clave del proveedor)', () {
      final a = FiltroCompras(estado: 'pendiente', desde: DateTime(2026, 1, 1));
      final b = FiltroCompras(estado: 'pendiente', desde: DateTime(2026, 1, 1));
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a == const FiltroCompras(estado: 'pendiente'), isFalse);
    });
  });
}
