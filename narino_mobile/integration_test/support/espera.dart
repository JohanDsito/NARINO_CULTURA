import 'package:flutter_test/flutter_test.dart';

/// Esperas con tope para las pruebas en dispositivo.
///
/// Reemplazan a `pumpAndSettle`, que nunca se asienta en pantallas con
/// animaciones continuas (el brillo de los esqueletos, los puntos de
/// «escribiendo», el punto «en vivo»). Bombean de a 100 ms hasta que se cumple
/// la condición que importa y fallan con un mensaje claro si no llega a tiempo.
class Espera {
  Espera._();

  static const Duration topePorDefecto = Duration(seconds: 20);
  static const Duration _paso = Duration(milliseconds: 100);

  /// Espera a que [finder] encuentre al menos un widget.
  static Future<void> hasta(
    WidgetTester tester,
    Finder finder, {
    Duration tope = topePorDefecto,
  }) =>
      hastaQue(tester, () => finder.evaluate().isNotEmpty,
          descripcion: () => 'aparezca ${finder.describeMatch(Plurality.many)}',
          tope: tope);

  /// Espera a que [finder] deje de encontrar widgets.
  static Future<void> hastaQueNo(
    WidgetTester tester,
    Finder finder, {
    Duration tope = topePorDefecto,
  }) =>
      hastaQue(tester, () => finder.evaluate().isEmpty,
          descripcion: () =>
              'desaparezca ${finder.describeMatch(Plurality.many)}',
          tope: tope);

  /// Espera a que [condicion] sea verdadera.
  ///
  /// [descripcion] se arma solo si se agota el tiempo: convertir un finder a
  /// texto recorre el árbol, y justo después de `pumpWidget` hay elementos
  /// desmontados que lo hacen fallar.
  static Future<void> hastaQue(
    WidgetTester tester,
    bool Function() condicion, {
    required String Function() descripcion,
    Duration tope = topePorDefecto,
  }) async {
    final fin = DateTime.now().add(tope);
    while (DateTime.now().isBefore(fin)) {
      await tester.pump(_paso);
      if (condicion()) return;
    }
    throw TestFailure('Pasaron ${tope.inSeconds} s sin que ${descripcion()}.');
  }

  /// Deja correr la app un rato fijo (para mediciones), sin pumpAndSettle.
  static Future<void> durante(WidgetTester tester, Duration tiempo) async {
    final fin = DateTime.now().add(tiempo);
    while (DateTime.now().isBefore(fin)) {
      await tester.pump(_paso);
    }
  }
}
