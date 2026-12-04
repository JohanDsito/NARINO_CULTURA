import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/events/domain/event_model.dart';
import 'package:narino_cultura/features/events/presentation/screens/event_detail_screen/evento_organiza.dart';

import '../../../support/cobd_canales.dart';
import '../../../support/test_helpers.dart';

void main() {
  Future<CobdCanales> pintar(WidgetTester tester, OrganizadorEvento o) async {
    final canales = CobdCanales(tester)..instalar();
    await tester.pumpWidget(wrap(Scaffold(body: EventoOrganiza(organizador: o))));
    return canales;
  }

  testWidgets('#512: «Organiza: nombre» con sus enlaces y el teléfono para llamar', (tester) async {
    final canales = await pintar(
      tester,
      const OrganizadorEvento(
        nombre: 'Lucía Paz',
        enlaces: {'instagram': 'https://instagram.com/lucia'},
        telefono: '+57 300 123-4567',
      ),
    );

    expect(find.text('Organiza: Lucía Paz', findRichText: true), findsOneWidget);
    expect(find.text('Instagram'), findsOneWidget);
    await tester.tap(find.text('+57 300 123-4567'));
    await tester.pumpAndSettle();
    expect(canales.abiertos.last, 'tel:+573001234567');
  });

  testWidgets('sin contacto publicado solo dice quién organiza', (tester) async {
    await pintar(tester, const OrganizadorEvento(nombre: 'Lucía Paz'));
    expect(find.text('Organiza: Lucía Paz', findRichText: true), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
    expect(find.text('Instagram'), findsNothing);
  });

  testWidgets('si no se puede abrir la llamada, lo dice', (tester) async {
    final canales = await pintar(tester, const OrganizadorEvento(nombre: 'Lucía', telefono: '3001234567'));
    canales.puedeAbrir = false;
    await tester.tap(find.text('3001234567'));
    await tester.pumpAndSettle();
    expect(find.text('No se pudo abrir la llamada.'), findsOneWidget);
  });
}
