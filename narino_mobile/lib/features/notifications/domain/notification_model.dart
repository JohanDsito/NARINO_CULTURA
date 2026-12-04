import '../../../core/utils/json_num.dart';
/// Modelo de dominio de una notificación de la bandeja (HU-B09).
///
/// Contrato del backend (`NotificationSerializer`):
/// `{id: uuid, type, title, body, data: {...}, read, read_at, created_at}`.
/// `data` trae los ids del recurso relacionado (`auction_id`, `event_id`,
/// `order_id`, ...) y una `url` pensada para la web.
class NotificationModel {
  final String id;
  final String tipo;
  final String titulo;
  final String descripcion;
  final DateTime creadoEn;
  final bool leida;
  final Map<String, dynamic> data;

  const NotificationModel({
    required this.id,
    required this.tipo,
    required this.titulo,
    required this.descripcion,
    required this.creadoEn,
    required this.leida,
    this.data = const {},
  });

  /// Id del recurso relacionado (subasta, evento, orden u obra), si existe.
  String? get referenciaId {
    for (final key in const [
      'auction_id',
      'event_id',
      'artwork_id',
      'order_id',
    ]) {
      final v = _idOTexto(data[key]);
      if (v != null) return v;
    }
    return null;
  }

  /// Ruta de la app móvil a la que lleva la notificación, o `null`.
  String? get ruta {
    // La oferta al segundo postor (#508) se paga o se rechaza en la orden, no en la subasta.
    final oferta = tipo.toUpperCase() == 'AUCTION_SECOND_OFFER' ? _idOTexto(data['order_id']) : null;
    if (oferta != null) return '/marketplace/order/$oferta';
    final auction = _idOTexto(data['auction_id']);
    if (auction != null) return '/auctions/$auction';
    final event = _idOTexto(data['event_id']);
    if (event != null) return '/events/$event';
    final artwork = _idOTexto(data['artwork_id']);
    if (artwork != null) return '/artworks/$artwork';
    // V-0037: los avisos de la entrega al artista traen la orden, pero él la ve en «Mis ventas» o en «Mis pagos»; el
    // detalle de la orden es del comprador
    final url = _idOTexto(data['url']);
    if (url == '/dashboard/sales') return '/marketplace/sales';
    if (url == '/dashboard/payouts') return '/profile/payouts';
    // «Completa tus datos para vender»: en el perfil están «Datos de pago» y «Envíos»
    if (tipo.toUpperCase() == 'DATOS_PARA_VENDER') return '/profile';
    final order = _idOTexto(data['order_id']);
    if (order != null) return '/marketplace/order/$order';
    // Sin ids, el backend manda la ruta de la web: se traduce a la de la app
    // (p. ej. la venta de una obra solo trae `/dashboard/sales`).
    return switch (url) {
      // RF40: el recordatorio lleva a editar el perfil del artista
      '/dashboard/profile' => '/profile/edit',
      // V-0035: el aviso del contacto público lleva a «Contacto y redes»
      '/profile' => '/profile/edit',
      '/orders' => '/marketplace/purchases',
      // Un pago que no se completó devolvió las obras al carrito: el aviso lleva a pagarlas
      '/checkout' => '/marketplace/cart',
      _ => null,
    };
  }

  NotificationModel copyWith({bool? leida}) => NotificationModel(
        id: id,
        tipo: tipo,
        titulo: titulo,
        descripcion: descripcion,
        creadoEn: creadoEn,
        leida: leida ?? this.leida,
        data: data,
      );

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    final created = json['created_at'] ?? json['creado_en'];
    final rawData = json['data'] ?? json['payload'];
    final readAt = json['read_at'];

    return NotificationModel(
      id: json['id']?.toString() ?? '',
      tipo: (json['type'] ?? json['tipo'] ?? '').toString(),
      titulo: (json['title'] ?? json['titulo'] ?? 'Notificación').toString(),
      descripcion: (json['body'] ?? json['descripcion'] ?? json['message'] ?? '')
          .toString(),
      creadoEn: DateTime.tryParse(created?.toString() ?? '')?.toLocal() ??
          DateTime.now(),
      leida: json['read'] == true ||
          json['leida'] == true ||
          (readAt != null && readAt.toString().isNotEmpty),
      data: rawData is Map ? Map<String, dynamic>.from(rawData) : const {},
    );
  }

  /// Como [textoNoVacio], pero el texto "null" también cuenta como vacío: hay ids que llegan así en `data`.
  static String? _idOTexto(Object? v) {
    final s = textoNoVacio(v);
    return s == 'null' ? null : s;
  }
}
