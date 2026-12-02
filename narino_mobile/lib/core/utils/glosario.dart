/// Glosario de estados y roles: una sola etiqueta por valor del backend, la
/// misma en la web y en la app (tabla de `docs/GLOSARIO.md`).
///
/// Las tablas van por valor del backend (`DISPONIBLE`, `PAGADO`...). La app guarda
/// algunos estados con otro nombre interno (`completado` para PAGADO, `fallido`
/// para CANCELADO); [pedidoValor] hace la traducción sin tocar el valor interno.
class EtiquetaGlosario {
  const EtiquetaGlosario(this.etiqueta, this.plural);

  /// Para una insignia o un campo: "Disponible".
  final String etiqueta;

  /// Para pestañas y filtros: "Disponibles".
  final String plural;
}

abstract final class Glosario {
  /// Campo del código que llega por correo para restablecer la contraseña. Ningún texto visible dice «token»
  /// (`docs/GLOSARIO.md`, «Textos de la cuenta»; la web usa los mismos).
  static const campoCodigo = 'Código del correo';
  static const codigoObligatorio = 'Escribe el código que te llegó al correo.';

  static const Map<String, EtiquetaGlosario> obra = {
    'DISPONIBLE': EtiquetaGlosario('Disponible', 'Disponibles'),
    'EN_SUBASTA': EtiquetaGlosario('En subasta', 'En subasta'),
    'VENDIDA': EtiquetaGlosario('Vendida', 'Vendidas'),
    'INACTIVA': EtiquetaGlosario('Inactiva', 'Inactivas'),
  };

  /// Liquidación al artista (`Payout.Status`, #480).
  static const Map<String, EtiquetaGlosario> liquidacion = {
    'PENDIENTE': EtiquetaGlosario('Pendiente', 'Pendientes'),
    'PAGADA': EtiquetaGlosario('Pagada', 'Pagadas'),
    'ANULADA': EtiquetaGlosario('Anulada', 'Anuladas'),
  };

  /// Etiqueta de una liquidación; un estado que la app no conoce se muestra como «Pendiente».
  static String liquidacionEtiqueta(String valor) => (liquidacion[valor] ?? liquidacion['PENDIENTE']!).etiqueta;

  static const Map<String, EtiquetaGlosario> subasta = {
    'PENDIENTE': EtiquetaGlosario('En revisión', 'En revisión'),
    'ACTIVA': EtiquetaGlosario('En curso', 'En curso'),
    'CERRADA': EtiquetaGlosario('Finalizada', 'Finalizadas'),
    'CANCELADA': EtiquetaGlosario('Cancelada', 'Canceladas'),
  };

  static const Map<String, EtiquetaGlosario> pedido = {
    'PENDIENTE': EtiquetaGlosario('Pendiente', 'Pendientes'),
    'PAGADO': EtiquetaGlosario('Pagado', 'Pagados'),
    'CANCELADO': EtiquetaGlosario('Cancelado', 'Cancelados'),
    'REEMBOLSADO': EtiquetaGlosario('Reembolsado', 'Reembolsados'),
  };

  /// Los roles no tienen plural (la tabla lo marca con "—"); se repite la etiqueta.
  static const Map<String, EtiquetaGlosario> rol = {
    'ARTISTA': EtiquetaGlosario('Artista', 'Artista'),
    'COMPRADOR': EtiquetaGlosario('Comprador', 'Comprador'),
    'GESTOR_CULTURAL': EtiquetaGlosario('Gestor cultural', 'Gestor cultural'),
    'ADMINISTRADOR': EtiquetaGlosario('Administrador', 'Administrador'),
  };

  /// Tipo de perfil de artista (RF41). No tiene plural: se repite la etiqueta.
  static const Map<String, EtiquetaGlosario> perfil = {
    'INDIVIDUAL': EtiquetaGlosario('Creador individual', 'Creador individual'),
    'TALLER': EtiquetaGlosario('Taller o agrupación', 'Taller o agrupación'),
  };

  /// Un tipo de perfil que esta versión no conoce se muestra como «Creador individual».
  static String perfilEtiqueta(String valor) =>
      (perfil[valor.toUpperCase()] ?? perfil['INDIVIDUAL']!).etiqueta;

  /// Motivo de una recomendación (RF31). No tiene plural: se repite la etiqueta.
  static const Map<String, EtiquetaGlosario> recomendacion = {
    'FOLLOWED_ARTIST': EtiquetaGlosario('Artista que sigues', 'Artista que sigues'),
    'CATEGORY': EtiquetaGlosario('Por tus categorías', 'Por tus categorías'),
    'POPULAR': EtiquetaGlosario('Popular esta semana', 'Popular esta semana'),
    'EVENT_TYPE': EtiquetaGlosario('Por tus eventos', 'Por tus eventos'),
    'UPCOMING': EtiquetaGlosario('Próximamente', 'Próximamente'),
  };

  /// Un motivo que esta versión no conoce se muestra como «Recomendado».
  static String motivoRecomendacion(String valor) =>
      recomendacion[valor]?.etiqueta ?? 'Recomendado';

  /// Valor del backend para el estado interno de un pedido.
  static String pedidoValor(String interno) => switch (interno) {
        'completado' => 'PAGADO',
        'fallido' => 'CANCELADO',
        _ => interno.toUpperCase(),
      };

  /// Valor del backend para el rol interno de la app.
  static String rolValor(String interno) => switch (interno) {
        'gestor' => 'GESTOR_CULTURAL',
        'admin' => 'ADMINISTRADOR',
        _ => interno.toUpperCase(),
      };

  static String obraEtiqueta(String estado) =>
      (obra[estado.toUpperCase()] ?? obra['DISPONIBLE']!).etiqueta;

  static String obraPlural(String estado) =>
      (obra[estado.toUpperCase()] ?? obra['DISPONIBLE']!).plural;

  static String subastaEtiqueta(String estado) =>
      (subasta[estado.toUpperCase()] ?? subasta['PENDIENTE']!).etiqueta;

  static String subastaPlural(String estado) =>
      (subasta[estado.toUpperCase()] ?? subasta['PENDIENTE']!).plural;

  static String pedidoEtiqueta(String interno) =>
      (pedido[pedidoValor(interno)] ?? pedido['PENDIENTE']!).etiqueta;

  static String pedidoPlural(String interno) =>
      (pedido[pedidoValor(interno)] ?? pedido['PENDIENTE']!).plural;

  /// Etiqueta de un rol interno; un rol desconocido se muestra como "Visitante".
  static String rolEtiqueta(String? interno) =>
      rol[rolValor(interno ?? '')]?.etiqueta ?? 'Visitante';
}
