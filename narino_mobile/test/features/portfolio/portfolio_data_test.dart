import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/features/portfolio/data/portfolio_repository.dart';
import 'package:narino_cultura/features/portfolio/data/portfolio_service.dart';
import 'package:narino_cultura/features/portfolio/domain/archivo_portafolio.dart';
import 'package:narino_cultura/features/portfolio/domain/portfolio_item_model.dart';
import 'package:narino_cultura/features/portfolio/presentation/providers/portfolio_provider.dart';

import '../../support/cobd_http_adapter.dart';
import '../../support/firmas_archivo.dart';

void main() {
  late CobdHttpAdapter http;
  const mio = '/api/v1/artists/me/portfolio/';
  final json = {
    'id': 'p1',
    'kind': 'VIDEO',
    'title': 'Taller',
    'description': 'En vivo',
    'media_url': 'https://img.test/t.mp4',
  };

  setUpAll(() => ApiClient.instance.init());

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    http = CobdHttpAdapter();
    ApiClient.instance.dio.httpClientAdapter = http;
  });

  group('PortfolioItemModel', () {
    test('lee un video y lo nombra como en el glosario', () {
      final e = PortfolioItemModel.fromJson(json);
      expect((e.id, e.esVideo, e.titulo, e.descripcion, e.url),
          ('p1', true, 'Taller', 'En vivo', 'https://img.test/t.mp4'));
      expect(e.tipo, 'Video');
    });

    test('sin datos es una foto vacía', () {
      final e = PortfolioItemModel.fromJson(const {});
      expect((e.id, e.esVideo, e.titulo, e.descripcion, e.url), ('', false, '', '', ''));
      expect(e.tipo, 'Foto');
    });
  });

  test('errorArchivoPortafolio: fotos hasta 10 MB y videos hasta 50 MB, por sus bytes, con los textos del servidor', () {
    const mb = 1024 * 1024;
    expect(errorArchivoPortafolio(archivoCon(firmaJpeg, 10 * mb)), isNull);
    expect(errorArchivoPortafolio(archivoCon(firmaPng, 10 * mb + 1)), 'La imagen no puede pesar más de 10 MB.');
    // Un video de 50 MB pasa: su tope no es el de las fotos
    expect(errorArchivoPortafolio(archivoCon(firmaMov, 50 * mb)), isNull);
    expect(errorArchivoPortafolio(archivoCon(firmaWebm, 50 * mb + 1)), 'El video no puede pesar más de 50 MB.');
    expect(errorArchivoPortafolio(archivoCon(firmaGif)),
        'El archivo debe ser una imagen (JPEG, PNG, WebP o HEIC) o un video (MP4, MOV o WebM).');
  });

  group('servicio y repositorio', () {
    test('leen el portafolio público y el propio', () async {
      http
        ..on('GET', '/api/v1/artists/ana/portfolio/', body: [json, 'basura'])
        ..on('GET', mio, body: [json]);
      final repo = PortfolioRepository();
      expect((await repo.getArtistPortfolio('ana')).single.titulo, 'Taller');
      expect((await repo.getMyPortfolio()).single.esVideo, isTrue);
    });

    test('suben el archivo en multipart con título y descripción', () async {
      http.on('POST', mio, status: 201, body: json);
      final e = await PortfolioRepository().upload(
          bytes: [1, 2, 3], nombreArchivo: 'taller.mp4', titulo: 'Taller', descripcion: 'En vivo');

      expect(e.id, 'p1');
      final o = http.peticiones.single;
      expect(o.contentType, startsWith('multipart/form-data'));
      final form = o.data as FormData;
      expect(Map.fromEntries(form.fields), {'title': 'Taller', 'description': 'En vivo'});
      expect(form.files.single.key, 'file');
      expect(form.files.single.value.filename, 'taller.mp4');
      expect(form.files.single.value.length, 3);
    });

    test('editan, borran y reordenan', () async {
      http
        ..on('PATCH', '${mio}p1/', body: json)
        ..on('DELETE', '${mio}p1/', status: 204, body: null)
        ..on('POST', '${mio}reorder/', body: [json]);
      final repo = PortfolioRepository();

      await repo.update('p1', titulo: 'Nuevo', descripcion: '');
      expect(http.de('PATCH', '${mio}p1/').single.data, {'title': 'Nuevo', 'description': ''});
      await repo.delete('p1');
      expect(http.de('DELETE', '${mio}p1/'), hasLength(1));
      expect((await repo.reorder(['p1'])).single.id, 'p1');
      expect(http.de('POST', '${mio}reorder/').single.data, {'ids': ['p1']});
    });

    test('los errores llegan con el mensaje del servidor; un 401 pide iniciar sesión', () async {
      http
        ..on('POST', mio, status: 400, body: {
          'file': ['El archivo debe ser una imagen (JPEG, PNG, WebP o HEIC) o un video (MP4, MOV o WebM).']
        })
        ..on('GET', mio, status: 401, body: {});
      final repo = PortfolioRepository();
      await expectLater(
          repo.upload(bytes: [1], nombreArchivo: 'a.pdf', titulo: 'x', descripcion: ''),
          throwsA('El archivo debe ser una imagen (JPEG, PNG, WebP o HEIC) o un video (MP4, MOV o WebM).'));
      await expectLater(repo.getMyPortfolio(), throwsA('Inicia sesión para continuar.'));
    });

    test('el servicio también se puede usar directo', () async {
      http.on('GET', mio, body: <dynamic>[]);
      expect(await PortfolioService().getMyPortfolio(), isEmpty);
    });
  });

  test('leerBytesArchivoProvider lee el archivo elegido', () async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final bytes = await c.read(leerBytesArchivoProvider)(
        XFile.fromData(Uint8List.fromList([1, 2, 3]), name: 'a.png'));
    expect(bytes, [1, 2, 3]);
  });
}
