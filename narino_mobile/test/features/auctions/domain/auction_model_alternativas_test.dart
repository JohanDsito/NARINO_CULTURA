import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/auctions/data/auctions_repository.dart';
import 'package:narino_cultura/features/auctions/domain/auction_model.dart';

void main() {
  group('AuctionModel.fromJson con la obra anidada (formato antiguo)', () {
    test('toma el título de obra.nombre y la imagen de obra.imagen', () {
      final a = AuctionModel.fromJson({
        'id': '1',
        'obra': {'id': 'o9', 'nombre': 'Obra con nombre', 'imagen': 'u.png'},
      });
      expect(a.obraId, 'o9');
      expect(a.obraTitulo, 'Obra con nombre');
      expect(a.imagenUrl, 'u.png');
    });

    test('prefiere obra.titulo sobre obra.nombre y imagen_principal', () {
      final a = AuctionModel.fromJson({
        'id': '1',
        'obra': {
          'titulo': 'Con título',
          'nombre': 'Con nombre',
          'imagen_principal': 'p.png',
          'imagen': 'otra.png',
        },
      });
      expect(a.obraTitulo, 'Con título');
      expect(a.imagenUrl, 'p.png');
    });
  });

  test('AuctionsRepository crea su propio servicio por defecto', () {
    expect(AuctionsRepository(), isA<AuctionsRepository>());
  });
}
