import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/profile/domain/profile_model.dart';

void main() {
  group('ColaboradorTaller.fromJson', () {
    test('lee nombre, oficio y el perfil del colaborador', () {
      final c = ColaboradorTaller.fromJson({
        'name': 'Rosa',
        'trade': 'Tejedora',
        'artist': {'slug': 'rosa-tejidos', 'artistic_name': 'Rosa Tejidos'},
      });
      expect((c.nombre, c.oficio, c.artistaSlug, c.artistaNombre),
          ('Rosa', 'Tejedora', 'rosa-tejidos', 'Rosa Tejidos'));
    });

    test('sin perfil, con perfil sin slug o con un perfil que no es objeto, no hay enlace', () {
      expect(ColaboradorTaller.fromJson({'name': 'Luis', 'trade': 'Carpintero', 'artist': null}).artistaSlug,
          isNull);
      expect(ColaboradorTaller.fromJson({'artist': {'slug': ''}}).artistaSlug, isNull);
      final raro = ColaboradorTaller.fromJson({'artist': 'rosa'});
      expect((raro.nombre, raro.oficio, raro.artistaSlug, raro.artistaNombre), ('', '', null, null));
    });
  });

  test('slugDeEnlace: acepta el slug solo o el enlace completo al perfil', () {
    expect(slugDeEnlace(' rosa-tejidos '), 'rosa-tejidos');
    expect(slugDeEnlace('https://narinocultura.co/artistas/rosa-tejidos/'), 'rosa-tejidos');
    expect(slugDeEnlace('   '), '');
  });

  group('ProfileModel: taller, contacto, oficios y respaldo (RF41 a RF43)', () {
    test('lee los campos nuevos del backend', () {
      final p = ProfileModel.fromJson({
        'slug': 'taller-andino',
        'profile_type': 'taller',
        'contact_email': 'taller@narino.co',
        'contact_phone': '+57 300 123 4567',
        'services': ['Barniz de Pasto', '  ', 'Talla'],
        'members': [
          {'name': 'Rosa', 'trade': 'Tejedora', 'artist': null},
          'basura',
        ],
        'is_endorsed': true,
      });
      expect(p.tipoPerfil, 'TALLER');
      expect(p.esTaller, isTrue);
      expect((p.correoContacto, p.telefonoContacto), ('taller@narino.co', '+57 300 123 4567'));
      expect(p.servicios, ['Barniz de Pasto', 'Talla']);
      expect(p.colaboradores.single.nombre, 'Rosa');
      expect(p.respaldado, isTrue);
    });

    test('sin esos campos es un creador individual sin contacto, oficios ni respaldo', () {
      final p = ProfileModel.fromJson({'slug': 'ana', 'services': 'no es lista', 'members': 3});
      expect(p.tipoPerfil, 'INDIVIDUAL');
      expect(p.esTaller, isFalse);
      expect((p.correoContacto, p.telefonoContacto), ('', ''));
      expect(p.servicios, isEmpty);
      expect(p.colaboradores, isEmpty);
      expect(p.respaldado, isFalse);
    });
  });
}
