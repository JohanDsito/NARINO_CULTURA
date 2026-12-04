import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/core/network/api_error.dart';
import 'package:narino_cultura/core/network/faltan_datos_para_vender.dart';
import 'package:narino_cultura/features/artworks/data/artwork_repository.dart';
import 'package:narino_cultura/features/artworks/data/artwork_service.dart';

class _MockArtworkService extends Mock implements ArtworkService {}

DioException _http(int status) {
  final o = RequestOptions(path: '/x');
  return DioException(
    requestOptions: o,
    type: DioExceptionType.badResponse,
    response: Response(requestOptions: o, statusCode: status),
  );
}

Map<String, dynamic> _json(String id, {Object? price}) => {
      'id': id,
      'title': 'Obra $id',
      'price': price,
      'created_at': '2025-01-01T00:00:00.000Z',
    };

void main() {
  late _MockArtworkService service;
  late ArtworkRepository repo;
  final form = FormData.fromMap({'title': 'x'});

  setUpAll(() => registerFallbackValue(FormData()));

  setUp(() {
    service = _MockArtworkService();
    repo = ArtworkRepository(service: service);
  });

  group('getCatalog', () {
    test('con results que no es lista devuelve vacío y total 0', () async {
      when(() => service.getCatalog(
            search: any(named: 'search'),
            categoria: any(named: 'categoria'),
            tecnica: any(named: 'tecnica'),
            precioMin: any(named: 'precioMin'),
            precioMax: any(named: 'precioMax'),
            ordenarPor: any(named: 'ordenarPor'),
            page: any(named: 'page'),
          )).thenAnswer((_) async => {'results': 'x'});
      final r = await repo.getCatalog();
      expect(r.artworks, isEmpty);
      expect(r.total, 0);
    });
  });

  group('getDisponibles', () {
    test('devuelve solo las obras con precio', () async {
      when(() => service.getDisponibles()).thenAnswer((_) async => {
            'results': [_json('1', price: '1500'), _json('2', price: 0), 'x'],
          });
      final r = await repo.getDisponibles();
      expect(r.map((a) => a.id), ['1']);
      expect(r.single.precio, 1500);
    });

    test('results ausente da lista vacía', () async {
      when(() => service.getDisponibles()).thenAnswer((_) async => {});
      expect(await repo.getDisponibles(), isEmpty);
    });

    test('traduce el error de red', () async {
      when(() => service.getDisponibles()).thenThrow(_http(500));
      await expectLater(repo.getDisponibles(), throwsA(ApiError.errorServidor));
    });
  });

  group('getDetail', () {
    test('mapea la obra', () async {
      when(() => service.getArtworkDetail('7'))
          .thenAnswer((_) async => _json('7'));
      expect((await repo.getDetail('7')).titulo, 'Obra 7');
    });

    test('un 404 dice "Obra no encontrada."', () async {
      when(() => service.getArtworkDetail('7')).thenThrow(_http(404));
      await expectLater(repo.getDetail('7'), throwsA('Obra no encontrada.'));
    });
  });

  test('getCategories traduce el error', () async {
    when(() => service.getCategories()).thenThrow(_http(500));
    await expectLater(repo.getCategories(), throwsA(ApiError.errorServidor));
  });

  test('getByArtist traduce el error', () async {
    when(() => service.getByArtist('a')).thenThrow(_http(403));
    await expectLater(repo.getByArtist('a'), throwsA(isA<String>()));
  });

  group('publish', () {
    test('devuelve la obra creada', () async {
      when(() => service.publishArtwork(any()))
          .thenAnswer((_) async => _json('9'));
      expect((await repo.publish(form)).id, '9');
    });

    test('traduce el error', () async {
      when(() => service.publishArtwork(any())).thenThrow(_http(500));
      await expectLater(repo.publish(form), throwsA(ApiError.errorServidor));
    });

    test('sin datos para vender dice qué falta (V-0037)', () async {
      final o = RequestOptions(path: '/x');
      when(() => service.publishArtwork(any())).thenThrow(DioException(
        requestOptions: o,
        type: DioExceptionType.badResponse,
        response: Response(requestOptions: o, statusCode: 400, data: {
          'detail': 'Para vender, primero completa tus datos de pago en tu perfil.',
          'missing': ['payout_account'],
        }),
      ));
      await expectLater(
          repo.publish(form),
          throwsA(isA<FaltanDatosParaVender>()
              .having((e) => e.mensaje, 'mensaje', 'Para vender, primero completa tus datos de pago en tu perfil.')
              .having((e) => e.faltan, 'faltan', ['payout_account'])));
    });
  });

  group('update', () {
    test('devuelve la obra actualizada', () async {
      when(() => service.updateArtwork('9', any()))
          .thenAnswer((_) async => _json('9'));
      expect((await repo.update('9', form)).id, '9');
    });

    test('traduce el error', () async {
      when(() => service.updateArtwork('9', any())).thenThrow(_http(404));
      await expectLater(repo.update('9', form), throwsA('Obra no encontrada.'));
    });
  });

  test('delete llama al servicio con el id', () async {
    when(() => service.deleteArtwork('3')).thenAnswer((_) async {});
    await repo.delete('3');
    verify(() => service.deleteArtwork('3')).called(1);
  });

  test('el constructor por defecto crea su propio servicio', () {
    expect(ArtworkRepository(), isA<ArtworkRepository>());
  });
}
