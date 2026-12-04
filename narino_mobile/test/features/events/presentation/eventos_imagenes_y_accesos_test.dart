import 'package:cached_network_image/cached_network_image.dart';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/events/presentation/providers/events_provider.dart';
import 'package:narino_cultura/features/events/presentation/screens/event_detail_screen/event_detail_view.dart';
import 'package:narino_cultura/features/events/presentation/screens/event_detail_screen/visor_afiche.dart';
import 'package:narino_cultura/features/events/presentation/screens/events_screen/tipo_evento_filtros.dart';
import 'package:narino_cultura/features/events/presentation/screens/publish_event_screen/evento_flyer_section.dart';
import 'package:narino_cultura/features/events/presentation/widgets/eventos_ui.dart';

import '../../../support/cobd_canales.dart';
import '../../../support/cobd_eventos.dart';
import '../../../support/cobd_harness.dart';

/// Ejecuta el `errorWidget` de la imagen de red (en pruebas la red responde
/// 400 pero la caché de imágenes no llega a pintar el error) y lo monta.
Future<void> _montarErrorDe(WidgetTester tester) async {
  final img = tester.widget<CachedNetworkImage>(find.byType(CachedNetworkImage));
  final ctx = tester.element(find.byType(CachedNetworkImage));
  final error = img.errorWidget!(ctx, img.imageUrl, Exception('sin red'));
  await tester.pumpWidget(cobdApp(Scaffold(body: error)));
}

