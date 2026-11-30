/// El login se rechazó porque el correo aún no está verificado. El servidor lo
/// marca con `code: "email_not_verified"`; con ese código la pantalla ofrece
/// "Reenviar verificación".
class EmailNoVerificado extends FormatException {
  const EmailNoVerificado(super.message);

  static const String code = 'email_not_verified';
}
