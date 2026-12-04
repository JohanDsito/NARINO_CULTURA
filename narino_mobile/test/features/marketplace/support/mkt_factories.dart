import 'package:narino_cultura/features/artworks/domain/artwork_model.dart';
import 'package:narino_cultura/features/marketplace/domain/cart_item_model.dart';
import 'package:narino_cultura/features/marketplace/domain/favorite_model.dart';
import 'package:narino_cultura/features/marketplace/domain/order_model.dart';
import 'package:narino_cultura/features/shipping/domain/envio_model.dart';

CartItemModel mktCartItem({
  String id = 'c1',
  String obraId = 'o1',
  String titulo = 'Cóndor Andino',
  String artista = 'María Torres',
  double precio = 320000,
  String estadoObra = 'DISPONIBLE',
}) =>
    CartItemModel(
      id: id,
      obraId: obraId,
      obraTitulo: titulo,
      artistaNombre: artista,
      precio: precio,
      estadoObra: estadoObra,
    );

FavoriteModel mktFavorite({
  String id = 'f1',
  String obraId = 'o1',
  String titulo = 'Cóndor Andino',
  String artista = 'María Torres',
  String estado = 'disponible',
  double? precio = 320000,
}) =>
    FavoriteModel(
      id: id,
      obraId: obraId,
      obraTitulo: titulo,
      artistaNombre: artista,
      estado: estado,
      precio: precio,
    );

OrderModel mktOrder({
  String id = '0a1b2c3d-1111-2222-3333-444455556666',
  String estado = 'pendiente',
  double total = 640000,
  DateTime? creadoEn,
  List<OrderItemModel>? items,
  String? comprobante,
  double? montoVendedor,
  bool segundaOferta = false,
  bool subasta = false,
  DateTime? pagarAntesDe,
  List<EnvioModel>? envios,
}) =>
    OrderModel(
      // V-0037: con la entrega ya elegida (recoger, gratis), la orden se puede pagar
      envios: envios ?? [mktEnvio()],
      esSegundaOferta: segundaOferta,
      esSubasta: subasta,
      pagarAntesDe: pagarAntesDe,
      id: id,
      estado: estado,
      total: total,
      creadoEn: creadoEn ?? DateTime(2026, 11, 6),
      items: items ??
          const [
            OrderItemModel(
                obraId: 'o1',
                obraTitulo: 'Cóndor Andino',
                artistaNombre: 'María Torres',
                precio: 320000),
            OrderItemModel(
                obraId: 'o2',
                obraTitulo: 'Luna de Pasto',
                artistaNombre: '',
                precio: 320000),
          ],
      comprobantePdfUrl: comprobante,
      montoVendedor: montoVendedor,
    );

/// Un envío para recoger, gratis y por despachar (V-0037).
EnvioModel mktEnvio({
  String id = 's1',
  String metodo = 'RECOGER',
  int costo = 0,
  String estado = 'POR_DESPACHAR',
}) =>
    EnvioModel(id: id, artista: 'María Torres', metodo: metodo, costo: costo, estado: estado);

ArtworkModel mktArtwork({
  String id = 'a1',
  String titulo = 'Cóndor Andino',
  double? precio = 320000,
  String estado = 'disponible',
}) =>
    ArtworkModel(
      id: id,
      titulo: titulo,
      descripcion: '',
      categoria: 'Pintura',
      precio: precio,
      estado: estado,
      imagenes: const [],
      artistaId: 'artista-1',
      artistaNombre: 'María Torres',
      viewsCount: 0,
      esFavorito: false,
      creadoEn: DateTime(2026, 1, 1),
    );
