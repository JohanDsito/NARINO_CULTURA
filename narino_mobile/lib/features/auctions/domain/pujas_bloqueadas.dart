import '../../../core/utils/glosario.dart';

/// El servidor rechazó la puja porque la cuenta tiene dos subastas ganadas sin pagar (#508): 403 con
/// `code: bids_blocked`. La pantalla deja de ofrecer pujar y muestra [Glosario.pujasBloqueadas].
class PujasBloqueadas implements Exception {
  const PujasBloqueadas();

  @override
  String toString() => Glosario.pujasBloqueadas;
}
