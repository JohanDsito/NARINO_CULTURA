import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/network/campo_invalido.dart';
import '../../data/auth_repository.dart';
import '../../domain/auth_state.dart';
import '../../domain/email_no_verificado.dart';
import '../../domain/user_model.dart';
import '../../../../core/providers/sin_estado_tras_desechar.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository();
});

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final repository = ref.read(authRepositoryProvider);
  return AuthNotifier(repository);
});

class AuthNotifier extends StateNotifier<AuthState>
    with SinEstadoTrasDesechar<AuthState> {
  AuthNotifier(this._repository)
      : super(const AuthState(status: AuthStatus.unauthenticated));

  final AuthRepository _repository;

  Future<UserModel?> login({
    required String email,
    required String password,
  }) async {
    state = state.copyWith(
      status: AuthStatus.loading,
      errorMessage: null,
      successMessage: null,
    );

    try {
      final user = await _repository.login(email: email, password: password);
      state = state.copyWith(
        status: AuthStatus.authenticated,
        role: user.rol,
        errorMessage: null,
        successMessage: null,
      );
      return user;
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.error,
        errorMessage: _mapError(e),
        errorCode: e is EmailNoVerificado ? EmailNoVerificado.code : null,
        successMessage: null,
      );
      return null;
    }
  }

  Future<void> register({
    required String firstName,
    required String lastName,
    String? phone,
    required String email,
    required String password,
    required String role,
  }) async {
    state = state.copyWith(
      status: AuthStatus.loading,
      errorMessage: null,
      successMessage: null,
    );

    try {
      await _repository.register(
        firstName: firstName,
        lastName: lastName,
        phone: phone,
        email: email,
        password: password,
        role: role,
      );
      state = state.copyWith(
        status: AuthStatus.registrationPending,
        errorMessage: null,
        successMessage: null,
      );
    } catch (e) {
      state = state.copyWith(
        status: AuthStatus.error,
        errorMessage: _mapError(e),
        errorField: e is CampoInvalido ? e.campo : null,
        errorFields: e is CampoInvalido ? e.errores : null,
        errorGeneral: e is CampoInvalido ? e.general : null,
        successMessage: null,
      );
    }
  }

  Future<void> logout() async {
    await _repository.logout();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  void forceSignOut() {
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  void clearError() {
    state = state.copyWith(errorMessage: null, errorField: null);
  }

  /// Limpia el error de un solo campo: los de los demás campos y el aviso general
  /// siguen. Si el error no era de campos, se limpia todo como antes.
  void clearFieldError(String campo) {
    if (state.errorFields.isEmpty) return clearError();
    if (!state.errorFields.containsKey(campo)) return;
    final restantes = Map.of(state.errorFields)..remove(campo);
    if (restantes.isEmpty && state.errorGeneral == null) return clearError();
    state = state.copyWith(
      status: state.status,
      // Sin más campos con error, lo que queda por mostrar es el aviso general.
      errorMessage: restantes.isEmpty ? state.errorGeneral : state.errorMessage,
      errorField: restantes.isEmpty ? null : restantes.keys.first,
      errorFields: restantes,
      errorGeneral: state.errorGeneral,
      errorCode: state.errorCode,
    );
  }

  void clearMessages() {
    state = state.copyWith(errorMessage: null, successMessage: null);
  }

  /// El repositorio ya traduce los errores de la API a `FormatException`
  /// con un mensaje para el usuario; esto cubre lo que llegue sin traducir.
  String _mapError(Object error) {
    if (error is CampoInvalido) return error.mensaje;
    if (error is FormatException) return error.message;
    if (error is DioException) return ApiError.message(error);
    return ApiError.inesperado;
  }
}
