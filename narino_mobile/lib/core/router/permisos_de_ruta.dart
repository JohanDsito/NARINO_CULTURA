import 'package:flutter/foundation.dart';

/// Qué rol puede abrir cada ruta de la app, según la matriz de roles de V-0035 (`docs/auditoria/v0035_roles.md`).
/// Los botones ya no se le muestran a quien no tiene el rol; esto cubre a quien llega por un enlace o una notificación.
/// El back responde 403 de todos modos.
///
/// Los roles son los normalizados de `currentUserRoleProvider`: `artista`, `comprador`, `gestor` y `admin`.
const _artista = {'artista'};
const _quienUsa = {'artista', 'comprador', 'gestor'};
const _quienOrganiza = {'artista', 'gestor', 'admin'};

/// Patrón de la ruta (con `:id` o `:slug` como comodín) → roles que la abren. Lo que no está aquí lo abre cualquier
/// persona con sesión.
const permisosDeRuta = <String, Set<String>>{
  // Vender: obras, subastas, ventas y pagos son del artista
  '/artistic-profile': _artista,
  '/artworks/publish': _artista,
  '/profile/my-artworks': _artista,
  '/auctions/new': _artista,
  '/auctions/:id/edit': _artista,
  '/marketplace/sales': _artista,
  '/musicians/works/publish': _artista,
  '/musicians/works/:id/edit': _artista,
  '/profile/portfolio': _artista,
  '/profile/payouts': _artista,
  '/profile/payout-account': _artista,
  '/profile/shipping': _artista,
  '/profile/stats': _artista,
  // Editar una obra: su artista, o el administrador que la modera
  '/artworks/:id/edit': {'artista', 'admin'},
  // Comprar, pujar, seguir y favoritos: todos menos el administrador, que modera
  '/marketplace/cart': _quienUsa,
  '/marketplace/checkout': _quienUsa,
  '/marketplace/entrega': _quienUsa,
  '/profile/addresses': _quienUsa,
  '/profile/addresses/form': _quienUsa,
  '/marketplace/payment-result': _quienUsa,
  '/marketplace/purchases': _quienUsa,
  '/marketplace/favorites': _quienUsa,
  '/marketplace/order/:id': _quienUsa,
  '/payment/pending/:id': _quienUsa,
  '/auctions/history': _quienUsa,
  '/profile/following': _quienUsa,
  // Eventos: el artista los propone; el gestor y el administrador los publican
  '/events/new': _quienOrganiza,
  '/events/:id/edit': _quienOrganiza,
};

/// Lo que se le dice a quien llega a una ruta que su rol no tiene. Es el mismo texto de la web.
const sinPermisoDeRuta = 'Esa página no está disponible para tu cuenta.';

/// `true` si [rol] puede abrir [ruta]. Una ruta sin regla la abre cualquiera con sesión, y un rol desconocido
/// (`null`) solo las que no tienen regla.
bool rutaPermitida(String ruta, String? rol) {
  for (final regla in permisosDeRuta.entries) {
    if (_coincide(regla.key, ruta)) return rol != null && regla.value.contains(rol);
  }
  return true;
}

bool _coincide(String patron, String ruta) {
  final p = patron.split('/');
  final r = ruta.split('/');
  if (p.length != r.length) return false;
  for (var i = 0; i < p.length; i++) {
    if (p[i].startsWith(':')) {
      if (r[i].isEmpty) return false;
    } else if (p[i] != r[i]) {
      return false;
    }
  }
  return true;
}

/// Avisos de ruta sin permiso: el router lo cambia y la app muestra el mensaje en su `ScaffoldMessenger`.
final avisoSinPermiso = ValueNotifier<int>(0);
