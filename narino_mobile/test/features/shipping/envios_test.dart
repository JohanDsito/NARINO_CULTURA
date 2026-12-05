// Las pantallas se construyen sin `const` a propósito: así la línea del constructor queda ejecutada (cobertura).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/features/shipping/data/shipping_repository.dart';
import 'package:narino_cultura/features/shipping/domain/envios_model.dart';
import 'package:narino_cultura/features/shipping/presentation/providers/shipping_provider.dart';
import 'package:narino_cultura/features/shipping/presentation/screens/envios_screen.dart';

import '../../support/cobd_http_adapter.dart';
import 'support/repo_falso.dart';

const _ruta = '/api/v1/artists/me/shipping/';

const enviosJson = {
  'origin_municipality': '52001',
  'origin': {'code': '52001', 'name': 'Pasto', 'department_code': '52', 'department_name': 'Nariño'},
  'ships': true,
  'rate_local': '8000.00',
  'rate_department': '15000.00',
  'rate_national': null,
  'pickup': true,
  'pickup_address': 'Taller de Ana, Calle 5 # 3-10',
  'pickup_schedule': 'Lunes a viernes',
  'return_address': 'Carrera 27 # 19-40, Pasto',
  'dispatch_days': 3,
};

void main() {
  group('datos', () {
    late CobdHttpAdapter http;
    setUpAll(() => ApiClient.instance.init());
    setUp(() {
      FlutterSecureStorage.setMockInitialValues({});
      http = CobdHttpAdapter();
      ApiClient.instance.dio.httpClientAdapter = http;
    });

    test('se leen en pesos y se mandan como los espera el backend; null es «no envío a esta zona»', () {
      final e = EnviosModel.fromJson(enviosJson);
      expect((e.origen, e.envia, e.tarifaLocal, e.tarifaDepartamento, e.tarifaNacional), ('52001', true, 8000, 15000, null));
      expect((e.recoger, e.puntoDeEntrega, e.horario, e.diasDespacho), (true, 'Taller de Ana, Calle 5 # 3-10', 'Lunes a viernes', 3));
      expect(e.direccionDeDevolucion, 'Carrera 27 # 19-40, Pasto');
      expect(e.toJson(), {
        'origin_municipality': '52001',
        'ships': true,
        'rate_local': '8000',
        'rate_department': '15000',
        'rate_national': null,
        'pickup': true,
        'pickup_address': 'Taller de Ana, Calle 5 # 3-10',
        'pickup_schedule': 'Lunes a viernes',
        'return_address': 'Carrera 27 # 19-40, Pasto',
        'dispatch_days': 3,
      });
      final vacio = EnviosModel.fromJson(const {});
      expect((vacio.origen, vacio.envia, vacio.tarifaLocal, vacio.recoger, vacio.diasDespacho), ('', true, null, false, 5));
      expect(vacio.direccionDeDevolucion, '');
    });

    test('sin configurar (404) es null; se guardan con PUT; otros errores llegan con su mensaje', () async {
      http.on('GET', _ruta, status: 404, body: {'detail': 'No encontrado.'});
      expect(await ShippingRepository().getEnvios(), isNull);
      http
        ..on('GET', _ruta, body: enviosJson)
        ..on('PUT', _ruta, body: enviosJson);
      expect((await ShippingRepository().getEnvios())!.tarifaLocal, 8000);
      final guardados = await ShippingRepository().guardarEnvios(EnviosModel.fromJson(enviosJson));
      expect(guardados.diasDespacho, 3);
      expect((http.de('PUT', _ruta).single.data as Map)['rate_national'], isNull);
      http.on('GET', _ruta, status: 401, body: {});
      await expectLater(ShippingRepository().getEnvios(), throwsA('Inicia sesión para continuar.'));
    });

    test('el provider usa el repositorio', () async {
      http.on('GET', _ruta, body: enviosJson);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final sub = c.listen(enviosProvider, (_, __) {});
      addTearDown(sub.close);
      expect((await c.read(enviosProvider.future))!.origen, '52001');
    });
  });

  group('pantalla', () {
    late RepoFalso repo;
    setUp(() => repo = RepoFalso());

    Finder campo(String etiqueta) => find.widgetWithText(TextFormField, etiqueta);
    Future<void> guardar(WidgetTester tester) async {
      await tester.ensureVisible(find.text('Guardar envíos'));
      await tester.tap(find.text('Guardar envíos'));
      await asentar(tester);
    }

    Future<void> tocar(WidgetTester tester, String texto) async {
      await tester.ensureVisible(find.text(texto));
      await tester.tap(find.text(texto));
      await asentar(tester);
    }

    testWidgets('la primera vez pide configurarlos y valida como el backend', (tester) async {
      await montar(tester, EnviosScreen(key: UniqueKey()), overrides: conRepo(repo));
      expect(find.text('Configura tus envíos para poder vender tus obras.'), findsOneWidget);
      expect(campo('Dónde entregas'), findsNothing);
      await guardar(tester);
      expect(find.text('Elige un municipio de la lista.'), findsOneWidget);
      expect(find.text('Pon la tarifa de al menos una zona, o marca «gratis» (0).'), findsOneWidget);

      await tester.enterText(campo('Al resto de Colombia'), '99999999999');
      await tester.enterText(campo('Plazo de despacho (días hábiles)'), '11');
      await asentar(tester);
      expect(find.text('Escribe la tarifa en pesos, sin puntos ni comas.'), findsOneWidget);
      expect(find.text('El plazo de despacho va de 1 a 10 días hábiles.'), findsOneWidget);
      await tester.enterText(campo('Plazo de despacho (días hábiles)'), '');
      await asentar(tester);
      expect(find.text('El plazo de despacho va de 1 a 10 días hábiles.'), findsOneWidget);

      // Sin ninguna forma de entrega
      await tocar(tester, 'Envío por transportadora');
      await guardar(tester);
      expect(find.text('Elige al menos una forma de entrega: envío por transportadora o recoger en persona.'),
          findsOneWidget);
      await tocar(tester, 'Recoger en persona');
      expect(find.textContaining('Elige al menos una forma'), findsNothing);
      await guardar(tester);
      expect(find.text('Escribe la dirección o el punto donde entregas.'), findsOneWidget);
      expect(repo.enviosGuardados, isEmpty);
    });

    testWidgets('guarda los nuevos: solo lo de las formas elegidas', (tester) async {
      await montar(tester, EnviosScreen(key: UniqueKey()), overrides: conRepo(repo));
      await tester.tap(find.widgetWithText(DropdownButtonFormField<String>, 'Municipio desde donde envías'));
      await asentar(tester);
      await tester.tap(find.text('Ipiales').last);
      await asentar(tester);
      await tester.enterText(campo('A tu municipio'), '0');
      await tester.enterText(campo('Al resto de Colombia'), '25000');
      await tester.enterText(campo('Plazo de despacho (días hábiles)'), '4');
      await tester.enterText(campo('Dirección de devolución (opcional)'), ' Calle 10 # 5-20, Ipiales ');
      await guardar(tester);
      final e = repo.enviosGuardados.single;
      expect(e.toJson(), {
        'origin_municipality': '52356',
        'ships': true,
        'rate_local': '0',
        'rate_department': null,
        'rate_national': '25000',
        'pickup': false,
        'pickup_address': '',
        'pickup_schedule': '',
        'return_address': 'Calle 10 # 5-20, Ipiales',
        'dispatch_days': 4,
      });
      expect(find.text('Guardamos tus envíos.'), findsOneWidget);
      expect(find.text('inicio'), findsOneWidget);
    });

    testWidgets('con los guardados, deja solo recoger en persona', (tester) async {
      repo.envios = EnviosModel.fromJson(enviosJson);
      await montar(tester, EnviosScreen(key: UniqueKey()), overrides: conRepo(repo));
      expect(find.text('Configura tus envíos para poder vender tus obras.'), findsNothing);
      expect(find.text('Pasto'), findsOneWidget);
      expect(find.text('8000'), findsOneWidget);
      expect(find.text('Taller de Ana, Calle 5 # 3-10'), findsOneWidget);
      expect(find.text('Carrera 27 # 19-40, Pasto'), findsOneWidget);
      await tocar(tester, 'Envío por transportadora');
      expect(campo('A tu municipio'), findsNothing);
      await tester.enterText(campo('Horario (opcional)'), ' Sábados ');
      await guardar(tester);
      final e = repo.enviosGuardados.single;
      expect((e.envia, e.tarifaLocal, e.tarifaDepartamento, e.recoger, e.horario), (false, null, null, true, 'Sábados'));
    });

    testWidgets('la ayuda de un campo no se monta en la etiqueta del siguiente', (tester) async {
      repo.envios = EnviosModel.fromJson(enviosJson);
      await montar(tester, EnviosScreen(key: UniqueKey()), overrides: conRepo(repo));
      for (final (ayuda, siguiente) in [
        ('El comprador lo ve solo después de pagar.', 'Horario (opcional)'),
        ('Si un comprador devuelve una obra por el derecho de retracto, se la damos. Vacía, le damos el punto donde '
            'entregas.', 'Plazo de despacho (días hábiles)'),
      ]) {
        expect(tester.getRect(find.text(ayuda)).bottom, lessThanOrEqualTo(tester.getRect(find.text(siguiente)).top),
            reason: siguiente);
      }
    });

    testWidgets('en un teléfono angosto, las ayudas largas se leen completas', (tester) async {
      repo.envios = EnviosModel.fromJson(enviosJson);
      await montar(tester, EnviosScreen(key: UniqueKey()), overrides: conRepo(repo));
      tester.view.physicalSize = const Size(320 * 3, 1800 * 3);
      await asentar(tester);
      for (final ayuda in ['Si un comprador devuelve una obra', 'Cuánto te demoras en despachar']) {
        expect(tester.renderObject<RenderParagraph>(find.textContaining(ayuda)).didExceedMaxLines, isFalse,
            reason: ayuda);
      }
    });

    testWidgets('con envío y sin recoger, no manda el punto de entrega', (tester) async {
      repo.envios = EnviosModel.fromJson(enviosJson);
      await montar(tester, EnviosScreen(key: UniqueKey()), overrides: conRepo(repo));
      await tocar(tester, 'Recoger en persona');
      await guardar(tester);
      final e = repo.enviosGuardados.single;
      expect((e.recoger, e.puntoDeEntrega, e.horario, e.tarifaLocal), (false, '', '', 8000));
    });

    testWidgets('si el servidor rechaza, muestra su mensaje y deja volver a intentar', (tester) async {
      repo
        ..envios = EnviosModel.fromJson(enviosJson)
        ..errorGuardarEnvios = 'Elige un municipio de la lista.'
        ..puerta = Completer<void>();
      await montar(tester, EnviosScreen(key: UniqueKey()), overrides: conRepo(repo));
      await tester.ensureVisible(find.text('Guardar envíos'));
      await tester.tap(find.text('Guardar envíos'));
      await tester.pump();
      expect(find.text('Guardar envíos'), findsNothing);
      repo.puerta!.complete();
      await asentar(tester);
      expect(find.text('Elige un municipio de la lista.'), findsOneWidget);
      expect(find.text('Guardar envíos'), findsOneWidget);
    });

    testWidgets('dos toques seguidos guardan una sola vez', (tester) async {
      repo
        ..envios = EnviosModel.fromJson(enviosJson)
        ..puerta = Completer<void>();
      await montar(tester, EnviosScreen(key: UniqueKey()), overrides: conRepo(repo));
      await tester.ensureVisible(find.text('Guardar envíos'));
      await tester.tap(find.text('Guardar envíos'));
      await tester.tap(find.text('Guardar envíos'));
      repo.puerta!.complete();
      await asentar(tester);
      expect(repo.enviosGuardados, hasLength(1));
    });

    testWidgets('salir mientras guarda no rompe nada', (tester) async {
      repo
        ..envios = EnviosModel.fromJson(enviosJson)
        ..puerta = Completer<void>();
      final router = await montar(tester, EnviosScreen(key: UniqueKey()), overrides: conRepo(repo));
      await tester.ensureVisible(find.text('Guardar envíos'));
      await tester.tap(find.text('Guardar envíos'));
      await tester.pump();
      router.pop();
      await asentar(tester);
      repo.puerta!.complete();
      await asentar(tester);
      expect(repo.enviosGuardados, hasLength(1));
      expect(tester.takeException(), isNull);
    });

    testWidgets('con los municipios ya cargados, mientras llegan los envíos muestra que carga', (tester) async {
      final envios = Completer<EnviosModel?>();
      await montar(tester, EnviosScreen(key: UniqueKey()),
          overrides: [...conRepo(repo), enviosProvider.overrideWith((ref) => envios.future)]);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      envios.complete(null);
      await asentar(tester);
      expect(find.text('Guardar envíos'), findsOneWidget);
    });

    testWidgets('una tarifa local mal escrita se marca en su campo', (tester) async {
      await montar(tester, EnviosScreen(key: UniqueKey()), overrides: conRepo(repo));
      await tester.enterText(campo('A tu municipio'), '99999999999');
      await guardar(tester);
      expect(find.text('Escribe la tarifa en pesos, sin puntos ni comas.'), findsOneWidget);
      expect(find.textContaining('al menos una zona'), findsNothing);
      expect(repo.enviosGuardados, isEmpty);
    });

    testWidgets('si no cargan los municipios o los envíos, lo dice y deja reintentar', (tester) async {
      repo
        ..errorDivipola = 'Sin conexión con el servidor.'
        ..errorEnvios = 'Sin conexión con el servidor.';
      await montar(tester, EnviosScreen(key: UniqueKey()), overrides: conRepo(repo));
      expect(find.text('No pudimos cargar tus envíos'), findsOneWidget);
      repo.errorDivipola = null;
      await tester.tap(find.text('Reintentar'));
      await asentar(tester);
      expect(find.text('No pudimos cargar tus envíos'), findsOneWidget);
      repo.errorEnvios = null;
      await tester.tap(find.text('Reintentar'));
      await asentar(tester);
      expect(find.text('Guardar envíos'), findsOneWidget);
    });
  });
}
