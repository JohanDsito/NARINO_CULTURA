import 'package:narino_cultura/features/auctions/domain/auction_bid_model.dart';
import 'package:narino_cultura/features/auctions/domain/auction_model.dart';

/// Subasta de prueba. Las fechas se dan relativas a ahora (`inicio`, `cierre`)
/// para que la fase (programada, en vivo, cerrada) sea la deseada.
AuctionModel aucModel({
  String id = 'a1',
  String obraId = 'o1',
  String titulo = 'Carnaval de Negros y Blancos',
  String artista = 'María Torres',
  String? imagenUrl,
  double base = 400000,
  double actual = 400000,
  int totalPujas = 0,
  Duration inicio = const Duration(days: -1),
  Duration cierre = const Duration(hours: 5),
  String estado = 'activa',
  String? artistaId = 'artista-1',
  String? ganadorId,
  String? lider,
  String? orderId,
  List<AuctionBidModel> pujas = const [],
  double incremento = 0,
}) {
  final now = DateTime.now();
  return AuctionModel(
    id: id,
    obraId: obraId,
    obraTitulo: titulo,
    artistaNombre: artista,
    imagenUrl: imagenUrl,
    precioBase: base,
    precioActual: actual,
    totalPujas: totalPujas,
    fechaInicio: now.add(inicio),
    fechaCierre: now.add(cierre),
    estado: estado,
    ganadorNombre: null,
    ultimasPujas: pujas,
    artistaId: artistaId,
    ganadorId: ganadorId,
    pujadorLiderId: lider,
    orderId: orderId,
    incrementoMinimoPct: incremento,
  );
}
