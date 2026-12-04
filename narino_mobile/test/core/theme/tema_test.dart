import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/app_colors.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/core/theme/app_typography.dart';
import 'package:narino_cultura/core/theme/nc_theme.dart';

void main() {
  group('NcColors', () {
    test('claro y oscuro son distintos y exponen sus atajos', () {
      const claro = NcColors.light;
      const oscuro = NcColors.dark;
      expect(claro.isDark, isFalse);
      expect(oscuro.isDark, isTrue);
      expect(claro.bg, isNot(oscuro.bg));

      for (final nc in [claro, oscuro]) {
        expect(nc.tomate, nc.tomateA.fill);
        expect(nc.naranja, nc.naranjaA.fill);
        expect(nc.oro, nc.oroA.fill);
        expect(nc.magenta, nc.magentaA.fill);
        expect(nc.success, nc.successA.fill);
        expect(nc.error, nc.tomateA.fill);
        expect(nc.azulA.fill, nc.azul);
        expect(nc.azulA.onFill, nc.onAzul);
        expect(nc.catalogo.fill, nc.magentaA.fill);
        expect(nc.tienda.fill, nc.naranjaA.fill);
        expect(nc.subastas.fill, nc.oroA.fill);
        expect(nc.enVivo.fill, nc.tomateA.fill);
        expect(nc.eventos.fill, nc.tomateA.fill);
        expect(nc.musica.fill, nc.azul);
      }
    });

    test('azulA tiene más opacidad de fondo en oscuro que en claro', () {
      expect(NcColors.dark.azulA.tint.a, greaterThan(NcColors.light.azulA.tint.a));
    });

    test('relleno de ítems, botón secundario y sombras según el modo', () {
      const claro = NcColors.light;
      const oscuro = NcColors.dark;
      expect(oscuro.itemFill.a, closeTo(0.03, 0.01));
      expect(claro.itemFill.a, closeTo(0.02, 0.01));
      expect(oscuro.secondaryFill.a, closeTo(0.10, 0.01));
      expect(claro.secondaryFill.a, closeTo(0.05, 0.01));
      expect(oscuro.shadow.single.color.a, greaterThan(claro.shadow.single.color.a));
      expect(claro.tintedShadow(Colors.red).single.color.a, closeTo(0.12, 0.01));
      expect(oscuro.tintedShadow(Colors.red).single.color.a, closeTo(0.22, 0.01));
      expect(oscuro.glow, hasLength(1));
      expect(claro.glow, isEmpty);
    });

    test('degradados de marca', () {
      const nc = NcColors.light;
      expect(nc.borderGradient.colors, hasLength(2));
      expect(nc.brandGradient.colors.last, nc.magenta);
      expect(nc.carnavalGradient.colors, hasLength(5));
      expect(nc.fiestaGradient.colors.last, nc.magenta);
      expect(nc.titleGradient.colors.first, Colors.white);
    });

    test('copyWith devuelve lo mismo y lerp elige según t', () {
      const claro = NcColors.light;
      const oscuro = NcColors.dark;
      expect(claro.copyWith(), same(claro));
      expect(claro.lerp(oscuro, 0.2), same(claro));
      expect(claro.lerp(oscuro, 0.8), same(oscuro));
      expect(claro.lerp(null, 0.8), same(claro));
    });
  });

  group('context.nc', () {
    testWidgets('usa la extensión del tema', (tester) async {
      late NcColors visto;
      await tester.pumpWidget(MaterialApp(
        theme: AppTheme.dark,
        home: Builder(builder: (c) {
          visto = c.nc;
          return const SizedBox();
        }),
      ));
      expect(visto.isDark, isTrue);
    });

    testWidgets('sin extensión se deduce del brillo del tema', (tester) async {
      late NcColors claro;
      late NcColors oscuro;
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData.light(),
        home: Builder(builder: (c) {
          claro = c.nc;
          return const SizedBox();
        }),
      ));
      await tester.pumpWidget(MaterialApp(
        theme: ThemeData.dark(),
        home: Builder(builder: (c) {
          oscuro = c.nc;
          return const SizedBox();
        }),
      ));
      await tester.pump(const Duration(seconds: 1));
      expect(claro.isDark, isFalse);
      expect(oscuro.isDark, isTrue);
    });
  });

  group('AppTheme', () {
    test('claro y oscuro tienen su brillo y los tokens Carnaval', () {
      expect(AppTheme.light.brightness, Brightness.light);
      expect(AppTheme.dark.brightness, Brightness.dark);
      expect(AppTheme.light.extension<NcColors>()!.isDark, isFalse);
      expect(AppTheme.dark.extension<NcColors>()!.isDark, isTrue);
    });

    test('los estados de la barra de navegación usan azul al seleccionar', () {
      for (final tema in [AppTheme.light, AppTheme.dark]) {
        final nc = tema.extension<NcColors>()!;
        final nav = tema.navigationBarTheme;
        final texto = nav.labelTextStyle!;
        expect(texto.resolve({WidgetState.selected})!.color, nc.azul);
        expect(texto.resolve({})!.color, nc.textSecondary);
        final icono = nav.iconTheme!;
        expect(icono.resolve({WidgetState.selected})!.color, nc.azul);
        expect(icono.resolve({})!.color, nc.textSecondary);
      }
    });

    test('interruptor, casilla y radio cambian con la selección', () {
      for (final tema in [AppTheme.light, AppTheme.dark]) {
        final nc = tema.extension<NcColors>()!;
        final sw = tema.switchTheme;
        expect(sw.trackColor!.resolve({WidgetState.selected}), nc.azul);
        expect(sw.trackColor!.resolve({}), nc.bgSubtle);
        expect(sw.trackOutlineColor!.resolve({}), Colors.transparent);

        final cb = tema.checkboxTheme;
        expect(cb.fillColor!.resolve({WidgetState.selected}), nc.azul);
        expect(cb.fillColor!.resolve({}), Colors.transparent);
        expect(cb.checkColor!.resolve({}), nc.onAzul);

        final rd = tema.radioTheme;
        expect(rd.fillColor!.resolve({WidgetState.selected}), nc.azul);
        expect(rd.fillColor!.resolve({}), nc.textSecondary);
      }
    });

    test('otros estados dependientes del tema se resuelven sin error', () {
      for (final tema in [AppTheme.light, AppTheme.dark]) {
        for (final estados in [
          <WidgetState>{},
          {WidgetState.selected},
          {WidgetState.disabled},
          {WidgetState.pressed},
          {WidgetState.focused},
        ]) {
          final sw = tema.switchTheme;
          sw.thumbColor?.resolve(estados);
          tema.elevatedButtonTheme.style?.backgroundColor?.resolve(estados);
          tema.elevatedButtonTheme.style?.foregroundColor?.resolve(estados);
          tema.textButtonTheme.style?.foregroundColor?.resolve(estados);
          tema.outlinedButtonTheme.style?.side?.resolve(estados);
          tema.filledButtonTheme.style?.backgroundColor?.resolve(estados);
        }
      }
    });
  });

  group('AppTypography', () {
    testWidgets('todos los estilos usan Inter con su tamaño y color',
        (tester) async {
      const c = Color(0xFF123456);
      final estilos = <String, (TextStyle, double)>{
        'displayBlack': (AppTypography.displayBlack(color: c), 34),
        'displayBold': (AppTypography.displayBold(color: c), 24),
        'displaySemiBold': (AppTypography.displaySemiBold(color: c), 19),
        'quoteItalic': (AppTypography.quoteItalic(color: c), 18),
        'quoteSemiBold': (AppTypography.quoteSemiBold(color: c), 17),
        'bodyLarge': (AppTypography.bodyLarge(color: c), 16),
        'bodyMedium': (AppTypography.bodyMedium(color: c), double.nan),
        'bodySmall': (AppTypography.bodySmall(color: c), double.nan),
        'labelSemiBold': (AppTypography.labelSemiBold(color: c), double.nan),
        'labelMedium': (AppTypography.labelMedium(color: c), 13),
        'caption': (AppTypography.caption(color: c), 11),
        'eventTime': (AppTypography.eventTime(color: c), 12),
        'kicker': (AppTypography.kicker(color: c), 13),
        'buttonText': (AppTypography.buttonText(color: c), 15),
        'price': (AppTypography.price(color: c), 20),
      };
      estilos.forEach((nombre, par) {
        final (estilo, tam) = par;
        expect(estilo.color, c, reason: nombre);
        expect(estilo.fontFamily, contains('Inter'), reason: nombre);
        if (!tam.isNaN) expect(estilo.fontSize, tam, reason: nombre);
      });
      expect(AppTypography.quoteItalic().fontStyle, FontStyle.italic);
      expect(AppTypography.displayBlack().fontWeight, FontWeight.w800);
      expect(AppTypography.displayBlack().letterSpacing, closeTo(-0.04 * 34, 0.001));
    });
  });

  test('AppColors tiene la paleta definida', () {
    expect(AppColors.azulNeon, isA<Color>());
    expect(AppColors.tomate, isA<Color>());
  });
}
