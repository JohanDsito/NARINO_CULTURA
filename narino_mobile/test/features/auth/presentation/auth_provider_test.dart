import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/core/network/api_error.dart';
import 'package:narino_cultura/core/network/campo_invalido.dart';
import 'package:narino_cultura/features/auth/domain/auth_state.dart';
import 'package:narino_cultura/features/auth/domain/email_no_verificado.dart';
import 'package:narino_cultura/features/auth/domain/user_model.dart';
import 'package:narino_cultura/features/auth/presentation/providers/auth_guard_provider.dart';
import 'package:narino_cultura/features/auth/presentation/providers/auth_provider.dart';
import 'package:narino_cultura/features/auth/presentation/providers/session_reset.dart';

import '../../../support/cobd_auth.dart';

void main() {
  late CobdRepoAuth repo;
  late ProviderContainer container;

  AuthNotifier notifier() => container.read(authProvider.notifier);
  AuthState state() => container.read(authProvider);

  setUpAll(() => ApiClient.instance.init());

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    repo = CobdRepoAuth();
    container = ProviderContainer(
        overrides: [authRepositoryProvider.overrideWithValue(repo)]);
    addTearDown(container.dispose);
  });

  test('el repositorio por defecto existe', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(authRepositoryProvider), isNotNull);
  });

  test('arranca sin sesión', () {
    expect(state().status, AuthStatus.unauthenticated);
  });

  group('login', () {
    test('éxito guarda el rol y devuelve el usuario', () async {
      repo.usuario = const UserModel(
          id: '1', email: 'a@a.co', nombre: 'Ana', rol: 'ARTISTA');
      final u = await notifier().login(email: 'a@a.co', password: 'Clave123');
      expect(u!.nombre, 'Ana');
      expect(state().status, AuthStatus.authenticated);
      expect(state().role, 'ARTISTA');
      expect(state().isArtista, isTrue);
      expect(repo.ingresos.single, (email: 'a@a.co', password: 'Clave123'));
    });

    test('pasa por loading mientras espera', () async {
      final f = notifier().login(email: 'a@a.co', password: 'x');
      expect(state().isLoading, isTrue);
      await f;
    });

    test('un FormatException muestra su mensaje', () async {
      repo.error = const FormatException('Correo o contraseña incorrectos.');
      final u = await notifier().login(email: 'a', password: 'b');
      expect(u, isNull);
      expect(state().status, AuthStatus.error);
      expect(state().errorMessage, 'Correo o contraseña incorrectos.');
      expect(state().hasError, isTrue);
    });

    test('un error de Dio sin traducir se traduce con ApiError', () async {
      repo.error = DioException(
          requestOptions: RequestOptions(path: '/x'),
          type: DioExceptionType.connectionError);
      await notifier().login(email: 'a', password: 'b');
      expect(state().errorMessage, ApiError.sinConexion);
    });

    test('cualquier otro error da el mensaje inesperado', () async {
      repo.error = StateError('boom');
      await notifier().login(email: 'a', password: 'b');
      expect(state().errorMessage, ApiError.inesperado);
    });
  });

  test('un login con correo sin verificar guarda el código del servidor',
      () async {
    repo.error = const EmailNoVerificado('Primero confirma tu correo.');
    await notifier().login(email: 'a', password: 'b');
    expect(state().errorCode, 'email_not_verified');
    expect(state().errorMessage, 'Primero confirma tu correo.');
    repo.error = const FormatException('Otro error.');
    await notifier().login(email: 'a', password: 'b');
    expect(state().errorCode, isNull);
  });

  group('register', () {
    test('éxito deja registro pendiente de verificar', () async {
      await notifier().register(
          firstName: 'Ana',
          lastName: 'Pérez',
          email: 'a@a.co',
          password: 'Clave123',
          role: 'ARTISTA');
      expect(state().status, AuthStatus.registrationPending);
      expect(repo.registros.single['rol'], 'ARTISTA');
    });

    test('un error queda en el estado', () async {
      repo.error = const FormatException('Ya existe una cuenta.');
      await notifier().register(
          firstName: 'Ana',
          lastName: 'Pérez',
          email: 'a@a.co',
          password: 'x',
          role: 'COMPRADOR');
      expect(state().status, AuthStatus.error);
      expect(state().errorMessage, 'Ya existe una cuenta.');
      expect(state().errorField, isNull);
    });

    test('un error de campo guarda el campo y su mensaje', () async {
      repo.error = const CampoInvalido('password', 'Clave no válida.');
      await notifier().register(
          firstName: 'Ana',
          lastName: 'Pérez',
          email: 'a@a.co',
          password: 'x',
          role: 'COMPRADOR');
      expect(state().errorField, 'password');
      expect(state().errorFields, {'password': 'Clave no válida.'});
      expect(state().errorMessage, 'Clave no válida.');
      notifier().clearError();
      expect(state().errorField, isNull);
      expect(state().errorFields, isEmpty);
      expect(state().errorMessage, isNull);
    });
  });

  group('clearFieldError', () {
    Future<void> conErrores({String? general}) async {
      repo.error = CampoInvalido('email', 'Ya existe.',
          otros: const {'phone': 'No válido.'}, general: general);
      await notifier().register(
          firstName: 'Ana',
          lastName: 'Pérez',
          email: 'a@a.co',
          password: 'x',
          role: 'COMPRADOR');
    }

    test('quita solo el error de ese campo', () async {
      await conErrores();
      notifier().clearFieldError('email');
      expect(state().errorFields, {'phone': 'No válido.'});
      expect(state().errorField, 'phone');
      expect(state().errorMessage, 'Ya existe.');
    });

    test('un campo sin error no cambia nada', () async {
      await conErrores();
      notifier().clearFieldError('password');
      expect(state().errorFields, {'email': 'Ya existe.', 'phone': 'No válido.'});
    });

    test('al quitar el último error de campo, el aviso general se queda',
        () async {
      await conErrores(general: 'Debes aceptar la política.');
      notifier().clearFieldError('email');
      notifier().clearFieldError('phone');
      expect(state().errorFields, isEmpty);
      expect(state().errorField, isNull);
      expect(state().errorGeneral, 'Debes aceptar la política.');
      expect(state().errorMessage, 'Debes aceptar la política.');
      expect(state().hasError, isTrue);
    });

    test('al quitar el último error de campo sin aviso general, se limpia todo',
        () async {
      await conErrores();
      notifier().clearFieldError('email');
      notifier().clearFieldError('phone');
      expect(state().hasError, isFalse);
      expect(state().errorFields, isEmpty);
    });

    test('si el error no era de campos, escribir en cualquiera lo limpia',
        () async {
      repo.error = const FormatException('Sin conexión.');
      await notifier().register(
          firstName: 'Ana',
          lastName: 'Pérez',
          email: 'a@a.co',
          password: 'x',
          role: 'COMPRADOR');
      notifier().clearFieldError('email');
      expect(state().hasError, isFalse);
    });
  });

  group('otros', () {
    test('logout cierra la sesión en el repositorio y limpia el estado',
        () async {
      await notifier().login(email: 'a', password: 'b');
      await notifier().logout();
      expect(repo.cierres, 1);
      expect(state().status, AuthStatus.unauthenticated);
      expect(state().role, isNull);
    });

    test('forceSignOut limpia sin tocar el repositorio', () async {
      await notifier().login(email: 'a', password: 'b');
      notifier().forceSignOut();
      expect(state().status, AuthStatus.unauthenticated);
      expect(repo.cierres, 0);
    });

    test('clearError y clearMessages borran los mensajes', () async {
      repo.error = const FormatException('mal');
      await notifier().login(email: 'a', password: 'b');
      notifier().clearError();
      expect(state().errorMessage, isNull);

      repo.error = const FormatException('mal');
      await notifier().login(email: 'a', password: 'b');
      notifier().clearMessages();
      expect(state().errorMessage, isNull);
      expect(state().successMessage, isNull);
    });
  });

  group('providers de guardia', () {
    test('isAuthenticatedProvider refleja si hay token guardado', () async {
      expect(await container.read(isAuthenticatedProvider.future), isFalse);
      FlutterSecureStorage.setMockInitialValues({'jwt_access_token': 'abc'});
      container.invalidate(isAuthenticatedProvider);
      expect(await container.read(isAuthenticatedProvider.future), isTrue);
    });

    test('isEmailVerifiedProvider usa el usuario actual', () async {
      repo.usuario = const UserModel(
          id: '1', email: 'a', nombre: 'A', rol: 'x', isVerified: false);
      expect(await container.read(isEmailVerifiedProvider.future), isFalse);
    });

    test('si no se puede consultar, se asume verificado', () async {
      repo.errorGetMe = 'sin red';
      expect(await container.read(isEmailVerifiedProvider.future), isTrue);
    });
  });

  test('resetUserSession invalida todos los providers del usuario', () {
    final invalidados = <ProviderOrFamily>[];
    resetUserSession(invalidados.add);
    expect(invalidados, userScopedProviders);
    expect(invalidados, contains(authProvider));
    expect(invalidados.length, greaterThan(10));
  });

  test('refreshUserData invalida los datos del usuario pero no la sesión', () {
    final invalidados = <ProviderOrFamily>[];
    refreshUserData(invalidados.add);
    expect(invalidados, userDataProviders);
    expect(invalidados, isNot(contains(authProvider)));
    expect(userScopedProviders, [authProvider, ...invalidados]);
  });
}
