import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/artworks/domain/category_model.dart';

void main() {
  test('fromJson lee los campos y usa vacío si faltan name/slug', () {
    final c = CategoryModel.fromJson({'id': 4});
    expect(c.id, 4);
    expect(c.name, '');
    expect(c.slug, '');
    final d = CategoryModel.fromJson({'id': 1, 'name': 'Pintura', 'slug': 'p'});
    expect(d.name, 'Pintura');
    expect(d.slug, 'p');
  });

  test('displayName repone la tilde de las categorías sin ella', () {
    for (final par in {
      'Fotografia': 'Fotografía',
      'artesania': 'Artesanía',
      'CERAMICA': 'Cerámica',
      'Pintura': 'Pintura',
    }.entries) {
      expect(
          CategoryModel(id: 1, name: par.key, slug: '').displayName, par.value);
    }
  });
}
