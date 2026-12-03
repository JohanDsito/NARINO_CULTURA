/**
 * Textos del pago de subastas (#508): la regla de pago, el bloqueo de pujas y la oferta al segundo postor. Son los de
 * `docs/GLOSARIO.md` («Textos del pago de subastas»), con una prueba que los compara.
 */
export const TEXTOS_SUBASTA = {
  /** En la sala de subasta, para quien puede pujar. */
  reglaDePago: 'Si ganas, tienes 48 horas para pagar. Si no pagas dos subastas ganadas, se bloquean tus pujas.',
  /** Lo responde el backend (403) y la sala lo muestra con el botón de pujar deshabilitado. */
  pujasBloqueadas:
    'No puedes pujar: tienes dos subastas ganadas sin pagar. Escribe al equipo de Nariño Cultura para habilitarte.',
  ofertaPorTuPuja: 'Oferta por tu puja',
  noMeInteresa: 'No me interesa',
  rechazarOfertaTitulo: '¿Rechazar la oferta?',
  rechazarOfertaTexto: 'La obra vuelve al catálogo y no se te volverá a ofrecer.',
  ofertaRechazada: 'Rechazaste la oferta.',
  etiquetaPujasBloqueadas: 'Pujas bloqueadas',
  habilitarPujas: 'Habilitar pujas',
  pujasHabilitadas: 'Pujas habilitadas.',
} as const
