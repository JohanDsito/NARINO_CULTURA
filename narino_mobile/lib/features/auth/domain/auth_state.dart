enum AuthStatus { initial, loading, authenticated, unauthenticated, error, registrationPending }

class AuthState {
  final AuthStatus status;
  final String? errorMessage;
  /// Campo del formulario al que corresponde el error (p. ej. `password`); `null` si es general.
  final String? errorField;
  final String? successMessage;
  final String? role;

  const AuthState({
    this.status = AuthStatus.initial,
    this.errorMessage,
    this.errorField,
    this.successMessage,
    this.role,
  });

  AuthState copyWith({
    AuthStatus? status,
    String? errorMessage,
    String? errorField,
    String? successMessage,
    String? role,
  }) =>
      AuthState(
        status: status ?? this.status,
        errorMessage: errorMessage,
        errorField: errorField,
        successMessage: successMessage,
        role: role ?? this.role,
      );

  bool get isLoading => status == AuthStatus.loading;
  bool get hasError => errorMessage != null && errorMessage!.isNotEmpty;
  bool get isArtista => role?.toLowerCase() == 'artista';
}
