import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/router/permisos_de_ruta.dart';

void main() {
  group('rutaPermitida (V-0035)', () {
    test('vender es del artista', () {
      for (final ruta in ['/artworks/publish', '/auctions/new', '/auctions/7/edit', '/profile/payouts']) {
        expect(rutaPermitida(ruta, 'artista'), isTrue, reason: ruta);
        for (final rol in ['comprador', 'gestor', 'admin']) {
          expect(rutaPermitida(ruta, rol), isFalse, reason: '$rol en $ruta');
        }
      }
    });

    test('comprar, pujar y seguir: todos menos el administrador', () {
      for (final ruta in ['/marketplace/cart', '/marketplace/order/a1', '/auctions/history', '/profile/following']) {
        for (final rol in ['artista', 'comprador', 'gestor']) {
          expect(rutaPermitida(ruta, rol), isTrue, reason: '$rol en $ruta');
        }
        expect(rutaPermitida(ruta, 'admin'), isFalse, reason: ruta);
      }
    });

    test('editar una obra: su artista o el administrador que modera', () {
      expect(rutaPermitida('/artworks/5/edit', 'artista'), isTrue);
      expect(rutaPermitida('/artworks/5/edit', 'admin'), isTrue);
      expect(rutaPermitida('/artworks/5/edit', 'gestor'), isFalse);
    });

    test('eventos: los proponen el artista y los publican el gestor y el administrador', () {
      for (final rol in ['artista', 'gestor', 'admin']) {
        expect(rutaPermitida('/events/new', rol), isTrue, reason: rol);
        expect(rutaPermitida('/events/3/edit', rol), isTrue, reason: rol);
      }
      expect(rutaPermitida('/events/new', 'comprador'), isFalse);
    });

    test('una ruta sin regla la abre cualquiera; un rol desconocido solo esas', () {
      expect(rutaPermitida('/profile', 'comprador'), isTrue);
      expect(rutaPermitida('/artworks/5', 'admin'), isTrue);
      expect(rutaPermitida('/profile', null), isTrue);
      expect(rutaPermitida('/marketplace/cart', null), isFalse);
    });

    test('el comodín exige un segmento y el largo debe coincidir', () {
      expect(rutaPermitida('/auctions//edit', 'comprador'), isTrue);
      expect(rutaPermitida('/auctions/7/edit/otra', 'comprador'), isTrue);
    });
  });
}
