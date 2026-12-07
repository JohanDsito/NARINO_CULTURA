import 'auction_bid_model.dart';

/// Modelo de dominio que representa una subasta asociada a una obra.
class AuctionModel {
  final String id;
  final String obraId;
  final String obraTitulo;
  final String artistaNombre;
  final String? imagenUrl;
  final double precioBase;
  final double precioActual;
  final int totalPujas;
  final DateTime fechaInicio;
  final DateTime fechaCierre;
  final String estado;
  final String? ganadorNombre;
  final List<AuctionBidModel> ultimasPujas;

  /// Id de USUARIO del vendedor (`seller` en el backend).
  final String? artistaId;
  final String? ganadorId;

  /// Id de usuario de quien va ganando (`highest_bidder`).
  final String? pujadorLiderId;

  /// Orden de pago del ganador (`payment_order_id`; solo la ve el ganador).
  final String? orderId;

  /// Cuánto debe subir cada puja, en porcentaje del precio actual
  /// (`min_increment_pct`, HU-27). 0 si el servidor no lo dice.
  final double incrementoMinimoPct;

  const AuctionModel({
    required this.id,
    required this.obraId,
    required this.obraTitulo,
    required this.artistaNombre,
    required this.imagenUrl,
    required this.precioBase,
    required this.precioActual,
    required this.totalPujas,
    required this.fechaInicio,
    required this.fechaCierre,
    required this.estado,
    required this.ganadorNombre,
    required this.ultimasPujas,
    this.artistaId,
    this.ganadorId,
    this.pujadorLiderId,
    this.orderId,
    this.incrementoMinimoPct = 0,
  });

  factory AuctionModel.fromJson(Map<String, dynamic> json) {
    final obraRaw = json['obra'];
    final obraMap = obraRaw is Map ? obraRaw.cast<String, dynamic>() : null;

    // Prices — English (backend) first, then Spanish (legacy)
    final rawPrecioBase =
        json['base_price'] ?? json['precio_base'] ?? json['precioBase'];
    final rawPrecioActual =
        json['current_price'] ?? json['precio_actual'] ?? json['precioActual'];

    final precioBase = rawPrecioBase is num
        ? rawPrecioBase.toDouble()
        : double.tryParse(rawPrecioBase?.toString() ?? '') ?? 0.0;
    final precioActual = rawPrecioActual is num
        ? rawPrecioActual.toDouble()
        : double.tryParse(rawPrecioActual?.toString() ?? '') ?? precioBase;

    // Dates — English (backend) first, then Spanish (legacy)
    final rawInicio =
        json['starts_at'] ?? json['fecha_inicio'] ?? json['fechaInicio'];
    final rawCierre =
        json['ends_at'] ?? json['fecha_cierre'] ?? json['fechaCierre'];

    final inicio =
        DateTime.tryParse(rawInicio?.toString() ?? '') ?? DateTime.now();
    final cierre =
        DateTime.tryParse(rawCierre?.toString() ?? '') ?? DateTime.now();

    final bidsRaw = json['ultimas_pujas'] ??
        json['bids'] ??
        json['pujas'] ??
        const <dynamic>[];
    final bidsList = (bidsRaw is List ? bidsRaw : const <dynamic>[])
        .whereType<Map>()
        .map((e) => AuctionBidModel.fromJson(e.cast<String, dynamic>()))
        .toList();

    final id = (json['id'] ?? json['obraId'])?.toString() ?? '';

    // artwork_id comes from backend as separate field; fallback to nested obra map
    final obraId = (json['artwork_id'] ??
            json['obra_id'] ??
            obraMap?['id'] ??
            json['obraId'])
        ?.toString() ??
        '';

    final obraTitulo = (json['artwork_title'] ??
            json['obra_titulo'] ??
            json['obraTitulo'] ??
            obraMap?['titulo'] ??
            obraMap?['nombre'])
        ?.toString();

    final artistaNombre =
        (json['artist_name'] ??
                json['artista_nombre'] ??
                json['artistaNombre'] ??
                json['artista'])
            ?.toString();

    final imagenUrl = (json['artwork_image_url'] ??
            json['imagen_url'] ??
            json['imagenUrl'] ??
            obraMap?['imagen_url'] ??
            obraMap?['imagen_principal'] ??
            obraMap?['imagen'])
        ?.toString();

    final totalPujas =
        json['bids_count'] ?? json['total_pujas'] ?? json['totalPujas'];
    final totalPujasInt = totalPujas is int
        ? totalPujas
        : (int.tryParse(totalPujas?.toString() ?? '') ?? bidsList.length);

    // Status — normalize to lowercase so comparisons like == 'activa' always work
    final estado =
        (json['status'] ?? json['estado'])?.toString().toLowerCase() ??
            'activa';

    // Winner — backend returns FK UUID in 'winner' field
    final ganadorId = (json['winner'] ??
            json['winner_id'] ??
            json['ganador_id'] ??
            json['ganadorId'])
        ?.toString();

    return AuctionModel(
      id: id,
      obraId: obraId,
      obraTitulo: obraTitulo ?? 'Obra',
      artistaNombre: artistaNombre ?? 'Artista',
      imagenUrl: (imagenUrl != null && imagenUrl.trim().isNotEmpty)
          ? imagenUrl.trim()
          : null,
      precioBase: precioBase,
      precioActual: precioActual,
      totalPujas: totalPujasInt,
      fechaInicio: inicio,
      fechaCierre: cierre,
      estado: estado,
      ganadorNombre:
          (json['ganador_nombre'] ?? json['ganadorNombre'] ?? json['ganador'])
              ?.toString(),
      ultimasPujas: bidsList,
      artistaId:
          (json['seller'] ?? json['artista_id'] ?? json['artistaId'])?.toString(),
      ganadorId: ganadorId,
      pujadorLiderId:
          (json['highest_bidder'] ?? json['highest_bidder_id'])?.toString(),
      orderId: (json['payment_order_id'] ?? json['order_id'] ?? json['orderId'])
          ?.toString(),
      incrementoMinimoPct:
          double.tryParse(json['min_increment_pct']?.toString() ?? '') ?? 0,
    );
  }

