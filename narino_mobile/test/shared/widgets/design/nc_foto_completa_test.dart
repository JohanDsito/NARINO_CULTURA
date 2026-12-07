import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/shared/widgets/design/nc_foto_completa.dart';

import '../../../support/imagen_respaldo.dart';

void main() {
  final png = MemoryImage(base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=='));

  testWidgets('la foto entera sobre la misma foto desenfocada, con el margen pedido', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: SizedBox(
        width: 200,
        height: 200,
        child: NcFotoCompleta(imagen: png, margen: const EdgeInsets.only(bottom: 40)),
      ),
    ));
    RespaldosDeImagen.esperarFotoCompletaDesenfocada(tester);
    final margen = tester.widget<Padding>(find.descendant(of: find.byType(NcFotoCompleta), matching: find.byType(Padding)));
    expect(margen.padding, const EdgeInsets.only(bottom: 40));
  });
}
