import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_model.dart';

void main() {
  group('CategoryModel.fromJson', () {
    test('parsea los campos básicos', () {
      final model = CategoryModel.fromJson({
        'id': 3,
        'name': 'Pintura',
        'slug': 'pintura',
      });

      expect(model.id, 3);
      expect(model.name, 'Pintura');
      expect(model.slug, 'pintura');
    });

    test('usa cadenas vacías cuando faltan name/slug', () {
      final model = CategoryModel.fromJson({'id': 1});

      expect(model.name, '');
      expect(model.slug, '');
    });
  });

  group('ArtworkModel.fromJson', () {
    Map<String, dynamic> baseJson() => {
          'id': 'abc-123',
          'title': 'Barniz de Pasto',
          'description': 'Una obra tradicional',
          'category': '2',
          'status': 'available',
          'price': '150000',
          'views_count': 42,
          'artist': 'artist-uuid',
          'artist_slug': 'ana-diaz',
          'artista_nombre': 'Ana Díaz',
          'created_at': '2025-03-01T12:00:00.000Z',
          'images': [
            {'image_url': 'https://cdn.test/1.jpg'},
            {'image_url': 'https://cdn.test/2.jpg'},
          ],
        };

    test('mapea los campos en inglés del backend a los del modelo', () {
      final artwork = ArtworkModel.fromJson(baseJson());

      expect(artwork.id, 'abc-123');
      expect(artwork.titulo, 'Barniz de Pasto');
      expect(artwork.descripcion, 'Una obra tradicional');
      expect(artwork.precio, 150000);
      expect(artwork.artistaId, 'artist-uuid');
      expect(artwork.artistaSlug, 'ana-diaz');
      expect(artwork.artistaNombre, 'Ana Díaz');
      expect(artwork.viewsCount, 42);
      expect(artwork.imagenes, [
        'https://cdn.test/1.jpg',
        'https://cdn.test/2.jpg',
      ]);
    });

    test('una obra INACTIVA no se confunde con una disponible', () {
      for (final s in ['INACTIVA', 'inactive', 'inactivo']) {
        final obra = ArtworkModel.fromJson({'id': '1', 'status': s});
        expect(obra.estado, 'inactiva', reason: s);
        expect(obra.isDisponible, isFalse);
      }
    });

    test('normaliza estados en inglés/español a los tres valores internos',
        () {
      expect(ArtworkModel.fromJson({...baseJson(), 'status': 'in_auction'})
          .estado, 'en_subasta');
      expect(
          ArtworkModel.fromJson({...baseJson(), 'status': 'sold'}).estado,
          'vendida');
      expect(
          ArtworkModel.fromJson({...baseJson(), 'status': 'published'})
              .estado,
          'disponible');
      expect(ArtworkModel.fromJson({...baseJson(), 'status': ''}).estado,
          'disponible');
    });

    test('usa la lista plana `imagenes` si no llega `images`', () {
      final artwork = ArtworkModel.fromJson({
        'id': '1',
        'imagenes': ['https://cdn.test/a.jpg', '', 7],
      });

      expect(artwork.imagenes, ['https://cdn.test/a.jpg', '7']);
    });

    test('lee técnica y dimensiones, en inglés o en español', () {
      final ingles = ArtworkModel.fromJson(
          {'technique': 'Óleo', 'dimensions': '40x50 cm'});
      final espanol =
          ArtworkModel.fromJson({'tecnica': 'Tamo', 'dimensiones': '10x10'});
      final vacias = ArtworkModel.fromJson({'technique': '', 'dimensions': ''});

      expect(ingles.tecnica, 'Óleo');
      expect(ingles.dimensiones, '40x50 cm');
      expect(espanol.tecnica, 'Tamo');
      expect(espanol.dimensiones, '10x10');
      expect(vacias.tecnica, isNull);
      expect(vacias.dimensiones, isNull);
    });

    test('la fecha viene de created_at, de creado_en o es la de hoy', () {
      final creada =
          ArtworkModel.fromJson({'created_at': '2025-03-01T12:00:00Z'});
      final antigua =
          ArtworkModel.fromJson({'creado_en': '2024-01-02T00:00:00Z'});
      final antes = DateTime.now();
      final sinFecha = ArtworkModel.fromJson({'created_at': 'no es fecha'});

      expect(creada.creadoEn, DateTime.utc(2025, 3, 1, 12));
      expect(antigua.creadoEn, DateTime.utc(2024, 1, 2));
      expect(sinFecha.creadoEn.isBefore(antes), isFalse);
    });

    test('antepone main_image_url si no es ya la primera imagen', () {
      final json = {
        ...baseJson(),
        'main_image_url': 'https://cdn.test/main.jpg',
      };

      final artwork = ArtworkModel.fromJson(json);

      expect(artwork.imagenes.first, 'https://cdn.test/main.jpg');
      expect(artwork.imagenes.length, 3);
    });

    test('usa artist_name de la API aunque el slug sea distinto', () {
      final json = {
        ...baseJson(),
        'artist_name': 'Artesanias Jaramillo',
        'artist_slug': 'hypertitanfuzz',
      }..remove('artista_nombre');

      final artwork = ArtworkModel.fromJson(json);

      expect(artwork.artistaNombre, 'Artesanias Jaramillo');
    });

    test('deriva el nombre del artista desde el slug si no viene explícito',
        () {
      final json = {
        ...baseJson(),
        'artista_nombre': null,
        'artist_slug': 'juan-perez',
      }..remove('artista_nombre');

      final artwork = ArtworkModel.fromJson(json);

      expect(artwork.artistaNombre, 'Juan Perez');
    });

    test('precio es null cuando el backend no envía price', () {
      final json = {...baseJson()}..remove('price');

      final artwork = ArtworkModel.fromJson(json);

      expect(artwork.precio, isNull);
    });

    test('viewsCount es 0 cuando el backend no envía views_count', () {
      final json = {...baseJson()}..remove('views_count');

      final artwork = ArtworkModel.fromJson(json);

      expect(artwork.viewsCount, 0);
    });
  });

  group('ArtworkModel: categoría', () {
    test('con un nombre de categoría local lo conserva', () {
      expect(ArtworkModel.fromJson({'category': 'Pintura'}).categoria,
          'Pintura');
    });

    test('con el id de la categoría y su detalle usa el nombre del detalle',
        () {
      final obra = ArtworkModel.fromJson({
        'category': 3,
        'category_detail': {'name': 'Escultura'},
      });
      expect(obra.categoriaId, 3);
      expect(obra.categoria, 'Escultura');
    });
  });

  group('ArtworkModel: IA', () {
    test('lee ai_description y ai_tags', () {
      final obra = ArtworkModel.fromJson({
        'id': '1',
        'description': 'Original',
        'ai_description': 'Texto de la IA',
        'ai_tags': ['barniz', '', 7],
      });
      expect(obra.aiDescription, 'Texto de la IA');
      expect(obra.aiTags, ['barniz', '7']);
      // La sugerida no reemplaza la descripción (#S2): queda para revisarla
      expect(obra.descripcion, 'Original');
      expect(obra.tieneSugerencia, isTrue);
    });

    test('ai_description ausente, nulo o vacío usa la descripción original',
        () {
      for (final json in [
        {'description': 'Original'},
        {'description': 'Original', 'ai_description': null},
        {'description': 'Original', 'ai_description': ''},
      ]) {
        final obra = ArtworkModel.fromJson({'id': '1', ...json});
        expect(obra.aiDescription, '');
        expect(obra.aiTags, isEmpty);
        expect(obra.tieneSugerencia, isFalse);
      }
    });

    test('una sugerida igual a la descripción no es una sugerencia', () {
      final obra = ArtworkModel.fromJson(
          {'id': '1', 'description': 'Igual', 'ai_description': ' Igual '});
      expect(obra.tieneSugerencia, isFalse);
    });

    test('copyWith conserva lo de la IA', () {
      final obra = ArtworkModel.fromJson({
        'id': '1',
        'ai_description': 'IA',
        'ai_tags': ['a']
      });
      final copia = obra.copyWith(esFavorito: true);
      expect(copia.aiDescription, 'IA');
      expect(copia.aiTags, ['a']);
      expect(copia.esDePrueba, isFalse);
    });

    test('obra de prueba del piloto (V-0036): solo con is_pilot_test verdadero, y copyWith lo conserva', () {
      final obra = ArtworkModel.fromJson({'id': '1', 'is_pilot_test': true});
      expect(obra.esDePrueba, isTrue);
      expect(obra.copyWith(esFavorito: true).esDePrueba, isTrue);
      expect(ArtworkModel.fromJson({'id': '1', 'is_pilot_test': 'true'}).esDePrueba, isFalse);
    });
  });

  group('ArtworkModel.copyWith', () {
    test('solo cambia esFavorito y preserva el resto de los campos', () {
      final original = ArtworkModel(
        id: '1',
        titulo: 'Obra',
        descripcion: '',
        categoria: 'Pintura',
        estado: 'disponible',
        imagenes: const [],
        artistaId: 'a1',
        artistaNombre: 'Artista',
        viewsCount: 10,
        esFavorito: false,
        creadoEn: DateTime(2025, 1, 1),
      );

      final updated = original.copyWith(esFavorito: true);

      expect(updated.esFavorito, isTrue);
      expect(updated.viewsCount, 10);
      expect(updated.titulo, 'Obra');
      expect(original.copyWith().esFavorito, isFalse);
    });
  });

  group('ArtworkModel.isDisponible', () {
    test('es true solo cuando estado es "disponible"', () {
      final disponible = ArtworkModel(
        id: '1',
        titulo: '',
        descripcion: '',
        categoria: '',
        estado: 'disponible',
        imagenes: const [],
        artistaId: '',
        artistaNombre: '',
        viewsCount: 0,
        esFavorito: false,
        creadoEn: DateTime(2025, 1, 1),
      );
      final vendida = ArtworkModel(
        id: '1',
        titulo: '',
        descripcion: '',
        categoria: '',
        estado: 'vendida',
        imagenes: const [],
        artistaId: '',
        artistaNombre: '',
        viewsCount: 0,
        esFavorito: false,
        creadoEn: DateTime(2025, 1, 1),
      );

      expect(disponible.isDisponible, isTrue);
      expect(vendida.isDisponible, isFalse);
    });
  });
}