  /// La puja más baja que se acepta ahora (HU-27), con la regla del backend:
  /// el precio actual más el incremento, redondeado hacia arriba al peso, y
  /// siempre al menos un peso más. Se recalcula con cada puja en vivo.
  double get pujaMinima {
    final subida = double.parse(
            (precioActual * (100 + incrementoMinimoPct) / 100)
                .toStringAsFixed(6))
        .ceilToDouble();
    final unPesoMas = precioActual.floorToDouble() + 1;
    return subida > unPesoMas ? subida : unPesoMas;
  }

  AuctionModel copyWith({
    double? precioActual,
    int? totalPujas,
    String? estado,
    String? ganadorNombre,
    String? ganadorId,
    String? pujadorLiderId,
    String? orderId,
    List<AuctionBidModel>? ultimasPujas,
    DateTime? fechaCierre,
  }) {
    return AuctionModel(
      id: id,
      obraId: obraId,
      obraTitulo: obraTitulo,
      artistaNombre: artistaNombre,
      imagenUrl: imagenUrl,
      precioBase: precioBase,
      precioActual: precioActual ?? this.precioActual,
      totalPujas: totalPujas ?? this.totalPujas,
      fechaInicio: fechaInicio,
      fechaCierre: fechaCierre ?? this.fechaCierre,
      estado: estado ?? this.estado,
      ganadorNombre: ganadorNombre ?? this.ganadorNombre,
      ultimasPujas: ultimasPujas ?? this.ultimasPujas,
      artistaId: artistaId,
      ganadorId: ganadorId ?? this.ganadorId,
      pujadorLiderId: pujadorLiderId ?? this.pujadorLiderId,
      orderId: orderId ?? this.orderId,
      incrementoMinimoPct: incrementoMinimoPct,
    );
  }
}
