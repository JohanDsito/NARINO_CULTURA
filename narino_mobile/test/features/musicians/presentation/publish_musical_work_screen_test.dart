import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/features/musicians/domain/musical_work_model.dart';
import 'package:narino_cultura/features/musicians/presentation/screens/publish_musical_work_screen.dart';
import 'package:narino_cultura/features/musicians/presentation/screens/publish_musical_work_screen/duracion.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../support/cobd_harness.dart';
import '../../../support/cobd_http_adapter.dart';
import 'package:narino_cultura/core/constants/limites.dart';
import '../../../support/largo_campo.dart';

void main() {
  late CobdHttpAdapter http;
  const me = '/api/v1/musicians/me/';
  const add = '/api/v1/musicians/ana/works/add/';

  setUpAll(() => ApiClient.instance.init());

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    http = CobdHttpAdapter()
      ..on('GET', me, body: {'slug': 'ana', 'artistic_name': 'Ana'})
      ..on('POST', add, status: 201, body: {'id': 'w1', 'title': 'Mi canción'});
    ApiClient.instance.dio.httpClientAdapter = http;
  });

  Future<void> abrir(WidgetTester tester) async {
    cobdPantalla(tester, alto: 2200);
    await tester.pumpWidget(cobdApp(
      Builder(
        builder: (c) => Scaffold(
          body: TextButton(
              onPressed: () => c.push('/nueva'), child: const Text('abrir')),
        ),
      ),
      rutas: [
        GoRoute(
            path: '/nueva',
            builder: (_, __) => const PublishMusicalWorkScreen()),
      ],
    ));
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
  }

  Future<void> campo(WidgetTester tester, String etiqueta, String texto) =>
      tester.enterText(find.widgetWithText(TextFormField, etiqueta), texto);

  group('segundosDeDuracion', () {
    test('acepta min:seg, solo segundos y rechaza lo inválido', () {
      expect(segundosDeDuracion('3:45'), 225);
      expect(segundosDeDuracion(' 225 '), 225);
      expect(segundosDeDuracion('3'), 3);
      expect(segundosDeDuracion('3:'), isNull);
      expect(segundosDeDuracion('1:75'), isNull);
      expect(segundosDeDuracion('a:10'), isNull);
      expect(segundosDeDuracion(''), isNull);
      expect(segundosDeDuracion('abc'), isNull);
    });
  });

  testWidgets('MO-EXP-02: publicar obra musical corta en los mismos límites que la web', (tester) async {
    await abrir(tester);
    expect(largoDelCampo(tester, 'Título'), Limites.tituloObraMusical);
    expect(largoDelCampo(tester, 'Descripción (opcional)'), Limites.descripcionObraMusical);
  });

  testWidgets('si se sale mientras publica, no pasa nada', (tester) async {
    final puerta = Completer<void>();
    await abrir(tester);
    await campo(tester, 'Título', 'Mi canción');
    http.puerta = puerta.future;
    await tester.tap(find.text('Publicar obra'));
    await tester.pump();

    Navigator.of(tester.element(find.byType(PublishMusicalWorkScreen))).pop();
    await tester.pumpAndSettle();
    puerta.complete();
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
  });

  testWidgets('sin título no envía nada', (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Publicar obra'));
    await tester.pumpAndSettle();
    expect(find.text('Ponle un título'), findsOneWidget);
    expect(http.peticiones, isEmpty);
  });

  testWidgets('valida duración y enlaces', (tester) async {
    await abrir(tester);
    await campo(tester, 'Título', 'Mi canción');
    await campo(tester, 'Duración', '1:99');
    await campo(tester, 'YouTube', 'youtube');
    await campo(tester, 'Spotify', 'spotify');
    await tester.tap(find.text('Publicar obra'));
    await tester.pumpAndSettle();

    expect(find.text('Usa min:seg'), findsOneWidget);
    expect(find.text('Debe empezar por https://'), findsNWidgets(2));
    expect(http.peticiones, isEmpty);
  });

  testWidgets('publica la obra con todos sus datos y vuelve al perfil',
      (tester) async {
    await abrir(tester);
    await tester.tap(find.widgetWithText(ChoiceChip, 'En vivo'));
    await tester.pump();
    await campo(tester, 'Título', '  Mi canción ');
    await campo(tester, 'Descripción (opcional)', 'Del carnaval');
    await campo(tester, 'Duración', '3:45');
    await campo(tester, 'YouTube', 'https://youtu.be/x');
    await campo(tester, 'Spotify', 'https://open.spotify.com/t');
    await campo(tester, 'SoundCloud (enlace o código para insertar)',
        'https://soundcloud.com/x');
    await tester.tap(find.text('Lanzamiento'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Publicar obra'));
    await tester.pumpAndSettle();

    final body = http.de('POST', add).single.data as Map;
    final hoy = DateTime.now();
    expect(body['title'], 'Mi canción');
    expect(body['work_type'], 'LIVE');
    expect(body['description'], 'Del carnaval');
    expect(body['youtube_url'], 'https://youtu.be/x');
    expect(body['spotify_track_url'], 'https://open.spotify.com/t');
    expect(body['soundcloud_embed'], 'https://soundcloud.com/x');
    expect(body['duration_seconds'], 225);
    expect(
        body['release_date'],
        '${hoy.year.toString().padLeft(4, '0')}-'
        '${hoy.month.toString().padLeft(2, '0')}-'
        '${hoy.day.toString().padLeft(2, '0')}');
    expect(find.text('Subir obra musical'), findsNothing);
    expect(find.text('¡Tu obra ya está en tu perfil!'), findsOneWidget);
  });

  testWidgets('con solo el título envía lo mínimo', (tester) async {
    await abrir(tester);
    await campo(tester, 'Título', 'Mi canción');
    await tester.tap(find.text('Publicar obra'));
    await tester.pumpAndSettle();

    final body = http.de('POST', add).single.data as Map;
    expect(body.keys.toSet(), {'title', 'work_type'});
    expect(body['work_type'], 'STUDIO');
  });

  testWidgets('sin perfil musical pide completarlo primero', (tester) async {
    http.on('GET', me, status: 404, body: {});
    await abrir(tester);
    await campo(tester, 'Título', 'Mi canción');
    await tester.tap(find.text('Publicar obra'));
    await tester.pumpAndSettle();

    expect(find.text('Primero completa tu perfil musical.'), findsOneWidget);
    expect(http.de('POST', add), isEmpty);
  });

  testWidgets('si el servidor rechaza muestra el error', (tester) async {
    http.on('POST', add, status: 400, body: {'title': ['Título duplicado.']});
    await abrir(tester);
    await campo(tester, 'Título', 'Mi canción');
    await tester.tap(find.text('Publicar obra'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Título duplicado.'), findsOneWidget);
    expect(find.text('Subir obra musical'), findsOneWidget);
  });

  testWidgets('cancelar el selector de fecha la deja sin elegir',
      (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Lanzamiento'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('Lanzamiento'), findsOneWidget);
  });

  testWidgets('«Lanzamiento» cabe en una línea en un teléfono de 390', (tester) async {
    await abrir(tester);
    final etiqueta = tester.renderObject<RenderParagraph>(find.text('Lanzamiento'));
    final cajas = etiqueta.getBoxesForSelection(
        const TextSelection(baseOffset: 0, extentOffset: 'Lanzamiento'.length));
    expect(cajas.map((c) => c.top).toSet(), hasLength(1));
  });

  testWidgets('el botón cerrar sale de la pantalla', (tester) async {
    await abrir(tester);
    await tester.tap(find.byTooltip('Cerrar'));
    await tester.pumpAndSettle();
    expect(find.text('abrir'), findsOneWidget);
  });

  group('editar una obra', () {
    const edit = '/api/v1/musicians/works/w1/';
    final obra = MusicalWorkModel(
      id: 'w1',
      title: 'Canción del Galeras',
      description: 'Sobre el volcán',
      createdAt: DateTime(2025, 1, 1),
      workType: 'LIVE',
      youtubeUrl: 'https://youtu.be/x',
      soundcloudEmbed: 'https://soundcloud.com/x',
      spotifyTrackUrl: 'https://open.spotify.com/t',
      releaseDate: '2020-03-05',
      durationSeconds: 185,
    );

    Future<void> abrirEdicion(WidgetTester tester, MusicalWorkModel o) async {
      http.on('PATCH', edit, body: {'id': 'w1', 'title': 'Editada'});
      cobdPantalla(tester, alto: 2200);
      await tester.pumpWidget(cobdApp(
        Builder(
          builder: (c) => Scaffold(
            body: TextButton(
                onPressed: () => c.push('/editar'), child: const Text('abrir')),
          ),
        ),
        rutas: [
          GoRoute(
              path: '/editar',
              builder: (_, __) => PublishMusicalWorkScreen(obra: o)),
        ],
      ));
      await tester.tap(find.text('abrir'));
      await tester.pumpAndSettle();
    }

    testWidgets('trae los datos de la obra y guarda los cambios con PATCH',
        (tester) async {
      await abrirEdicion(tester, obra);
      expect(find.text('Editar obra musical'), findsOneWidget);
      expect(find.text('Guardar cambios'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Canción del Galeras'),
          findsOneWidget);
      expect(find.widgetWithText(TextFormField, '3:05'), findsOneWidget);
      expect(find.text('5/3/2020'), findsOneWidget);

      await campo(tester, 'Título', 'Editada');
      await tester.tap(find.text('Guardar cambios'));
      await tester.pumpAndSettle();

      final body = http.de('PATCH', edit).single.data as Map;
      expect(body['title'], 'Editada');
      expect(body['work_type'], 'LIVE');
      expect(body['description'], 'Sobre el volcán');
      expect(body['youtube_url'], 'https://youtu.be/x');
      expect(body['spotify_track_url'], 'https://open.spotify.com/t');
      expect(body['soundcloud_embed'], 'https://soundcloud.com/x');
      expect(body['release_date'], '2020-03-05');
      expect(body['duration_seconds'], 185);
      expect(http.de('POST', add), isEmpty);
      expect(find.text('Guardamos los cambios de tu obra'), findsOneWidget);
    });

    testWidgets('un campo vaciado se envía vacío para borrarlo en el servidor',
        (tester) async {
      await abrirEdicion(tester, obra);
      await campo(tester, 'Descripción (opcional)', '');
      await campo(tester, 'YouTube', '');
      await campo(tester, 'Duración', '');
      await tester.tap(find.text('Guardar cambios'));
      await tester.pumpAndSettle();

      final body = http.de('PATCH', edit).single.data as Map;
      expect(body['description'], '');
      expect(body['youtube_url'], '');
      expect(body.containsKey('duration_seconds'), isTrue);
      expect(body['duration_seconds'], isNull);
    });

    testWidgets('una obra sin fecha, duración ni tipo conocido se edita igual',
        (tester) async {
      await abrirEdicion(
          tester,
          MusicalWorkModel(
              id: 'w1', title: 'Simple', createdAt: DateTime(2025, 1, 1)));
      expect(find.text('Lanzamiento'), findsOneWidget);
      await tester.tap(find.text('Guardar cambios'));
      await tester.pumpAndSettle();

      final body = http.de('PATCH', edit).single.data as Map;
      expect(body['work_type'], 'STUDIO');
      expect(body['release_date'], isNull);
      expect(body['duration_seconds'], isNull);
      expect(body['description'], '');
    });

    testWidgets('un tipo desconocido deja el de estudio y muestra errores',
        (tester) async {
      http.on('PATCH', edit, status: 400, body: {'detail': 'No se pudo.'});
      await abrirEdicion(
          tester,
          MusicalWorkModel(
              id: 'w1',
              title: 'Rara',
              createdAt: DateTime(2025, 1, 1),
              workType: 'OTRO'));
      http.on('PATCH', edit, status: 400, body: {'detail': 'No se pudo.'});
      await tester.tap(find.text('Guardar cambios'));
      await tester.pumpAndSettle();

      expect(find.text('No se pudo.'), findsOneWidget);
      expect((http.de('PATCH', edit).single.data as Map)['work_type'], 'STUDIO');
    });
  });
}
