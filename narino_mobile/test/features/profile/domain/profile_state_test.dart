import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/profile/domain/portfolio_item_model.dart';
import 'package:narino_cultura/features/profile/domain/profile_model.dart';
import 'package:narino_cultura/features/profile/domain/profile_state.dart';

void main() {
  final perfil = ProfileModel.fromJson({'id': '1', 'artistic_name': 'Ana'});
  const item = PortfolioItemModel(id: 'i', tipo: 'imagen', url: 'u', orden: 0);

  test('el estado inicial está vacío y sin errores', () {
    const s = ProfileState();
    expect(s.status, ProfileStatus.initial);
    expect(s.profile, isNull);
    expect(s.portfolio, isEmpty);
    expect(s.isSaving, isFalse);
    expect(s.photoVersion, 0);
    expect(s.isLoading, isFalse);
    expect(s.hasError, isFalse);
  });

  test('isLoading refleja el estado loading', () {
    expect(const ProfileState(status: ProfileStatus.loading).isLoading, isTrue);
  });

  test('hasError exige un mensaje no vacío', () {
    expect(const ProfileState(errorMessage: 'x').hasError, isTrue);
    expect(const ProfileState(errorMessage: '').hasError, isFalse);
    expect(const ProfileState().hasError, isFalse);
  });

  test('copyWith reemplaza solo lo indicado', () {
    final s = const ProfileState().copyWith(
      status: ProfileStatus.success,
      profile: perfil,
      portfolio: [item],
      isSaving: true,
      photoVersion: 3,
      errorMessage: 'e',
    );

    expect(s.status, ProfileStatus.success);
    expect(s.profile, perfil);
    expect(s.portfolio, [item]);
    expect(s.isSaving, isTrue);
    expect(s.photoVersion, 3);

    final t = s.copyWith();
    expect(t.status, ProfileStatus.success);
    expect(t.profile, perfil);
    expect(t.portfolio, [item]);
    expect(t.isSaving, isTrue);
    expect(t.photoVersion, 3);
    expect(t.errorMessage, 'e');
  });

  test('clearError borra el mensaje', () {
    final s = const ProfileState(errorMessage: 'e').copyWith(clearError: true);
    expect(s.errorMessage, isNull);
    expect(s.hasError, isFalse);
  });
}
