import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/constants/api_constants.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/core/network/api_error.dart';
import 'package:narino_cultura/features/events/data/events_repository.dart';
import 'package:narino_cultura/features/events/data/events_service.dart';
import 'package:narino_cultura/features/events/domain/error_afiche.dart';

import '../../../support/cobd_http_adapter.dart';
import '../../../support/firmas_archivo.dart';

void main() {
  late CobdHttpAdapter http;
  const ruta = '/api/v1/events/extract-from-flyer/';
  final ok = {
    'suggested_event': {
      'title': 'Noche de Marimba',
      'event_type': 'CONCIERTO',
      'start_date': '2030-05-01T19:00:00Z',
      'end_date': '2030-05-01T21:00:00Z',
      'location': 'Teatro Imperial',
      'source': 'ai_service',
    },
    'draft_created': false,
    'event': null,
  };

  setUpAll(() => ApiClient.instance.init());

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    http = CobdHttpAdapter();
    ApiClient.instance.dio.httpClientAdapter = http;
  });

  test('la constante apunta al endpoint del backend', () {
    expect(ApiConstants.eventExtractFromFlyer, ruta);
  });

  test('el servicio manda el afiche como multipart en el campo flyer', () async {
    http.on('POST', ruta, body: ok);

    final r = await EventsService()
        .extractFromFlyer(bytes: [1, 2, 3], filename: 'afiche.jpg');

    expect(r['draft_created'], isFalse);
    final o = http.peticiones.single;
    expect(o.data, isA<FormData>());
    final form = o.data as FormData;
    expect(form.files.single.key, 'flyer');
    expect(form.files.single.value.filename, 'afiche.jpg');
    expect(form.files.single.value.length, 3);
    expect(form.fields, isEmpty);
    expect(o.contentType, startsWith('multipart/form-data'));
  });

  test('el repositorio devuelve la sugerencia', () async {
    http.on('POST', ruta, body: ok);
    final s = await EventsRepository()
        .extractFromFlyer(bytes: firmaJpeg, filename: 'a.png');
    expect(s.leidoConIa, isTrue);
    expect(s.titulo, 'Noche de Marimba');
    expect(s.tipo, 'concierto');
  });

  test('un afiche de más de 5 MB se rechaza sin subirlo', () async {
    const mb = 1024 * 1024;
    await expectLater(
        EventsRepository().extractFromFlyer(bytes: archivoCon(firmaJpeg, 5 * mb + 1), filename: 'grande.jpg'),
        throwsA(isA<ErrorAfiche>()
            .having((e) => e.mensaje, 'mensaje', 'El afiche no puede pesar más de 5 MB.')
            .having((e) => e.toString(), 'toString', 'El afiche no puede pesar más de 5 MB.')));
    expect(http.peticiones, isEmpty);

    // Justo en el límite sí se envía.
    http.on('POST', ruta, body: ok);
    await EventsRepository().extractFromFlyer(bytes: archivoCon(firmaJpeg, 5 * mb), filename: 'justo.jpg');
    expect(http.peticiones, hasLength(1));
  });

  test('un archivo que no es JPEG, PNG, WebP ni HEIC se rechaza sin subirlo, aunque se llame .jpg', () async {
    await expectLater(
        EventsRepository().extractFromFlyer(bytes: archivoCon(firmaGif), filename: 'afiche.jpg'),
        throwsA(isA<ErrorAfiche>()
            .having((e) => e.mensaje, 'mensaje', 'El afiche debe ser una imagen JPEG, PNG, WebP o HEIC.')));
    expect(http.peticiones, isEmpty);
  });

  group('errores del backend', () {
    /// El mensaje del [ErrorAfiche] que lanza el repositorio (con tipo, no un String suelto).
    Future<String?> falla(int status, Object body) async {
      http.on('POST', ruta, status: status, body: body);
      try {
        await EventsRepository()
            .extractFromFlyer(bytes: firmaJpeg, filename: 'a.jpg');
      } on ErrorAfiche catch (e) {
        return e.mensaje;
      }
      return null;
    }

    test('una imagen que no es JPEG, PNG, WebP o HEIC', () async {
      expect(
          await falla(400, {
            'flyer': ['El afiche debe ser una imagen JPEG, PNG, WebP o HEIC.']
          }),
          'El afiche debe ser una imagen JPEG, PNG, WebP o HEIC.');
    });

    test('el servidor también limita a 5 MB', () async {
      expect(
          await falla(400, {
            'flyer': ['El afiche no puede pesar más de 5 MB.']
          }),
          'El afiche no puede pesar más de 5 MB.');
    });

    test('sin afiche ni texto', () async {
      expect(
          await falla(400, {
            'non_field_errors': [
              'Debes enviar el afiche (archivo o URL) o el texto del afiche.'
            ]
          }),
          'Debes enviar el afiche (archivo o URL) o el texto del afiche.');
    });

    test('sin sesión y sin permiso', () async {
      expect(await falla(401, {}), 'Inicia sesión para continuar.');
      expect(await falla(403, {}),
          'Solo artistas y gestores culturales pueden publicar eventos.');
    });

    test('demasiadas lecturas seguidas (límite de la IA)', () async {
      expect(await falla(429, {'detail': 'Request was throttled.'}),
          ApiError.demasiadosIntentos);
    });

    test('error del servidor', () async {
      expect(await falla(500, {}), ApiError.errorServidor);
    });
  });
}
