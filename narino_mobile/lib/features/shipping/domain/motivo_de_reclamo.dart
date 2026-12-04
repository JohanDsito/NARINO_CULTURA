/// Un motivo de «Tengo un problema» que el comprador puede reportar hoy (`claim_reasons`, V-0037, F).
class MotivoDeReclamo {
  const MotivoDeReclamo(this.codigo, this.etiqueta);

  /// NO_LLEGO, DANADA, NO_CORRESPONDE, RETRACTO o CANCELAR.
  final String codigo;
  final String etiqueta;

  factory MotivoDeReclamo.fromJson(Map<String, dynamic> json) =>
      MotivoDeReclamo('${json['code'] ?? ''}', '${json['label'] ?? ''}');
}
