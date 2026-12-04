import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/nc_theme.dart';
import 'package:narino_cultura/features/events/domain/event_types.dart';
import 'package:narino_cultura/features/events/presentation/widgets/tipo_evento_ui.dart';

/// NcAccent no define ==: se comparan sus cuatro colores, que es lo que se ve.
List<Object> colores(NcAccent a) => [a.fill, a.onFill, a.ink, a.tint];

void main() {
  test('el registro tiene cada tipo del backend menos "otro", que es el respaldo', () {
    expect({...TipoEventoUi.registro.keys, 'otro'}, EventTypes.all.toSet());
  });

  test('nombre, ícono y acento de cada tipo, en claro y en oscuro', () {
    final esperado = {
      'concierto': ('Concierto', Icons.music_note_rounded),
      'exposicion': ('Exposición', Icons.palette_outlined),
      'taller': ('Taller', Icons.brush_outlined),
      'feria': ('Feria', Icons.storefront_outlined),
      'espectaculo': ('Espectáculo', Icons.theater_comedy_outlined),
    };
    esperado.forEach((tipo, e) {
      expect(TipoEventoUi.de(tipo).nombre, e.$1, reason: tipo);
      expect(TipoEventoUi.de(tipo).icono, e.$2, reason: tipo);
    });
    for (final nc in [NcColors.light, NcColors.dark]) {
      expect(colores(TipoEventoUi.de('concierto').acento(nc)), colores(nc.musica));
      expect(colores(TipoEventoUi.de('exposicion').acento(nc)), colores(nc.catalogo));
      expect(colores(TipoEventoUi.de('taller').acento(nc)), colores(nc.naranjaA));
      expect(colores(TipoEventoUi.de('feria').acento(nc)), colores(nc.oroA));
      expect(colores(TipoEventoUi.de('espectaculo').acento(nc)), colores(nc.tomateA));
    }
  });

  test('"otro" y un tipo desconocido usan el respaldo', () {
    for (final tipo in ['otro', 'carnaval', '']) {
      final ui = TipoEventoUi.de(tipo);
      expect(ui.nombre, 'Otro', reason: tipo);
      expect(ui.icono, Icons.celebration_outlined, reason: tipo);
      expect(colores(ui.acento(NcColors.light)), colores(NcColors.light.azulA), reason: tipo);
    }
  });
}
