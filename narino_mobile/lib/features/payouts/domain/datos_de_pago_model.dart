/// «Datos de pago» del artista (#480): el titular, el documento y una cuenta bancaria o un Nequi.
class DatosDePagoModel {
  const DatosDePagoModel({
    required this.titular,
    required this.tipoDocumento,
    required this.numeroDocumento,
    required this.medio,
    this.banco = '',
    this.tipoCuenta = '',
    this.numeroCuenta = '',
    this.celularNequi = '',
  });

  final String titular;

  /// `CC`, `CE`, `NIT` o `PASAPORTE`.
  final String tipoDocumento;
  final String numeroDocumento;

  /// `BANCO` o `NEQUI`.
  final String medio;
  final String banco;

  /// `AHORROS` o `CORRIENTE` (vacío con Nequi).
  final String tipoCuenta;
  final String numeroCuenta;
  final String celularNequi;

  bool get esNequi => medio == 'NEQUI';

  factory DatosDePagoModel.fromJson(Map<String, dynamic> json) => DatosDePagoModel(
        titular: json['holder_name']?.toString() ?? '',
        tipoDocumento: json['document_type']?.toString() ?? 'CC',
        numeroDocumento: json['document_number']?.toString() ?? '',
        medio: json['method']?.toString() ?? 'BANCO',
        banco: json['bank_name']?.toString() ?? '',
        tipoCuenta: json['account_type']?.toString() ?? '',
        numeroCuenta: json['account_number']?.toString() ?? '',
        celularNequi: json['nequi_phone']?.toString() ?? '',
      );

  /// Con Nequi no se mandan los datos del banco (y al revés): el backend borra los del otro medio.
  Map<String, dynamic> toJson() => {
        'holder_name': titular,
        'document_type': tipoDocumento,
        'document_number': numeroDocumento,
        'method': medio,
        'bank_name': esNequi ? '' : banco,
        'account_type': esNequi ? '' : tipoCuenta,
        'account_number': esNequi ? '' : numeroCuenta,
        'nequi_phone': esNequi ? celularNequi : '',
      };
}
