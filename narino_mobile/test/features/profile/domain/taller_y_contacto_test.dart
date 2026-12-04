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
        // V-0035: lo que publicó de su cuenta; ningún correo
        'contact': {
          'phone': '+57 300 123 4567',
          'instagram_url': 'https://www.instagram.com/taller',
          'website_url': '',
        },
        'services': ['Barniz de Pasto', '  ', 'Talla'],
        'members': [
          {'name': 'Rosa', 'trade': 'Tejedora', 'artist': null},
          'basura',
        ],
        'is_endorsed': true,
      });
      expect(p.tipoPerfil, 'TALLER');
      expect(p.esTaller, isTrue);
      expect(p.telefonoContacto, '+57 300 123 4567');
      expect(p.redesSociales, {'instagram': 'https://www.instagram.com/taller'});
      expect(p.servicios, ['Barniz de Pasto', 'Talla']);
      expect(p.colaboradores.single.nombre, 'Rosa');
      expect(p.respaldado, isTrue);
    });

    test('sin esos campos es un creador individual sin contacto, oficios ni respaldo', () {
      final p = ProfileModel.fromJson({'slug': 'ana', 'services': 'no es lista', 'members': 3});
      expect(p.tipoPerfil, 'INDIVIDUAL');
      expect(p.esTaller, isFalse);
      expect(p.telefonoContacto, '');
      expect(p.redesSociales, isEmpty);
      expect(p.servicios, isEmpty);
      expect(p.colaboradores, isEmpty);
      expect(p.respaldado, isFalse);
    });

    test('V-0035: sin contacto publicado (null) no hay redes ni teléfono', () {
      final p = ProfileModel.fromJson({'slug': 'ana', 'contact': null});
      expect(p.redesSociales, isEmpty);
      expect(p.telefonoContacto, '');
    });

    test('V-0035: la cuenta (users/me) trae sus enlaces arriba y se leen igual', () {
      final p = ProfileModel.fromJson({
        'id': 'u1',
        'website_url': 'https://gestora.co',
        'youtube_url': '',
        'phone': '3001112233',
      });
      expect(p.redesSociales, {'website': 'https://gestora.co'});
      // El teléfono público solo sale de `contact`
      expect(p.telefonoContacto, '');
    });
  });
}
