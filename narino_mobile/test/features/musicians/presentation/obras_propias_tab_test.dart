import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/musicians/presentation/providers/musician_provider.dart';
import 'package:narino_cultura/features/musicians/presentation/screens/musician_detail_screen.dart';

import '../../../support/cobd_canales.dart';
import '../../../support/cobd_harness.dart';
import '../../../support/cobd_musicos.dart';

void main() {
  late CobdRepoMusicos repo;

  Future<void> abrir(WidgetTester tester, {bool esMio = true}) async {
    repo.miPerfil = esMio ? cobdMusico() : cobdMusico(slug: 'otro');
    cobdPantalla(tester, alto: 1800);
    CobdCanales(tester).instalar();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(cobdApp(
      const MusicianDetailScreen(slug: 'los-andinos'),
      destinos: ['/musicians/works/:id/edit'],
      overrides: [
        musicianRepositoryProvider.overrideWithValue(repo),
        currentUserRoleProvider.overrideWith((ref) async => 'artista'),
      ],
    ));
    await tester.pumpAndSettle();
  }

  setUp(() {
    repo = CobdRepoMusicos(
      detalle: cobdMusico(),
      obras: [cobdObra(id: 'w1', title: 'Canción 1'), cobdObra(id: 'w2', title: 'Canción 2')],
    );
  });

  Finder menu() => find.byTooltip('Opciones de la obra');

  testWidgets('quien no es el dueño no ve el menú de las obras', (tester) async {
    await abrir(tester, esMio: false);
    expect(find.text('Canción 1'), findsOneWidget);
    expect(menu(), findsNothing);
  });

  testWidgets('el dueño ve el menú en cada obra y Editar abre la edición',
      (tester) async {
    await abrir(tester);
    expect(menu(), findsNWidgets(2));

    await tester.tap(menu().first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Editar'));
    await tester.pumpAndSettle();

    expect(find.text('DESTINO /musicians/works/w1/edit'), findsOneWidget);
  });

  testWidgets('Borrar pide confirmación y, al aceptar, borra y recarga la lista',
      (tester) async {
    await abrir(tester);
    await tester.tap(menu().last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Borrar'));
    await tester.pumpAndSettle();
    expect(find.text('¿Borrar esta obra?'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Borrar'));
    await tester.pumpAndSettle();

    expect(repo.obrasBorradas, ['w2']);
    expect(find.text('Obra borrada'), findsOneWidget);
    expect(find.text('Canción 2'), findsNothing);
    expect(find.text('Canción 1'), findsOneWidget);
  });

  testWidgets('Cancelar en la confirmación no borra nada', (tester) async {
    await abrir(tester);
    await tester.tap(menu().first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Borrar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(repo.obrasBorradas, isEmpty);
    expect(find.text('Canción 1'), findsOneWidget);
  });

  testWidgets('si el servidor no deja borrar, avisa el motivo y conserva la obra',
      (tester) async {
    repo.errorBorrarObra = 'Sin conexión.';
    await abrir(tester);
    await tester.tap(menu().first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Borrar'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Borrar'));
    await tester.pumpAndSettle();

    expect(find.text('Sin conexión.'), findsOneWidget);
    expect(find.text('Canción 1'), findsOneWidget);
  });
}
