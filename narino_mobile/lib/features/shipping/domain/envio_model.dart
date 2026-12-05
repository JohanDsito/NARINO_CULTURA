import '../../../core/utils/centavos.dart';
import 'motivo_de_reclamo.dart';
import 'reclamo_model.dart';

/// El envío de una orden y un artista (V-0037): cómo se entrega, a quién y a dónde, el plazo y en qué va.
class EnvioModel {
  const EnvioModel({
    required this.id,
    this.artista = '',
    required this.metodo,
    this.costo = 0,
    this.destinatario = '',
    this.telefono,
    this.municipio = '',
    this.departamento = '',
    this.direccion,
    this.barrio,
    this.indicaciones,
    this.puntoDeEntrega,
    this.horario,
    this.codigo = '',
    this.diasDespacho = 0,
    this.despacharAntesDe,
    required this.estado,
    this.transportadora = '',
    this.guia = '',
    this.enlaceGuia = '',
    this.comprobante = '',
    this.confirmadoPor = '',
    this.enviadoEl,
    this.entregadoEl,
    this.reclamo,
    this.motivos = const [],
  });

  final String id;
  final String artista;

  /// `ENVIO` o `RECOGER`.
  final String metodo;

  /// En centavos.
  final int costo;
  final String destinatario;

  /// null para el artista cuando la venta ya se cerró (Ley 1581).
  final String? telefono;
  final String municipio;
  final String departamento;
  final String? direccion;
  final String? barrio;
  final String? indicaciones;

  /// El punto y el horario para recoger: null mientras la orden no esté pagada.
  final String? puntoDeEntrega;
  final String? horario;

  /// El código para recoger: solo lo ve el comprador, con la orden pagada.
  final String codigo;
  final int diasDespacho;
  final DateTime? despacharAntesDe;

  /// `Shipment.Status`: POR_DESPACHAR, ENVIADO, LISTO_PARA_RECOGER, ENTREGADO, EN_RECLAMO o CANCELADO.
  final String estado;

  /// Nombre de la transportadora («Envía»).
  final String transportadora;
  final String guia;
  final String enlaceGuia;
  final String comprobante;

  /// '', COMPRADOR, ARTISTA o AUTOMATICA.
  final String confirmadoPor;
  final DateTime? enviadoEl;
  final DateTime? entregadoEl;

  /// El reclamo de «Tengo un problema» (F, RF46), si lo hay.
  final ReclamoModel? reclamo;

  /// Lo que el comprador puede reportar hoy; no viene en «Mis ventas».
  final List<MotivoDeReclamo> motivos;

  bool get esRecoger => metodo == 'RECOGER';

  static String? _texto(Object? v) => v?.toString();

  static DateTime? _fecha(Object? v) => DateTime.tryParse('${v ?? ''}');

  factory EnvioModel.fromJson(Map<String, dynamic> json) => EnvioModel(
        id: '${json['id'] ?? ''}',
        artista: '${json['artist_name'] ?? ''}',
        metodo: '${json['method'] ?? 'ENVIO'}',
        costo: centavos(json['cost']),
        destinatario: '${json['recipient_name'] ?? ''}',
        telefono: _texto(json['recipient_phone']),
        municipio: '${json['municipality_name'] ?? ''}',
        departamento: '${json['department_name'] ?? ''}',
        direccion: _texto(json['address_line']),
        barrio: _texto(json['neighborhood']),
        indicaciones: _texto(json['instructions']),
        puntoDeEntrega: _texto(json['pickup_address']),
        horario: _texto(json['pickup_schedule']),
        codigo: '${json['pickup_code'] ?? ''}',
        diasDespacho: json['dispatch_days'] as int? ?? 0,
        despacharAntesDe: _fecha(json['dispatch_due_date']),
        estado: '${json['status'] ?? 'POR_DESPACHAR'}',
        transportadora: '${json['carrier_display'] ?? ''}',
        guia: '${json['tracking_number'] ?? ''}',
        enlaceGuia: '${json['tracking_url'] ?? ''}',
        comprobante: '${json['proof_image_url'] ?? ''}',
        confirmadoPor: '${json['delivery_confirmed_by'] ?? ''}',
        enviadoEl: _fecha(json['shipped_at'])?.toLocal(),
        entregadoEl: _fecha(json['delivered_at'])?.toLocal(),
        reclamo: json['claim'] is Map<String, dynamic> ? ReclamoModel.fromJson(json['claim'] as Map<String, dynamic>) : null,
        motivos: [
          for (final m in ((json['claim_reasons'] as List?) ?? const []).cast<Map<String, dynamic>>())
            MotivoDeReclamo.fromJson(m),
        ],
      );

  /// «Municipio, Departamento».
  String get lugar => departamento.isEmpty ? municipio : '$municipio, $departamento';
}
