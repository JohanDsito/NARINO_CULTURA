/// Roles que el backend permite en el auto-registro.
enum RegisterRol {
  artista('ARTISTA'),
  comprador('COMPRADOR');

  const RegisterRol(this.valor);

  /// Valor que espera la API.
  final String valor;
}
