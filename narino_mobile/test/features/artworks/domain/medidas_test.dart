import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_model.dart';
import 'package:narino_cultura/features/artworks/domain/medidas.dart';

// Medidas de la obra para el envío (V-0037): las mismas reglas que la web (`utils/medidas.ts`)
void main() {
  group('centímetros', () {
    test('vacío o con un decimal, con coma o punto, está bien', () {
      for (final v in [null, '', '  ', '60', '60,5', '60.5', '99999,9']) {
        expect(errorDeCentimetros(v), isNull, reason: '$v');
      }
    });

    test('más de un decimal, más de cinco cifras o letras no', () {
      for (final v in ['60,55', '100000', '6a', '-3', '60,']) {
        expect(errorDeCentimetros(v), mensajeCentimetros, reason: v);
      }
    });

    test('cero no', () {
      expect(errorDeCentimetros('0'), mensajeMayorQueCero);
      expect(errorDeCentimetros('0,0'), mensajeMayorQueCero);
    });
  });

  group('kilos', () {
    test('hasta dos decimales y cuatro cifras', () {
      expect(errorDeKilos('2,35'), isNull);
      expect(errorDeKilos('9999.99'), isNull);
      expect(errorDeKilos('2,345'), mensajeKilos);
      expect(errorDeKilos('10000'), mensajeKilos);
      expect(errorDeKilos('0,00'), mensajeMayorQueCero);
    });
  });

  test('a texto: como la persona la escribiría', () {
    expect(medidaATexto(null), '');
    expect(medidaATexto(60), '60');
    expect(medidaATexto(60.5), '60,5');
    expect(medidaATexto(2.35), '2,35');
  });

  test('al backend: con punto, vacía para borrarla', () {
    expect(medidaAlBackend(' 60,5 '), '60.5');
    expect(medidaAlBackend(''), '');
  });

  test('la obra lee las medidas del backend (decimales como texto)', () {
    final obra = ArtworkModel.fromJson({
      'id': 1,
      'height_cm': '60.0',
      'width_cm': '40.5',
      'depth_cm': null,
      'weight_kg': '2.35',
      'is_fragile': true,
    });
    expect([obra.altoCm, obra.anchoCm, obra.fondoCm, obra.pesoKg], [60, 40.5, null, 2.35]);
    expect(obra.esFragil, isTrue);
    final copia = obra.copyWith(esFavorito: true);
    expect([copia.altoCm, copia.anchoCm, copia.fondoCm, copia.pesoKg, copia.esFragil], [60, 40.5, null, 2.35, true]);
    expect(ArtworkModel.fromJson({'id': 2}).esFragil, isFalse);
  });
}
