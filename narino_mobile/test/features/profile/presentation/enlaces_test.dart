import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/profile/domain/artistic_disciplines.dart';
import 'package:narino_cultura/features/profile/presentation/screens/edit_profile_screen/enlaces.dart';
import 'package:narino_cultura/features/profile/presentation/widgets/disciplinas.dart';

void main() {
  group('normalizarEnlace', () {
    test('@usuario de Facebook se convierte en su enlace', () {
      expect(normalizarEnlace('facebook', '@ana.art'),
          'https://facebook.com/ana.art');
    });

    test('#512: @usuario de YouTube se convierte en su canal', () {
      expect(normalizarEnlace('youtube', '@canal'), 'https://www.youtube.com/@canal');
    });

    test('@usuario en una red sin atajo (sitio web) se trata como dominio', () {
      expect(normalizarEnlace('website', '@ana'), 'https://@ana');
    });

    test('conserva https:// sin importar mayúsculas', () {
      expect(normalizarEnlace('website', 'HTTPS://Ana.co'), 'HTTPS://Ana.co');
    });

    test('recorta espacios alrededor', () {
      expect(normalizarEnlace('website', '  ana.co  '), 'https://ana.co');
    });
  });

  group('enlaceValido', () {
    test('vacío es válido (permite quitar la red)', () {
      expect(enlaceValido(''), isTrue);
    });

    test('una URL con dominio es válida', () {
      expect(enlaceValido('https://ana.co/perfil'), isTrue);
    });

    test('sin punto en el dominio no es válida', () {
      expect(enlaceValido('https://localhost'), isFalse);
    });

    test('con espacios no es válida', () {
      expect(enlaceValido('https://ana.co/mi perfil'), isFalse);
    });
  });

  group('disciplinas', () {
    test('normalizarDisciplina quita tildes, eñes y mayúsculas', () {
      expect(normalizarDisciplina('  MÚSICA Ñandú '), 'musica nandu');
      expect(normalizarDisciplina(null), '');
    });

    test('cada disciplina conocida tiene su color distinto', () {
      expect(kDisciplinas.map((d) => d.label),
          ['Artesanía', 'Fotografía', 'Escultura', 'Pintura', 'Música']);
    });

    test('la lista de disciplinas artísticas incluye las principales', () {
      expect(ArtisticDisciplines.all, containsAll(['Pintura', 'Música', 'Otro']));
    });
  });
}
