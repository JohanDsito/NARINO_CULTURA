import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/core/theme/nc_theme.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';

import '../support/contraste_peor_caso.dart';

/// La pauta de contraste propia, con casos conocidos.
void main() {
  Future<void> montar(WidgetTester tester, Widget fondo, Color texto, {double tamano = 15}) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Stack(children: [
          Positioned.fill(child: fondo),
          Center(child: Text('Entra para descubrir la cultura de Nariño',
              style: TextStyle(color: texto, fontSize: tamano))),
        ]),
      ),
    ));
  }

  const gris = Color(0xFF626267); // el textSecondary claro anterior a RNF09
  const rosa = Color(0xFFF1B7CC); // el orbe magenta claro, donde es más fuerte
  const claro = Color(0xFFF5F5F7); // --bg claro

  testWidgets('gris sobre el rosa del orbe: falla con su razón real (≈3,6)', (tester) async {
    await montar(tester, const ColoredBox(color: rosa), gris);
    final r = await const ContrastePeorCaso().evaluate(tester);
    expect(r.passed, isFalse);
    expect(r.reason, contains('3.5'));
    expect(ContrastePeorCaso.contraste(gris, rosa), closeTo(3.58, 0.05));
  });

  testWidgets('gris sobre el fondo claro: pasa (≈5,6)', (tester) async {
    await montar(tester, const ColoredBox(color: claro), gris);
    expect((await const ContrastePeorCaso().evaluate(tester)).passed, isTrue);
  });

  testWidgets('texto grande en negrita: basta 3:1', (tester) async {
    const naranja = Color(0xFFC25A00);
    expect(ContrastePeorCaso.contraste(naranja, claro), inInclusiveRange(3.0, 4.5));
    await tester.pumpWidget(const MaterialApp(
      home: ColoredBox(color: claro, child: Center(child: Text('Título',
          style: TextStyle(color: naranja, fontSize: 20, fontWeight: FontWeight.w700)))),
    ));
    expect((await const ContrastePeorCaso().evaluate(tester)).passed, isTrue);
  });

  testWidgets('un texto con transparencia se mide con el color que se ve', (tester) async {
    await montar(tester, const ColoredBox(color: claro), gris.withValues(alpha: 0.4));
    expect((await const ContrastePeorCaso().evaluate(tester)).passed, isFalse);
  });

  testWidgets(
      'sobre el fondo de la app (orbes) con buen contraste real pasa',
      (tester) async {
    // El contador del catálogo: gris secundario oscuro de 13 px, a la altura del orbe magenta
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark,
      home: NcFondoCarnaval(
        child: Builder(builder: (context) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 212, 20, 0),
          // A todo el ancho, como en el catálogo: el rectángulo del texto abarca el degradado
          child: SizedBox(
            width: double.infinity,
            child: Text('45 obras', style: TextStyle(color: context.nc.textSecondary, fontSize: 13)),
          ),
        )),
      ),
    ));
    final propia = await const ContrastePeorCaso().evaluate(tester);
    expect(propia.passed, isTrue, reason: propia.reason);
  });

  testWidgets('los íconos y el texto con degradado no se miden; el texto bajo Opacity sí, con su opacidad', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: ColoredBox(
        color: claro,
        child: Column(children: [
          const Icon(Icons.favorite, color: claro), // del color del fondo: no es texto
          ShaderMask(
            shaderCallback: (r) => const LinearGradient(colors: [Colors.black, Colors.black]).createShader(r),
            child: const Text('Con degradado', style: TextStyle(color: claro)),
          ),
        ]),
      ),
    ));
    expect((await const ContrastePeorCaso().evaluate(tester)).passed, isTrue);

    await tester.pumpWidget(const MaterialApp(
      home: ColoredBox(
        color: claro,
        child: Center(child: Opacity(opacity: 0.3, child: Text('Desvanecido', style: TextStyle(color: gris)))),
      ),
    ));
    final r = await const ContrastePeorCaso().evaluate(tester);
    expect(r.passed, isFalse);
    expect(r.reason, contains('Desvanecido'));
  });

  testWidgets('las letras de un texto pegado no cuentan como fondo', (tester) async {
    // Una etiqueta gris con el precio naranja justo debajo, sin espacio: el anillo de la etiqueta toca el precio
    await tester.pumpWidget(const MaterialApp(
      home: ColoredBox(
        color: claro,
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text('1 obra', style: TextStyle(color: gris, fontSize: 13)),
            Text(r'$450.000', style: TextStyle(color: Color(0xFFB34700), fontSize: 20, fontWeight: FontWeight.w700)),
          ]),
        ),
      ),
    ));
    final r = await const ContrastePeorCaso().evaluate(tester);
    expect(r.passed, isTrue, reason: r.reason);
  });

  testWidgets('el día elegido del calendario cumple el contraste', (tester) async {
    // Dentro del círculo, el número blanco sobre #0055FF tiene 5,6:1. En la pantalla de eventos, las esquinas de la
    // línea asomaban fuera del círculo y, con el peor píxel, daban 1,7:1: por eso se usa el percentil 5
    tester.view.physicalSize = const Size(390 * 3, 844 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final dia = DateTime(2026, 11, 30);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light,
      home: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: NcCard(
            child: NcMonthCalendar(
                view: DateTime(2026, 11), selected: dia, markedDays: const {},
                onPrev: () {}, onNext: () {}, onSelect: (_) {}),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final r = await const ContrastePeorCaso().evaluate(tester);
    expect(r.passed, isTrue, reason: r.reason);
  });

  testWidgets('el texto de un componente inactivo no se mide (WCAG 1.4.3); el mismo texto activo sí', (tester) async {
    Widget dia({required bool inactivo}) => MaterialApp(
          home: ColoredBox(
            color: claro,
            child: Center(
              child: Semantics(
                enabled: inactivo ? false : null,
                child: const Opacity(opacity: 0.3, child: Text('29', style: TextStyle(color: gris, fontSize: 14))),
              ),
            ),
          ),
        );
    await tester.pumpWidget(dia(inactivo: true));
    expect((await const ContrastePeorCaso().evaluate(tester)).passed, isTrue);
    await tester.pumpWidget(dia(inactivo: false));
    expect((await const ContrastePeorCaso().evaluate(tester)).passed, isFalse);
  });
}
