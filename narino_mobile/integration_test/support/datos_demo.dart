/// Datos que crea `python manage.py seed_demo --confirmar` en el backend local
/// (Backend/narinocultura_backend/apps/system/management/commands/seed_demo.py).
/// Las pruebas los esperan tal cual: si cambian allá, cambian aquí.
class DatosDemo {
  DatosDemo._();

  /// Obras disponibles (categoría Pintura).
  static const String obraVolcan = 'Volcán Galeras E2E';
  static const String obraLaguna = 'Laguna de la Cocha E2E';

  /// Obras que muestra el catálogo: las 4 disponibles y la que está en subasta.
  static const int obrasPublicas = 5;

  /// Única categoría.
  static const String categoria = 'Pintura';

  /// Obra en subasta activa.
  static const String obraSubasta = 'Santuario de Las Lajas E2E';

  /// Evento publicado.
  static const String evento = 'Concierto andino E2E';
  static const String lugarEvento = 'Teatro Imperial, Pasto';
}
