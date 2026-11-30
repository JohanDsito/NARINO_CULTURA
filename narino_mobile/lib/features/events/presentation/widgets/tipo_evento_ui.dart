import 'package:flutter/material.dart';

import '../../../../core/theme/nc_theme.dart';

/// Cómo se muestra un tipo de evento: nombre, ícono y acento de carnaval.
class TipoEventoUi {
  const TipoEventoUi(this.nombre, this.icono, this.acento);

  final String nombre;
  final IconData icono;
  final NcAccent Function(NcColors nc) acento;

  /// Registro de los tipos de `Event.Type`: agregar un tipo es una sola entrada aquí, no tres `switch`.
  static final Map<String, TipoEventoUi> registro = {
    'concierto': TipoEventoUi('Concierto', Icons.music_note_rounded, (nc) => nc.musica),
    'exposicion': TipoEventoUi('Exposición', Icons.palette_outlined, (nc) => nc.catalogo),
    'taller': TipoEventoUi('Taller', Icons.brush_outlined, (nc) => nc.naranjaA),
    'feria': TipoEventoUi('Feria', Icons.storefront_outlined, (nc) => nc.oroA),
    'espectaculo': TipoEventoUi('Espectáculo', Icons.theater_comedy_outlined, (nc) => nc.tomateA),
  };

  /// "Otro" y cualquier tipo que esta versión no conozca.
  static final TipoEventoUi otro = TipoEventoUi('Otro', Icons.celebration_outlined, (nc) => nc.azulA);

  static TipoEventoUi de(String tipo) => registro[tipo] ?? otro;
}
