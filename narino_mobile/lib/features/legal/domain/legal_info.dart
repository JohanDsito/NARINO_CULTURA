/// V-0037 (G): lo que dice `GET /legal/`: las versiones vigentes de los Términos y de la privacidad, y la comisión de
/// hoy (`"0"`, `"10"`, `"2.5"`), la misma que usa el cobro a los artistas.
class LegalInfo {
  const LegalInfo({required this.terminos, required this.privacidad, required this.comision});

  factory LegalInfo.fromJson(Map<String, dynamic> json) => LegalInfo(
        terminos: '${json['terms_version'] ?? ''}',
        privacidad: '${json['privacy_policy_version'] ?? ''}',
        comision: '${json['commission_percent'] ?? ''}',
      );

  final String terminos;
  final String privacidad;
  final String comision;

  /// El porcentaje como se escribe en español: con coma decimal.
  String get comisionConComa => comision.replaceAll('.', ',');
}
