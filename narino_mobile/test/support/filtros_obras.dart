import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/my_artworks_screen/mis_obras_filtros.dart';

/// En un celular los cuatro contadores no caben a la vez: es una lista
/// horizontal. Desplaza la lista hasta que [texto] (p. ej. "Vendidas") se vea.
Future<Finder> mostrarFiltro(WidgetTester tester, String texto) async {
  final lista = find.descendant(
      of: find.byType(MisObrasFiltros), matching: find.byType(Scrollable));
  final filtro = find.text(texto);
  // La lista construye solo lo cercano: se arrastra hacia donde esté el filtro.
  for (final sentido in [-200.0, 200.0]) {
    for (var i = 0; i < 6 && filtro.evaluate().isEmpty; i++) {
      await tester.drag(lista, Offset(sentido, 0));
      await tester.pump();
    }
  }
  await tester.ensureVisible(filtro);
  await tester.pumpAndSettle();
  return filtro;
}
