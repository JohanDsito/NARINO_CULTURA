import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Celular típico (390 x 844 lógicos a 3x). Se restaura al terminar la prueba.
void pantallaMovil(WidgetTester tester) => _pantalla(tester, 390, 844);

/// Android pequeño y común (360 x 640 lógicos a 3x).
void pantallaPequena(WidgetTester tester) => _pantalla(tester, 360, 640);

void _pantalla(WidgetTester tester, double ancho, double alto) {
  tester.view.devicePixelRatio = 3;
  tester.view.physicalSize = Size(ancho * 3, alto * 3);
  addTearDown(tester.view.reset);
}
