import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/features/auctions/data/auctions_repository.dart';
import 'package:narino_cultura/features/auctions/domain/auction_model.dart';
import 'package:narino_cultura/features/auctions/presentation/providers/auctions_provider.dart';
import 'package:narino_cultura/features/profile/data/account_security_repository.dart';
import 'package:narino_cultura/features/profile/data/profile_repository.dart';
import 'package:narino_cultura/features/profile/domain/profile_model.dart';
import 'package:narino_cultura/features/profile/presentation/providers/account_security_provider.dart';
import 'package:narino_cultura/features/profile/presentation/providers/profile_provider.dart';
import 'package:narino_cultura/core/network/api_client.dart';

import '../../../../support/profile_fake_secure_storage.dart';

class _MockSecurity extends Mock implements AccountSecurityRepository {}

class _MockAuctions extends Mock implements AuctionsRepository {}

class _MockProfiles extends Mock implements ProfileRepository {}

AuctionModel _subasta(String vendedor) => AuctionModel.fromJson({
      'id': 's-$vendedor',
      'seller': vendedor,
      'estado': 'activa',
    });

void main() {
  late _MockSecurity security;
  late _MockAuctions auctions;
  late _MockProfiles profiles;
  late Map<String, String> storage;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    storage = installProfileFakeSecureStorage();
    ApiClient.instance.init();
  });

  setUp(() {
    security = _MockSecurity();
    auctions = _MockAuctions();
    profiles = _MockProfiles();
    storage.clear();
  });

  ProviderContainer build() {
    final c = ProviderContainer(overrides: [
      accountSecurityRepositoryProvider.overrideWithValue(security),
      auctionsRepositoryProvider.overrideWithValue(auctions),
      profileRepositoryProvider.overrideWithValue(profiles),
    ]);
    addTearDown(c.dispose);
    return c;
  }

  test('el repositorio de seguridad por defecto es el real', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(accountSecurityRepositoryProvider),
        isA<AccountSecurityRepository>());
  });

  group('deleteAccountProvider', () {
    ProviderContainer conPerfil({String? userId = 'u1'}) {
      when(() => profiles.getMyProfile()).thenAnswer((_) async => userId == null
          ? null
          : ProfileModel.fromJson({'id': 'x', 'user_id': userId}));
      final c = build();
      c.listen(deleteAccountProvider, (_, __) {});
      return c;
    }

    test('sin subastas activas elimina la cuenta y borra los tokens',
        () async {
      storage['jwt_access_token'] = 'a';
      storage['jwt_refresh_token'] = 'r';
      when(() => auctions.getAuctions(estado: 'activa'))
          .thenAnswer((_) async => [_subasta('otro')]);
      when(() => security.deleteAccount(password: any(named: 'password')))
          .thenAnswer((_) async {});
      final c = conPerfil();

      await c.read(deleteAccountProvider.notifier).submit(password: 'clave');

      verify(() => security.deleteAccount(password: 'clave')).called(1);
      expect(c.read(deleteAccountProvider).hasError, isFalse);
      expect(storage, isEmpty);
    });

    test('con subastas activas propias no elimina y avisa', () async {
      when(() => auctions.getAuctions(estado: 'activa'))
          .thenAnswer((_) async => [_subasta('u1')]);
      final c = conPerfil();

      await c.read(deleteAccountProvider.notifier).submit(password: 'clave');

      verifyNever(() => security.deleteAccount(password: any(named: 'password')));
      expect(c.read(deleteAccountProvider).error,
          'No puedes eliminar tu cuenta mientras tengas subastas activas.');
    });

    test('sin perfil no consulta subastas y elimina igual', () async {
      when(() => security.deleteAccount(password: any(named: 'password')))
          .thenAnswer((_) async {});
      final c = conPerfil(userId: null);

      await c.read(deleteAccountProvider.notifier).submit(password: 'clave');

      verifyNever(() => auctions.getAuctions(estado: any(named: 'estado')));
      verify(() => security.deleteAccount(password: 'clave')).called(1);
    });

    test('si falla la consulta de subastas continúa con la eliminación',
        () async {
      when(() => auctions.getAuctions(estado: any(named: 'estado')))
          .thenThrow('403');
      when(() => security.deleteAccount(password: any(named: 'password')))
          .thenAnswer((_) async {});
      final c = conPerfil();

      await c.read(deleteAccountProvider.notifier).submit(password: 'clave');

      verify(() => security.deleteAccount(password: 'clave')).called(1);
      expect(c.read(deleteAccountProvider).hasError, isFalse);
    });

    test('un fallo al eliminar deja el error', () async {
      when(() => auctions.getAuctions(estado: any(named: 'estado')))
          .thenAnswer((_) async => []);
      when(() => security.deleteAccount(password: any(named: 'password')))
          .thenThrow('Contraseña incorrecta');
      final c = conPerfil();

      await c.read(deleteAccountProvider.notifier).submit(password: 'mala');

      expect(c.read(deleteAccountProvider).error, 'Contraseña incorrecta');
    });

    test('usa el perfil ya cargado en memoria si existe', () async {
      when(() => profiles.getMyProfile()).thenAnswer(
          (_) async => ProfileModel.fromJson({'id': 'x', 'user_id': 'u9'}));
      when(() => auctions.getAuctions(estado: any(named: 'estado')))
          .thenAnswer((_) async => [_subasta('u9')]);
      final c = build();
      c.listen(deleteAccountProvider, (_, __) {});
      c.listen(profileProvider, (_, __) {});
      await c.read(profileProvider.notifier).loadMyProfile();
      clearInteractions(profiles);

      await c.read(deleteAccountProvider.notifier).submit(password: 'clave');

      verifyNever(() => profiles.getMyProfile());
      expect(c.read(deleteAccountProvider).hasError, isTrue);
    });
  });
}
