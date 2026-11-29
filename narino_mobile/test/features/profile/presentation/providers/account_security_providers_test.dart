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

ActiveSessionModel _sesion(String id, {bool actual = false}) =>
    ActiveSessionModel(
      id: id,
      device: 'Dispositivo $id',
      createdAt: DateTime(2025, 1, 1),
      isCurrent: actual,
    );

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

  group('activeSessionsProvider', () {
    test('carga las sesiones al crearse', () async {
      when(() => security.getActiveSessions())
          .thenAnswer((_) async => [_sesion('1'), _sesion('2', actual: true)]);
      final c = build();
      c.listen(activeSessionsProvider, (_, __) {});

      expect(c.read(activeSessionsProvider).isLoading, isTrue);
      await c.read(activeSessionsProvider.notifier).load();

      expect(c.read(activeSessionsProvider).value!.map((s) => s.id), ['1', '2']);
    });

    test('un fallo de carga queda como error', () async {
      when(() => security.getActiveSessions()).thenThrow('Sin red');
      final c = build();
      c.listen(activeSessionsProvider, (_, __) {});

      await c.read(activeSessionsProvider.notifier).load();

      expect(c.read(activeSessionsProvider).hasError, isTrue);
      expect(c.read(activeSessionsProvider).error, 'Sin red');
    });

    test('revokeSession revoca en el servidor y recarga', () async {
      var lista = [_sesion('1'), _sesion('2')];
      when(() => security.getActiveSessions()).thenAnswer((_) async => lista);
      when(() => security.revokeSession('2')).thenAnswer((_) async {
        lista = [_sesion('1')];
      });
      final c = build();
      c.listen(activeSessionsProvider, (_, __) {});
      final n = c.read(activeSessionsProvider.notifier);
      await n.load();

      await n.revokeSession('2');

      verify(() => security.revokeSession('2')).called(1);
      expect(c.read(activeSessionsProvider).value!.map((s) => s.id), ['1']);
    });

    test('revokeSession con fallo deja el error', () async {
      when(() => security.getActiveSessions())
          .thenAnswer((_) async => [_sesion('1')]);
      when(() => security.revokeSession(any())).thenThrow('No se pudo');
      final c = build();
      c.listen(activeSessionsProvider, (_, __) {});
      final n = c.read(activeSessionsProvider.notifier);
      await n.load();

      await n.revokeSession('1');

      expect(c.read(activeSessionsProvider).error, 'No se pudo');
    });

    test('revokeOtherSessions revoca y recarga', () async {
      var lista = [_sesion('1', actual: true), _sesion('2')];
      when(() => security.getActiveSessions()).thenAnswer((_) async => lista);
      when(() => security.revokeOtherSessions()).thenAnswer((_) async {
        lista = [_sesion('1', actual: true)];
      });
      final c = build();
      c.listen(activeSessionsProvider, (_, __) {});
      final n = c.read(activeSessionsProvider.notifier);
      await n.load();

      await n.revokeOtherSessions();

      expect(c.read(activeSessionsProvider).value, hasLength(1));
    });

    test('revokeOtherSessions con fallo deja el error', () async {
      when(() => security.getActiveSessions()).thenAnswer((_) async => []);
      when(() => security.revokeOtherSessions()).thenThrow('Falló');
      final c = build();
      c.listen(activeSessionsProvider, (_, __) {});
      final n = c.read(activeSessionsProvider.notifier);
      await n.load();

      await n.revokeOtherSessions();

      expect(c.read(activeSessionsProvider).error, 'Falló');
    });
  });

  group('changeEmailProvider', () {
    test('estado inicial sin error ni carga', () {
      final c = build();
      final s = c.read(changeEmailProvider);
      expect(s.isLoading, isFalse);
      expect(s.hasError, isFalse);
    });

    test('submit envía el correo y la contraseña', () async {
      when(() => security.changeEmail(
            newEmail: any(named: 'newEmail'),
            password: any(named: 'password'),
          )).thenAnswer((_) async {});
      final c = build();
      c.listen(changeEmailProvider, (_, __) {});

      await c
          .read(changeEmailProvider.notifier)
          .submit(newEmail: 'a@b.co', password: 'clave');

      verify(() => security.changeEmail(newEmail: 'a@b.co', password: 'clave'))
          .called(1);
      expect(c.read(changeEmailProvider).hasError, isFalse);
    });

    test('submit con fallo guarda el error', () async {
      when(() => security.changeEmail(
            newEmail: any(named: 'newEmail'),
            password: any(named: 'password'),
          )).thenThrow('Contraseña incorrecta');
      final c = build();
      c.listen(changeEmailProvider, (_, __) {});

      await c
          .read(changeEmailProvider.notifier)
          .submit(newEmail: 'a@b.co', password: 'mala');

      expect(c.read(changeEmailProvider).error, 'Contraseña incorrecta');
    });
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