void main() {
  testWidgets('la tarjeta de evento muestra un hueco si el flyer no carga',
      (tester) async {
    await tester.pumpWidget(cobdApp(Scaffold(
      body: EventoCard(event: cobdEvento(flyerUrl: 'https://cdn.test/f.jpg')),
    )));
    await _montarErrorDe(tester);
    expect(find.byType(SizedBox), findsWidgets);
  });

  testWidgets('el flyer del formulario avisa si la imagen no carga',
      (tester) async {
    final ctrl = TextEditingController(text: 'https://cdn.test/f.jpg');
    addTearDown(ctrl.dispose);
    await tester.pumpWidget(cobdApp(
        Scaffold(body: SingleChildScrollView(child: EventoFlyerSection(flyer: ctrl)))));
    await _montarErrorDe(tester);
    expect(find.text('No se pudo cargar la imagen'), findsOneWidget);
  });

  testWidgets('la cabecera del detalle usa el respaldo si el flyer falla',
      (tester) async {
    cobdPantalla(tester, alto: 2000);
    CobdCanales(tester).instalar();
    await tester.pumpWidget(cobdApp(
      EventDetailView(event: cobdEvento(flyerUrl: 'https://cdn.test/f.jpg')),
      overrides: [
        eventsRepositoryProvider.overrideWithValue(CobdRepoEventos()),
        currentUserRoleProvider.overrideWith((ref) async => null),
      ],
    ));
    await tester.pump();
    // El fondo desenfocado cae al respaldo; el afiche encima no pinta nada, para no tapar el respaldo
    final fondo = tester.widget<CachedNetworkImage>(find.byType(CachedNetworkImage).first);
    final afiche = tester.widget<CachedNetworkImage>(find.byType(CachedNetworkImage).last);
    final ctx = tester.element(find.byType(CachedNetworkImage).first);
    expect(fondo.errorWidget!(ctx, fondo.imageUrl, 'e'), isA<DecoratedBox>());
    expect(fondo.placeholder!(ctx, fondo.imageUrl), isA<DecoratedBox>());
    expect(afiche.errorWidget!(ctx, afiche.imageUrl, 'e'), isA<SizedBox>());
    expect(afiche.placeholder!(ctx, afiche.imageUrl), isA<SizedBox>());
  });

  group('afiche en el detalle', () {
    Future<void> abrir(WidgetTester tester, {String? flyer}) async {
      cobdPantalla(tester, alto: 2000);
      CobdCanales(tester).instalar();
      await tester.pumpWidget(cobdApp(
        EventDetailView(event: cobdEvento(nombre: 'Noche Andina', flyerUrl: flyer)),
        overrides: [
          eventsRepositoryProvider.overrideWithValue(CobdRepoEventos()),
          currentUserRoleProvider.overrideWith((ref) async => null),
        ],
      ));
      await tester.pump();
    }

    // Mientras la foto llega, el visor muestra un indicador que no se detiene: se avanza el reloj a mano
    Future<void> esperar(WidgetTester tester) async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    // Lo que se vio en el celular: el afiche vertical se recortaba arriba y abajo y no había forma de verlo entero
    testWidgets('con afiche se ve entero, sin recortes, y se abre a pantalla completa', (tester) async {
      await abrir(tester, flyer: 'https://cdn.test/afiche.jpg');
      final imagenes = tester.widgetList<CachedNetworkImage>(find.byType(CachedNetworkImage));
      expect(imagenes.map((i) => i.fit), [BoxFit.cover, BoxFit.contain],
          reason: 'detrás, el afiche desenfocado llena los lados; encima, el afiche completo');
      expect(find.byType(ImageFiltered), findsOneWidget);
      expect(tester.widget<SliverAppBar>(find.byType(SliverAppBar)).expandedHeight, 440);

      await tester.tap(find.byTooltip('Ver el afiche completo'));
      await esperar(tester);
      expect(find.byType(VisorAfiche), findsOneWidget);
      expect(find.byType(InteractiveViewer), findsOneWidget, reason: 'se amplía con dos dedos');
      final visor = tester.widget<CachedNetworkImage>(
          find.descendant(of: find.byType(VisorAfiche), matching: find.byType(CachedNetworkImage)));
      expect((visor.imageUrl, visor.fit), ('https://cdn.test/afiche.jpg', BoxFit.contain));
      expect(find.descendant(of: find.byType(AppBar), matching: find.text('Noche Andina')), findsOneWidget);

      await tester.tap(find.byTooltip('Cerrar'));
      await esperar(tester);
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(VisorAfiche), findsNothing);

      // Tocar el afiche también lo abre
      await tester.tapAt(tester.getCenter(find.byType(ImageFiltered)));
      await esperar(tester);
      expect(find.byType(VisorAfiche), findsOneWidget);
    });

    testWidgets('sin afiche no se ofrece verlo y la cabecera queda como antes', (tester) async {
      await abrir(tester);
      expect(find.byTooltip('Ver el afiche completo'), findsNothing);
      expect(find.byType(ImageFiltered), findsNothing);
      expect(tester.widget<SliverAppBar>(find.byType(SliverAppBar)).expandedHeight, 320);
    });

    testWidgets('el visor nombra el afiche para el lector de pantalla y avisa si no carga', (tester) async {
      await tester.pumpWidget(cobdApp(const VisorAfiche(url: 'https://cdn.test/afiche.jpg', nombreEvento: 'Noche Andina')));
      await esperar(tester);
      final img = tester.widget<CachedNetworkImage>(find.byType(CachedNetworkImage));
      final ctx = tester.element(find.byType(CachedNetworkImage));
      expect(img.placeholder!(ctx, img.imageUrl), isA<CircularProgressIndicator>());
      final png = MemoryImage(base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=='));
      final cargada = img.imageBuilder!(ctx, png);
      final error = img.errorWidget!(ctx, img.imageUrl, Exception('sin red'));
      await tester.pumpWidget(cobdApp(Scaffold(body: Column(children: [SizedBox(height: 50, child: cargada), error]))));
      await tester.pump();
      expect(find.bySemanticsLabel('Afiche de Noche Andina'), findsOneWidget);
      expect(find.text('No pudimos cargar el afiche.'), findsOneWidget);
    });
  });

  testWidgets('tocar el mapa abre el mapa completo', (tester) async {
    cobdPantalla(tester, alto: 2000);
    final canales = CobdCanales(tester)..instalar();
    await tester.pumpWidget(cobdApp(
      EventDetailView(event: cobdEvento(latitud: 1.2, longitud: -77.3)),
      overrides: [
        eventsRepositoryProvider.overrideWithValue(CobdRepoEventos()),
        currentUserRoleProvider.overrideWith((ref) async => null),
      ],
    ));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('© OpenStreetMap'));
    await tester.tapAt(tester.getCenter(find.byType(FlutterMap)));
    await tester.pump(const Duration(milliseconds: 400)); // espera del doble toque
    await tester.pumpAndSettle();
    expect(canales.abiertos.single, contains('query=1.2,-77.3'));
  });

  testWidgets('RF25: el marcador queda en la latitud y la longitud del evento',
      (tester) async {
    cobdPantalla(tester, alto: 2000);
    CobdCanales(tester).instalar();
    await tester.pumpWidget(cobdApp(
      EventDetailView(event: cobdEvento(latitud: 1.2136, longitud: -77.2811)),
      overrides: [
        eventsRepositoryProvider.overrideWithValue(CobdRepoEventos()),
        currentUserRoleProvider.overrideWith((ref) async => null),
      ],
    ));
    await tester.pumpAndSettle();
    final marcador =
        tester.widget<MarkerLayer>(find.byType(MarkerLayer)).markers.single;
    expect(marcador.point, const LatLng(1.2136, -77.2811));
    final mapa = tester.widget<FlutterMap>(find.byType(FlutterMap));
    expect(mapa.options.initialCenter, marcador.point);
    // El mapa está centrado en el evento: el ícono del marcador se pinta en el centro del mapa
    final icono = find.descendant(
        of: find.byType(MarkerLayer), matching: find.byType(Icon));
    expect(
      tester.getCenter(icono),
      offsetMoreOrLessEquals(tester.getCenter(find.byType(FlutterMap)),
          epsilon: 1),
    );
  });

  testWidgets('los filtros de tipo también responden a accesibilidad',
      (tester) async {
    final semantica = tester.ensureSemantics();
    String? elegido = 'x';
    await tester.pumpWidget(cobdApp(Scaffold(
      body: TipoEventoFiltros(selected: null, onSelect: (t) => elegido = t),
    )));
    await tester.pump();
    tester.semantics.tap(find.semantics.byLabel('Concierto'));
    expect(elegido, 'concierto');
    semantica.dispose();
  });
}
