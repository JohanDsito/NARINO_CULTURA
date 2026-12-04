import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/features/profile/data/account_security_repository.dart';
import 'package:narino_cultura/features/profile/domain/pendientes_de_la_cuenta.dart';
import 'package:narino_cultura/features/profile/presentation/providers/account_security_provider.dart';
import 'package:narino_cultura/core/network/api_client.dart';

import '../../../../support/profile_fake_secure_storage.dart';

class _MockSecurity extends Mock implements AccountSecurityRepository {}

void main() {
  late _MockSecurity security;
  late Map<String, String> storage;

  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    storage = installProfileFakeSecureStorage();
    ApiClient.instance.init();
  });

  setUp(() {
    security = _MockSecurity();
    storage.clear();
  });

  ProviderContainer build() {
    final c = ProviderContainer(overrides: [
      accountSecurityRepositoryProvider.overrideWithValue(security),
    ]);
    addTearDown(c.dispose);
    c.listen(deleteAccountProvider, (_, __) {});
    return c;
  }

  test('el repositorio de seguridad por defecto es el real', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(accountSecurityRepositoryProvider),
        isA<AccountSecurityRepository>());
  });

  group('deleteAccountProvider', () {
    test('elimina la cuenta y borra los tokens', () async {
      storage['jwt_access_token'] = 'a';
      storage['jwt_refresh_token'] = 'r';
      when(() => security.deleteAccount(password: any(named: 'password')))
          .thenAnswer((_) async {});
      final c = build();

      await c.read(deleteAccountProvider.notifier).submit(password: 'clave');

      verify(() => security.deleteAccount(password: 'clave')).called(1);
      expect(c.read(deleteAccountProvider).hasError, isFalse);
      expect(storage, isEmpty);
    });

    test('un fallo al eliminar deja el error', () async {
      when(() => security.deleteAccount(password: any(named: 'password')))
          .thenThrow('Contraseña incorrecta');
      final c = build();

      await c.read(deleteAccountProvider.notifier).submit(password: 'mala');

      expect(c.read(deleteAccountProvider).error, 'Contraseña incorrecta');
    });

    // V-0037: lo que impide eliminarla lo dice el backend; la app no lo revisa por su cuenta
    test('con algo por cerrar deja la lista del backend y no borra los tokens', () async {
      storage['jwt_access_token'] = 'a';
      const pendientes = PendientesDeLaCuenta('Antes de eliminar tu cuenta, cierra lo que tienes pendiente.',
          ['Tienes 1 subasta activa: espera a que termine antes de eliminar tu cuenta.']);
      when(() => security.deleteAccount(password: any(named: 'password'))).thenThrow(pendientes);
      final c = build();

      await c.read(deleteAccountProvider.notifier).submit(password: 'clave');

      expect(c.read(deleteAccountProvider).error, same(pendientes));
      expect(storage, {'jwt_access_token': 'a'});
    });
  });
}
