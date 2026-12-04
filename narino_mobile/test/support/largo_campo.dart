import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Largo máximo (`maxLength`) del campo con esa etiqueta. MO-EXP-02: debe ser el de `Limites`, el mismo que usa la
/// web (`limites.ts`), para que las dos corten igual.
int? largoDelCampo(WidgetTester tester, String etiqueta) => tester
    .widget<TextField>(find.byWidgetPredicate(
        (w) => w is TextField && w.decoration?.labelText == etiqueta))
    .maxLength;
