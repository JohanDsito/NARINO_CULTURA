import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/profile/domain/profile_model.dart';

void main() {
  test('un perfil acepta contadores decimales o en texto', () {
    final perfil = ProfileModel.fromJson({
      'slug': 'ana',
      'followers_count': 12.0,
      'following_count': '3',
    });
    expect(perfil.seguidores, 12);
    expect(perfil.siguiendo, 3);
  });
}
