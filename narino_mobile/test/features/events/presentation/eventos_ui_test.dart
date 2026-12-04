import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/core/theme/nc_theme.dart';
import 'package:narino_cultura/features/events/domain/event_model.dart';
import 'package:narino_cultura/features/events/presentation/screens/event_detail_screen/event_info_tile.dart';
import 'package:narino_cultura/features/events/presentation/screens/event_detail_screen/evento_etiquetas.dart';
import 'package:narino_cultura/features/events/presentation/widgets/eventos_ui.dart';

import '../../../support/cobd_eventos.dart';
import '../../../support/cobd_harness.dart';

void main() {
  group('tipos de evento', () {
    test('nombre, ícono y color de cada tipo', () {
      const nc = NcColors.light;
      const esperado = {
        'concierto': 'Concierto',
        'exposicion': 'Exposición',
        'taller': 'Taller',
        'feria': 'Feria',
        'espectaculo': 'Espectáculo',
        'otro': 'Otro',
      };
      esperado.forEach((tipo, nombre) {
        expect(tipoNombre(tipo), nombre);
      });
      expect(tipoNombre('desconocido'), 'Otro');
      expect(tipoIcon('concierto'), Icons.music_note_rounded);
      expect(tipoIcon('exposicion'), Icons.palette_outlined);
      expect(tipoIcon('taller'), Icons.brush_outlined);
      expect(tipoIcon('feria'), Icons.storefront_outlined);
      expect(tipoIcon('espectaculo'), Icons.theater_comedy_outlined);
      expect(tipoIcon('otro'), Icons.celebration_outlined);
      expect(tipoAccent(nc, 'concierto').fill, nc.musica.fill);
      expect(tipoAccent(nc, 'exposicion').fill, nc.catalogo.fill);
      expect(tipoAccent(nc, 'taller').fill, nc.naranjaA.fill);
      expect(tipoAccent(nc, 'feria').fill, nc.oroA.fill);
      expect(tipoAccent(nc, 'espectaculo').fill, nc.tomateA.fill);
      expect(tipoAccent(nc, 'otro').fill, nc.azulA.fill);
      expect(kTiposEvento, EventTypes.all);
    });

    test('EventTypes tiene una etiqueta por cada tipo', () {
      for (final t in EventTypes.all) {
        expect(EventTypes.labels.containsKey(t), isTrue, reason: t);
      }
    });
  });

  group('fechas', () {
    test('hora rellena con ceros', () {
      expect(hora(DateTime(2030, 1, 1, 7, 5)), '07:05');
      expect(hora(DateTime(2030, 1, 1, 21, 30)), '21:30');
    });

    test('fechaLarga sin fin muestra solo la hora de inicio', () {
      final e = cobdEvento(fecha: DateTime(2030, 3, 9, 19));
      expect(fechaLarga(e), 'sábado 9 de marzo · 19:00');
    });

    test('fechaLarga el mismo día muestra el rango', () {
      final e = cobdEvento(
          fecha: DateTime(2030, 3, 10, 19), fechaFin: DateTime(2030, 3, 10, 22));
      expect(fechaLarga(e), 'domingo 10 de marzo · 19:00 – 22:00');
    });

    test('fechaLarga que termina otro día lo indica', () {
      final e = cobdEvento(
          fecha: DateTime(2030, 3, 11, 20), fechaFin: DateTime(2030, 3, 12, 2));
      expect(fechaLarga(e), 'lunes 11 de marzo · 20:00 · hasta el 12/3');
    });
  });

  group('widgets', () {
    testWidgets('EventoCard muestra fecha, tipo, nombre, hora y lugar',
        (tester) async {
      await tester.pumpWidget(cobdApp(Scaffold(
        body: EventoCard(
            event: cobdEvento(
                nombre: 'Feria',
                tipo: 'feria',
                lugar: 'Plaza',
                fecha: DateTime(2030, 3, 9, 15, 30))),
      )));
      await tester.pumpAndSettle();

      expect(find.text('SÁB'), findsOneWidget);
      expect(find.text('9'), findsOneWidget);
      expect(find.text('MAR'), findsOneWidget);
      expect(find.text('FERIA'), findsOneWidget);
      expect(find.text('Feria'), findsOneWidget);
      expect(find.text('15:30 · Plaza'), findsOneWidget);
      expect(find.text('Borrador'), findsNothing);
    });

    testWidgets('EventoCard marca borradores, atenúa pasados y carga flyer',
        (tester) async {
      await tester.pumpWidget(cobdApp(Scaffold(
        body: EventoCard(
            event: cobdEvento(
                publicado: false,
                pasado: true,
                flyerUrl: 'https://cdn.test/f.jpg')),
      )));
      await tester.pumpAndSettle();

      expect(find.text('Borrador'), findsOneWidget);
      final opacidad = tester.widget<Opacity>(find.byType(Opacity).first);
      expect(opacidad.opacity, 0.6);
    });

    testWidgets('EventoEtiquetas muestra solo las que corresponden',
        (tester) async {
      Future<void> montar(EventModel e) async {
        await tester.pumpWidget(cobdApp(Scaffold(body: EventoEtiquetas(event: e))));
        await tester.pumpAndSettle();
      }

      await montar(cobdEvento(tipo: 'taller'));
      expect(find.text('Taller'), findsOneWidget);
      expect(find.text('Destacado'), findsNothing);
      expect(find.text('Ya pasó'), findsNothing);
      expect(find.text('Borrador'), findsNothing);

      await montar(cobdEvento(destacado: true, pasado: true, publicado: false));
      expect(find.text('Destacado'), findsOneWidget);
      expect(find.text('Ya pasó'), findsOneWidget);
      expect(find.text('Borrador'), findsOneWidget);
    });

    testWidgets('EventInfoTile muestra título, texto y acción opcional',
        (tester) async {
      var toques = 0;
      await tester.pumpWidget(cobdApp(Scaffold(
        body: Builder(
          builder: (c) => EventInfoTile(
            icon: Icons.place_outlined,
            accent: c.nc.naranjaA,
            titulo: 'Dónde',
            texto: 'Pasto',
            accion: 'Abrir',
            onAccion: () => toques++,
          ),
        ),
      ), tema: AppTheme.dark));
      await tester.pumpAndSettle();

      expect(find.text('DÓNDE'), findsOneWidget);
      expect(find.text('Pasto'), findsOneWidget);
      await tester.tap(find.text('Abrir'));
      expect(toques, 1);
    });
  });
}
