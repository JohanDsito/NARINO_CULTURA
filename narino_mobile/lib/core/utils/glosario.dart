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

  // Pago de subastas (#508): «Textos del pago de subastas» de `docs/GLOSARIO.md`, los mismos de la web.
  static const reglaDePago =
      'Si ganas, tienes 48 horas para pagar. Si no pagas dos subastas ganadas, se bloquean tus pujas.';
  static const pujasBloqueadas =
      'No puedes pujar: tienes dos subastas ganadas sin pagar. Escribe al equipo de Nariño Cultura para habilitarte.';
  static const ofertaPorTuPuja = 'Oferta por tu puja';
  static const noMeInteresa = 'No me interesa';
  static const rechazarOfertaTitulo = '¿Rechazar la oferta?';
  static const rechazarOfertaTexto = 'La obra vuelve al catálogo y no se te volverá a ofrecer.';
  static const ofertaRechazada = 'Rechazaste la oferta.';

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
    // Música recomendada (V-0033)
    'FOLLOWED_MUSICIAN': EtiquetaGlosario('Músico que sigues', 'Músico que sigues'),
    'GENRE': EtiquetaGlosario('Por tus géneros', 'Por tus géneros'),
    'NEW': EtiquetaGlosario('Nuevo', 'Nuevo'),
    'MOST_FOLLOWED': EtiquetaGlosario('Lo más seguido', 'Lo más seguido'),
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

/// Textos del perfil de todos los roles (#512): «Contacto y redes» en «Editar perfil», los enlaces y el contacto del
/// perfil musical y el organizador de un evento. Son los de `docs/GLOSARIO.md` («Textos del perfil y el contacto»), con
/// una prueba que los compara; la web usa los mismos en `src/constants/textos-perfil.ts`.
abstract final class TextosPerfil {
  static const miPerfil = 'Mi perfil';
  static const contactoYRedes = 'Contacto y redes';
  static const ayudaRedes = 'Pega el enlace o escribe tu @usuario.';
  static const sitioWeb = 'Sitio web';
  static const telefonoOpcional = 'Teléfono (opcional)';
  static const mostrarContactoPublico = 'Mostrar mi contacto y mis enlaces en público';
  static const ayudaContactoPublico =
      'Encendido, se ven junto a los eventos que organizas, con tu teléfono si lo diste. Apagado, nadie los ve.';
  static const revisaElEnlace = 'Revisa el enlace';
  static const contactoGuardado = 'Contacto y redes guardados.';
  static const perfilMusical = 'Perfil musical';
  static const enlacesMusica = 'Música y redes';
  static const contactoMusica = 'Contacto para presentaciones';
  static const correoContacto = 'Correo de contacto';
  static const correoReservas = 'Correo para reservas';
  static const revisaElCorreo = 'Revisa el correo';
  static const organiza = 'Organiza';

  /// Todos, con la clave del glosario, para compararlos con el documento.
  static const todos = {
    'miPerfil': miPerfil,
    'contactoYRedes': contactoYRedes,
    'ayudaRedes': ayudaRedes,
    'sitioWeb': sitioWeb,
    'telefonoOpcional': telefonoOpcional,
    'mostrarContactoPublico': mostrarContactoPublico,
    'ayudaContactoPublico': ayudaContactoPublico,
    'revisaElEnlace': revisaElEnlace,
    'contactoGuardado': contactoGuardado,
    'perfilMusical': perfilMusical,
    'enlacesMusica': enlacesMusica,
    'contactoMusica': contactoMusica,
    'correoContacto': correoContacto,
    'correoReservas': correoReservas,
    'revisaElCorreo': revisaElCorreo,
    'organiza': organiza,
  };
}
