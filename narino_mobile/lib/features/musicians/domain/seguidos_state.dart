import 'musician_model.dart';

// ─── A quién sigo ─────────────────────────────────────────────────────────────

/// Estado de «seguir» de lista, detalle y tarjetas (V-0032). Lo que dice el servidor viene en cada músico
/// ([MusicianModel.isFollowing]); [cambios] guarda lo que la persona hizo en esta sesión y manda sobre eso. Así el botón
/// nunca depende de una carga aparte que pudo fallar.
class SeguidosState {
  const SeguidosState({this.cambios = const {}});

  /// slug → si quedó siguiéndolo, según lo último que hizo en esta sesión.
  final Map<String, bool> cambios;

  bool sigue(MusicianModel m) => cambios[m.slug] ?? m.isFollowing;

  /// +1 / −1 / 0 respecto al conteo que trajo el servidor con ese mismo músico.
  int delta(MusicianModel m) => (sigue(m) ? 1 : 0) - (m.isFollowing ? 1 : 0);
}
