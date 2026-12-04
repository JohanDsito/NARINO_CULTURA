import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/nc_theme.dart';

import '../../support/docs_md.dart';

/// Tokens visuales compartidos con la web. La fuente es docs/TOKENS_VISUALES.md: cada fila de sus tablas de color
/// tiene que valer lo mismo en el tema de la app, en claro y en oscuro. Si cambia un valor, se cambia en el
/// documento, en la web y en la app en el mismo PR.
void main() {
  final filas = filasDeTablas(leerDoc('TOKENS_VISUALES.md'),
      ['Uso', 'Variable web', 'Claro', 'Oscuro']);

  // Tokens que solo existen en la web (la app no tiene borde de campos ni sombra de tarjeta con esos valores)
  const soloWeb = {'--border-strong', '--shadow-card'};

  Color? base(NcColors c, String variable) => switch (variable) {
        '--bg' => c.bg,
        '--bg-card' => c.bgCard,
        '--bg-subtle' => c.bgSubtle,
        '--text-primary' => c.textPrimary,
        '--text-secondary' => c.textSecondary,
        '--text-muted' => c.textMuted,
        '--border' => c.border,
        _ => null,
      };

  NcAccent? acento(NcColors c, String nombre) => switch (nombre) {
        'azul' => c.azulA,
        'tomate' => c.tomateA,
        'naranja' => c.naranjaA,
        'oro' => c.oroA,
        'magenta' => c.magentaA,
        'verde' => c.successA,
        _ => null,
      };

  String argb(Color c) => '0x${c.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase()}';

  /// El color de la app para una variable de la web: base, o acento con tinta (`--x`), relleno (`--x-fill`) o
  /// tinte (`--x-tint`).
  Color? token(NcColors c, String variable) {
    final b = base(c, variable);
    if (b != null) return b;
    final m = RegExp(r'^--([a-z]+)(?:-(fill|tint))?$').firstMatch(variable);
    final a = m == null ? null : acento(c, m[1]!);
    if (a == null) return null;
    return switch (m![2]) { 'fill' => a.fill, 'tint' => a.tint, _ => a.ink };
  }

  test('el documento trae los colores base, los acentos y sus tintes', () {
    final variables = filas.map((f) => f['Variable web']).toSet();
    expect(variables, containsAll(['--bg', '--text-muted', '--border', '--azul', '--magenta-fill', '--verde-tint']));
    expect(variables, containsAll(soloWeb));
  });

  for (final f in filas) {
    final variable = f['Variable web']!;
    if (soloWeb.contains(variable)) continue;
    test('$variable (${f['Uso']}) vale lo mismo en la app, en claro y en oscuro',
        () {
      expect(token(NcColors.light, variable), isNotNull,
          reason: 'la app no tiene $variable: agrégalo al tema o márcalo como solo de la web');
      // Se compara en ARGB de 8 bits por canal, que es lo que escribe el documento: un alfa guardado como 0,10
      // en la app y el 26/255 de "0.10" son el mismo color en pantalla.
      expect(argb(token(NcColors.light, variable)!), argb(colorDeDoc(f['Claro']!)));
      expect(argb(token(NcColors.dark, variable)!), argb(colorDeDoc(f['Oscuro']!)));
    });
  }

  test('el relleno magenta no se usa como texto sobre fondo oscuro', () {
    // #E50050 sobre #050505 da 3,96:1: el texto usa la tinta #FF3377 (regla del documento).
    expect(NcColors.dark.magentaA.fill, colorDeDoc('#E50050'));
    expect(NcColors.dark.magentaA.ink, colorDeDoc('#FF3377'));
    expect(NcColors.dark.magentaA.ink, isNot(NcColors.dark.magentaA.fill));
  });

  test('colorDeDoc entiende #RRGGBB y rgba, y rechaza lo demás', () {
    expect(colorDeDoc('#0055FF'), const Color(0xFF0055FF));
    expect(colorDeDoc('rgba(0, 0, 0, 0.06)'), const Color(0x0F000000));
    expect(colorDeDoc('rgba(255, 0, 85, 0.16)'), const Color(0x29FF0055));
    expect(() => colorDeDoc('0 4px 24px'), throwsFormatException);
  });
}
