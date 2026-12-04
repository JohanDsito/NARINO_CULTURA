import '../../../core/utils/centavos.dart';

/// Un reclamo de «Tengo un problema» (V-0037, F, RF46) como lo ven el comprador y el artista.
class ReclamoModel {
  const ReclamoModel({
    required this.id,
    required this.motivo,
    this.motivoEtiqueta = '',
    this.descripcion = '',
    this.fotos = const [],
    required this.estado,
    this.estadoEtiqueta = '',
    this.direccionDeDevolucion = '',
    this.devueltaEl,
    this.razon = '',
    this.medioDelReembolso = '',
    this.referencia = '',
    this.monto = 0,
    this.necesitaCuenta = false,
    this.cuenta = '',
    this.respuestaDelArtista = '',
    this.fotosDelArtista = const [],
    this.respondioEl,
  });

  final String id;

  /// NO_LLEGO, DANADA, NO_CORRESPONDE, RETRACTO o CANCELAR.
  final String motivo;
  final String motivoEtiqueta;
  final String descripcion;

  /// Las fotos del comprador.
  final List<String> fotos;

  /// ABIERTO, POR_REEMBOLSAR, REEMBOLSADO o RECHAZADO.
  final String estado;
  final String estadoEtiqueta;
  final String direccionDeDevolucion;
  final DateTime? devueltaEl;

  /// La razón de la decisión de la administración.
  final String razon;

  /// '', WOMPI o TRANSFERENCIA.
  final String medioDelReembolso;
  final String referencia;

  /// Lo que se le devuelve al comprador (las obras de ese artista y el envío), en centavos.
  final int monto;

  /// Solo el comprador: le falta escribir la cuenta del reembolso por transferencia.
  final bool necesitaCuenta;

  /// Solo el comprador: «Bancolombia •••• 1234», o vacío.
  final String cuenta;

  /// Solo el artista: su versión para la administración, con sus fotos.
  final String respuestaDelArtista;
  final List<String> fotosDelArtista;
  final DateTime? respondioEl;

  bool get abierto => estado == 'ABIERTO';

  static List<String> _lista(Object? v) => [for (final x in (v as List?) ?? const []) '$x'];

  static DateTime? _fecha(Object? v) => DateTime.tryParse('${v ?? ''}')?.toLocal();

  factory ReclamoModel.fromJson(Map<String, dynamic> json) => ReclamoModel(
        id: '${json['id'] ?? ''}',
        motivo: '${json['reason'] ?? ''}',
        motivoEtiqueta: '${json['reason_display'] ?? ''}',
        descripcion: '${json['description'] ?? ''}',
        fotos: _lista(json['photos']),
        estado: '${json['status'] ?? 'ABIERTO'}',
        estadoEtiqueta: '${json['status_display'] ?? ''}',
        direccionDeDevolucion: '${json['return_address'] ?? ''}',
        devueltaEl: _fecha(json['returned_at']),
        razon: '${json['decision_note'] ?? ''}',
        medioDelReembolso: '${json['refund_method'] ?? ''}',
        referencia: '${json['refund_reference'] ?? ''}',
        monto: centavos(json['amount']),
        necesitaCuenta: json['needs_refund_account'] as bool? ?? false,
        cuenta: '${json['refund_account'] ?? ''}',
        respuestaDelArtista: '${json['artist_response'] ?? ''}',
        fotosDelArtista: _lista(json['artist_photos']),
        respondioEl: _fecha(json['artist_responded_at']),
      );
}
