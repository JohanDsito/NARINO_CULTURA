enum AuthStatus { initial, loading, authenticated, unauthenticated, error, registrationPending }

class AuthState {
  final AuthStatus status;
  final String? errorMessage;
  /// Campo del formulario al que corresponde el error (p. ej. `password`); `null` si es general.
  final String? errorField;
  /// Todos los errores por campo de la última respuesta (campo → mensaje).
  final Map<String, String> errorFields;
  /// Mensaje de la respuesta que no pertenece a ningún campo del formulario.
  final String? errorGeneral;
  /// Código que manda el servidor junto al mensaje (p. ej. `email_not_verified`).
  final String? errorCode;
  final String? successMessage;
  final String? role;

  const AuthState({
    this.status = AuthStatus.initial,
    this.errorMessage,
    this.errorField,
    this.errorFields = const {},
    this.errorGeneral,
    this.errorCode,
    this.successMessage,
    this.role,
  });

  AuthState copyWith({
    AuthStatus? status,
    String? errorMessage,
    String? errorField,
    Map<String, String>? errorFields,
    String? errorGeneral,
    String? errorCode,
    String? successMessage,
    String? role,
  }) =>
      AuthState(
        status: status ?? this.status,
        errorMessage: errorMessage,
        errorField: errorField,
        errorFields: errorFields ?? const {},
        errorGeneral: errorGeneral,
        errorCode: errorCode,
        successMessage: successMessage,
        role: role ?? this.role,
      );

  bool get isLoading => status == AuthStatus.loading;
  bool get hasError => errorMessage != null && errorMessage!.isNotEmpty;
  bool get isArtista => role?.toLowerCase() == 'artista';
}
