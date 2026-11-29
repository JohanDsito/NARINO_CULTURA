import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/events/presentation/providers/events_provider.dart';
import 'package:narino_cultura/features/events/presentation/screens/event_detail_screen/event_detail_view.dart';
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
    final img = tester.widget<CachedNetworkImage>(find.byType(CachedNetworkImage));
    final ctx = tester.element(find.byType(CachedNetworkImage));
    expect(img.errorWidget!(ctx, img.imageUrl, 'e'), isA<DecoratedBox>());
    expect(img.placeholder!(ctx, img.imageUrl), isA<DecoratedBox>());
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
