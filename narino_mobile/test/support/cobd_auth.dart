import 'package:narino_cultura/features/auth/data/auth_repository.dart';
import 'package:narino_cultura/features/auth/domain/user_model.dart';

/// Repositorio de autenticación controlado por el test: cada operación puede
/// fallar con [error] y se registra lo que la pantalla le pidió.
class CobdRepoAuth extends AuthRepository {
  CobdRepoAuth({
    this.usuario = const UserModel(
        id: '1', email: 'ana@correo.co', nombre: 'Ana', rol: 'COMPRADOR'),
  });

  UserModel usuario;

  /// Si no es null, login/registro/olvidé/reenviar lanzan esto.
  Object? error;
  Object? errorGetMe;

  /// Si no es null, login espera a que se complete.
  Future<void>? puerta;

  final List<({String email, String password})> ingresos = [];
  final List<Map<String, String>> registros = [];
  final List<String> recuperaciones = [];
  final List<String> reenvios = [];
  final List<({String token, String clave})> restablecimientos = [];
  int cierres = 0;

  @override
  Future<UserModel> login(
      {required String email, required String password}) async {
    ingresos.add((email: email, password: password));
    if (puerta != null) await puerta;
    if (error != null) throw error!;
    return usuario;
  }

  @override
  Future<void> register({
    required String firstName,
    required String lastName,
    String? phone,
    required String email,
    required String password,
    required String role,
  }) async {
    registros.add({
      'nombre': firstName,
      'apellido': lastName,
      'telefono': phone ?? '',
      'email': email,
      'password': password,
      'rol': role,
    });
    if (puerta != null) await puerta;
    if (error != null) throw error!;
  }

  @override
  Future<UserModel> getMe() async {
    if (errorGetMe != null) throw errorGetMe!;
    return usuario;
  }

  @override
  Future<void> forgotPassword(String email) async {
    recuperaciones.add(email);
    if (puerta != null) await puerta;
    if (error != null) throw error!;
  }

  @override
  Future<void> confirmPasswordReset(
      {required String token, required String newPassword}) async {
    restablecimientos.add((token: token, clave: newPassword));
    if (puerta != null) await puerta;
    if (error != null) throw error!;
  }

  @override
  Future<void> resendVerification({required String email}) async {
    reenvios.add(email);
    if (puerta != null) await puerta;
    if (error != null) throw error!;
  }

  final List<String> verificaciones = [];

  /// Lo que responde verifyEmail si no hay [error].
  String mensajeVerificacion = 'Tu correo quedó verificado. Ya puedes iniciar sesión.';

  @override
  Future<String> verifyEmail(String token) async {
    verificaciones.add(token);
    if (puerta != null) await puerta;
    if (error != null) throw error!;
    return mensajeVerificacion;
  }

  @override
  Future<void> logout() async {
    cierres++;
  }
}
