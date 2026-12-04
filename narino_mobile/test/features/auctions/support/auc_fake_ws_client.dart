import 'dart:async';

import 'package:narino_cultura/features/auctions/data/auction_ws_client.dart';

/// Cliente WebSocket falso: el test empuja mensajes con [emit] y observa
/// conexiones/cierres. No abre ninguna conexión real.
class AucFakeWsClient extends AuctionWsClient {
  final StreamController<dynamic> _ctrl = StreamController<dynamic>.broadcast();

  /// Ids con los que se llamó a `connect`.
  final List<String> connects = [];
  int closes = 0;

  /// Si es `true`, `connect` falla (la pantalla debe seguir funcionando).
  bool failConnect = false;

  /// Si no es null, `connect` espera a que se complete (simula la conexión lenta).
  Future<void>? esperaConnect;

  /// `true` mientras alguien escucha el stream (la pantalla debe cancelarse).
  bool get hayOyentes => _ctrl.hasListener;

  @override
  Stream<dynamic>? get stream => _ctrl.stream;

  @override
  Future<void> connect(String auctionId) async {
    connects.add(auctionId);
    if (esperaConnect != null) await esperaConnect;
    if (failConnect) throw StateError('sin tiempo real');
  }

  void emit(dynamic message) => _ctrl.add(message);

  void emitError(Object error) => _ctrl.addError(error);

  @override
  Future<void> close() async {
    closes++;
  }
}
