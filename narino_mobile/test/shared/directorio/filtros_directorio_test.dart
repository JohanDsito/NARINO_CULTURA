import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/shared/directorio/definicion_filtros.dart';
import 'package:narino_cultura/shared/directorio/filtro_desplegable.dart';
import 'package:narino_cultura/shared/directorio/filtros_directorio.dart';
import 'package:narino_cultura/shared/directorio/opcion_filtro.dart';

void main() {
  group('FiltrosDirectorio', () {
    test('con agrega, cambia y quita; nunca guarda vacíos', () {
      const vacio = FiltrosDirectorio();
      expect(vacio.vacio, isTrue);
      expect(vacio.activos, 0);

      final f = vacio.con('city', 'Pasto').con('ordering', '-created_at');
      expect(f['city'], 'Pasto');
      expect(f.vacio, isFalse);
      // El orden no cuenta como filtro
      expect(f.activos, 1);

      expect(f.con('city', 'Ipiales')['city'], 'Ipiales');
      expect(f.con('city', '').valores.containsKey('city'), isFalse);
      expect(f.con('city', null).valores.containsKey('city'), isFalse);
      // El original no cambia
      expect(f['city'], 'Pasto');
    });

    test('dos filtros con los mismos valores son iguales, en cualquier orden',
        () {
      final a =
          const FiltrosDirectorio().con('city', 'Pasto').con('genre', 'rock');
      final b =
          const FiltrosDirectorio().con('genre', 'rock').con('city', 'Pasto');
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a == a.con('city', 'Ipiales'), isFalse);
      expect(a == Object(), isFalse);
    });
  });

  group('textos de los filtros elegidos', () {
    const definicion = DefinicionFiltros(
      desplegables: [
        FiltroDesplegable(
          clave: 'aggregation_type',
          etiqueta: 'Tipo',
          todos: 'Todos',
          opciones: [OpcionFiltro('DUO', 'Dúos')],
        ),
        FiltroDesplegable(
          clave: 'city',
          etiqueta: 'Ciudad',
          todos: 'Todas',
          opciones: [OpcionFiltro.igual('Pasto')],
        ),
      ],
      claveInterruptor: 'is_verified',
      etiquetaInterruptor: 'Solo verificados',
      ordenes: [
        OpcionFiltro('', 'Más populares'),
        OpcionFiltro('-created_at', 'Más recientes'),
      ],
    );

    test('cada clave da el texto que lee la persona', () {
      expect(definicion.textoDe('aggregation_type', 'DUO'), 'Dúos');
      expect(definicion.textoDe('city', 'Pasto'), 'Pasto');
      expect(definicion.textoDe('is_verified', 'true'), 'Solo verificados');
      expect(definicion.textoDe('ordering', '-created_at'), 'Más recientes');
    });

    test('lo que no se conoce se muestra tal cual', () {
      // Una ciudad que el servidor ya no ofrece
      expect(definicion.textoDe('city', 'Sandoná'), 'Sandoná');
      // Una clave que el directorio no tiene
      expect(definicion.textoDe('region', 'Sur'), 'Sur');
    });
  });
}
