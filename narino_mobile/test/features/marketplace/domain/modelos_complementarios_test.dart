import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/marketplace/domain/cart_item_model.dart';
import 'package:narino_cultura/features/marketplace/domain/favorite_model.dart';
import 'package:narino_cultura/features/marketplace/domain/marketplace_state.dart';
import 'package:narino_cultura/features/marketplace/domain/order_model.dart';

void main() {
  group('FavoriteModel.fromJson: de dónde sale el precio', () {
    test('prefiere artwork_price (formato del backend)', () {
      final f = FavoriteModel.fromJson({
        'artwork_price': '150000.00',
        'price': '1',
        'precio': '2',
      });
      expect(f.precio, 150000);
    });

    test('si no, usa price y, al final, precio', () {
      expect(FavoriteModel.fromJson({'price': '99000'}).precio, 99000);
      expect(FavoriteModel.fromJson({'precio': 500}).precio, 500);
    });

    test('sin ningún precio queda en null', () {
      expect(FavoriteModel.fromJson({'id': 'f1'}).precio, isNull);
    });

    test('estado en minúsculas y banderas de estado', () {
      final f = FavoriteModel.fromJson({'artwork_status': 'EN_SUBASTA'});
      expect(f.estado, 'en_subasta');
      expect(f.isEnSubasta, isTrue);
      expect(f.isDisponible, isFalse);
      expect(FavoriteModel.fromJson({'status': 'VENDIDA'}).isVendida, isTrue);
      expect(FavoriteModel.fromJson({}).isDisponible, isTrue);
    });

    test('la imagen vacía se descarta y se prueba la siguiente', () {
      final f = FavoriteModel.fromJson(
          {'artwork_image_url': '  ', 'main_image_url': 'https://x/a.png'});
      expect(f.imagenUrl, 'https://x/a.png');
    });
  });

  group('OrderModel.fromJson', () {
    test('seller_amount define lo que recibe el artista', () {
      final o = OrderModel.fromJson({
        'id': 'o1',
        'status': 'PAGADO',
        'total_amount': '300000',
        'seller_amount': '270000.50',
      });
      expect(o.montoVendedor, 270000.5);
      expect(o.montoVenta, 270000.5);
      expect(o.total, 300000);
    });

    test('#508: is_second_offer marca la oferta al segundo postor; sin el campo no lo es', () {
      expect(OrderModel.fromJson({'id': 'o1', 'is_second_offer': true}).esSegundaOferta, isTrue);
      expect(OrderModel.fromJson({'id': 'o1', 'is_second_offer': false}).esSegundaOferta, isFalse);
      // V-0037 (I): la compra de prueba del piloto
      expect(OrderModel.fromJson({'id': 'o1', 'is_pilot_test': true}).esDePrueba, isTrue);
      expect(OrderModel.fromJson({'id': 'o1'}).esDePrueba, isFalse);
      expect(OrderModel.fromJson({'id': 'o1'}).esSegundaOferta, isFalse);
    });

    test('sin seller_amount la venta vale el total', () {
      final o = OrderModel.fromJson({'id': 'o1', 'total': 800000});
      expect(o.montoVendedor, isNull);
      expect(o.montoVenta, 800000);
    });

    test('normaliza los estados del backend y expone banderas', () {
      OrderModel con(String s) => OrderModel.fromJson({'status': s});
      expect(con('PAGADO').isCompletado, isTrue);
      expect(con('CANCELADO').isFallido, isTrue);
      expect(con('REEMBOLSADO').isReembolsado, isTrue);
      expect(con('PENDIENTE').isPendiente, isTrue);
      expect(con('algo raro').isPendiente, isTrue);
      expect(OrderModel.fromJson({}).isPendiente, isTrue);
    });

    test('lee id desde order_id y las obras desde items', () {
      final o = OrderModel.fromJson({
        'order_id': 'abc',
        'created_at': '2026-11-06T10:00:00Z',
        'total_amount': 1250000,
        'items': [
          {
            'artwork': 'o1',
            'artwork_title': 'Cóndor',
            'artist_name': 'María',
            'price': '1250000',
            'artwork_image_url': 'https://x/i.png',
          },
        ],
        'comprobante_pdf_url': 'https://x/c.pdf',
        'wompi_payment_url': 'https://x/pay',
      });
      expect(o.id, 'abc');
      expect(o.items.single.obraTitulo, 'Cóndor');
      expect(o.items.single.precioFormateado, r'$1.250.000 COP');
      expect(o.totalFormateado, r'$1.250.000 COP');
      expect(o.comprobantePdfUrl, 'https://x/c.pdf');
      expect(o.wompiPaymentUrl, 'https://x/pay');
      expect(o.creadoEn.toUtc().year, 2026);
    });
  });

  group('CartItemModel', () {
    test('disponible depende del estado de la obra (sin importar mayúsculas)',
        () {
      expect(CartItemModel.fromJson({}).disponible, isTrue);
      expect(
          CartItemModel.fromJson({'artwork_status': 'disponible'}).disponible,
          isTrue);
      expect(CartItemModel.fromJson({'artwork_status': 'VENDIDA'}).disponible,
          isFalse);
    });

    test('lee el formato del backend y formatea el precio', () {
      final c = CartItemModel.fromJson({
        'id': 'c1',
        'artwork': 'o1',
        'artwork_title': 'Cóndor',
        'artist_name': 'María',
        'artwork_price': '2500000',
        'artwork_image_url': ' https://x/i.png ',
      });
      expect(c.obraId, 'o1');
      expect(c.precio, 2500000);
      expect(c.precioFormateado, r'$2.500.000 COP');
      expect(c.imagenUrl, 'https://x/i.png'); // sin espacios
    });
  });

  group('estados de la tienda', () {
    test('OrdersState: isLoading, hasError y copyWith', () {
      const s = OrdersState();
      expect(s.isLoading, isFalse);
      final cargando = s.copyWith(status: MarketplaceStatus.loading);
      expect(cargando.isLoading, isTrue);
      final conError = cargando.copyWith(errorMessage: 'x');
      expect(conError.hasError, isTrue);
      expect(conError.copyWith(clearError: true).hasError, isFalse);
    });

    test('FavoritesState: pending manda sobre la lista', () {
      final f = FavoriteModel.fromJson({'artwork_id': 'o1'});
      final s = FavoritesState(favorites: [f]);
      expect(s.isFavorite('o1'), isTrue);
      expect(s.copyWith(pending: {'o1': false}).isFavorite('o1'), isFalse);
      expect(s.copyWith(pending: {'o2': true}).isFavorite('o2'), isTrue);
      expect(s.copyWith(pending: {'o2': true}).isPending('o2'), isTrue);
      expect(s.hasError, isFalse);
      expect(s.copyWith(status: MarketplaceStatus.error).hasError, isTrue);
      expect(s.copyWith(status: MarketplaceStatus.loading).isLoading, isTrue);
    });

    test('FavoritesState.copyWith limpia errores cuando se pide', () {
      const s = FavoritesState(errorMessage: 'a', actionError: 'b');
      final limpio = s.copyWith(clearError: true, clearActionError: true);
      expect(limpio.errorMessage, isNull);
      expect(limpio.actionError, isNull);
    });
  });
}
