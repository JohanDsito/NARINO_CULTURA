import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_model.dart';
import 'package:narino_cultura/features/events/domain/event_model.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen/afiche_carrusel.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen/carrusel_afiches.dart';
import 'package:narino_cultura/shared/widgets/design/nc_foto_completa.dart';

import '../../../../support/covb_app.dart';
import '../../../../support/imagen_respaldo.dart';

EventModel _evento(String id, {String? afiche, DateTime? fecha}) => EventModel(
      id: id,
      nombre: 'Evento $id',
      tipo: 'taller',
      fecha: fecha ?? DateTime(2026, 12, 12, 19),
      fechaFin: (fecha ?? DateTime(2026, 12, 12, 19)).add(const Duration(hours: 2)),
      lugar: 'Pasto',
      flyerUrl: afiche,
      artistasRelacionados: const [],
      esDestacado: false,
      esPasado: false,
      estaSuscrito: false,
    );

void main() {
  Future<void> abrir(WidgetTester tester, List<EventModel> eventos, {bool sinMovimiento = false}) async {
    tester.view.physicalSize = const Size(400, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(covbApp(
      Scaffold(
        body: Builder(
          builder: (context) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: sinMovimiento),
            child: const Padding(padding: EdgeInsets.all(20), child: CarruselAfiches()),
          ),
        ),
      ),
      overrides: [
        homeUpcomingEventsProvider.overrideWith((ref, limit) async => eventos),
        homeFeaturedArtworksProvider.overrideWith((ref, limit) async => const <ArtworkModel>[]),
      ],
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
  }

  test('afichesVigentes deja solo los que tienen afiche, en orden y hasta ocho', () {
    final eventos = [
      _evento('sin'),
      _evento('vacio', afiche: ''),
      for (var i = 0; i < 9; i++) _evento('a$i', afiche: 'https://img.test/$i.png'),
    ];
    expect(afichesVigentes(eventos).map((e) => e.id), ['a0', 'a1', 'a2', 'a3', 'a4', 'a5', 'a6', 'a7']);
  });

  testWidgets('sin afiches vigentes queda la obra destacada', (tester) async {
    await abrir(tester, [_evento('1')]);
    expect(find.byType(AficheCarrusel), findsNothing);
    expect(find.textContaining('CARNAVAL DE NEGROS Y BLANCOS'), findsOneWidget);
  });

  testWidgets('un afiche: completo, con su nombre y fecha, sin puntos, y abre el evento', (tester) async {
    await abrir(tester, [_evento('1', afiche: 'https://img.test/1.png')]);
    expect(find.text('Evento 1'), findsOneWidget);
    expect(find.textContaining('sábado 12 de diciembre'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp(r'Evento 1, .* \(1 de 1\)')), findsOneWidget);
    expect(find.byType(AnimatedContainer), findsNothing);

    final r = RespaldosDeImagen(tester);
    expect(r.placeholder, isA<SizedBox>());
    expect(r.error, isA<SizedBox>());
    final cargada = r.cargada;
    expect(cargada, isA<NcFotoCompleta>());
    await r.mostrar(cargada);
    RespaldosDeImagen.esperarFotoCompletaDesenfocada(tester);
  });

  testWidgets('tocar el afiche abre su evento', (tester) async {
    await abrir(tester, [_evento('7', afiche: 'https://img.test/7.png')]);
    await tester.tap(find.byType(AficheCarrusel));
    await tester.pumpAndSettle();
    expect(find.text('ruta: /events/7'), findsOneWidget);
  });

  testWidgets('varios: pasa solo cada 6 s, se desliza a mano y vuelve al primero', (tester) async {
    await abrir(tester, [
      _evento('a', afiche: 'https://img.test/a.png'),
      _evento('b', afiche: 'https://img.test/b.png'),
    ]);
    expect(find.byType(AnimatedContainer), findsNWidgets(2));
    expect(find.text('Evento a'), findsOneWidget);

    await tester.pump(kIntervaloAfiches);
    await tester.pumpAndSettle();
    expect(find.text('Evento b'), findsOneWidget);

    await tester.pump(kIntervaloAfiches);
    await tester.pumpAndSettle();
    expect(find.text('Evento a'), findsOneWidget);

    await tester.drag(find.byType(PageView), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(find.text('Evento b'), findsOneWidget);
  });

  testWidgets('con «reducir movimiento» no pasa solo', (tester) async {
    await abrir(
      tester,
      [
        _evento('a', afiche: 'https://img.test/a.png'),
        _evento('b', afiche: 'https://img.test/b.png'),
      ],
      sinMovimiento: true,
    );
    await tester.pump(kIntervaloAfiches * 2);
    await tester.pumpAndSettle();
    expect(find.text('Evento a'), findsOneWidget);
  });
}
