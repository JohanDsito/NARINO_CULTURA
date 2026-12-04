import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/features/musicians/data/musician_repository.dart';
import 'package:narino_cultura/features/musicians/data/musician_service.dart';

class _MockService extends Mock implements MusicianService {}

DioException _http(int code) {
  final o = RequestOptions(path: '/x');
  return DioException(
    requestOptions: o,
    type: DioExceptionType.badResponse,
    response: Response(requestOptions: o, statusCode: code),
  );
}

void main() {
  late _MockService service;
  late MusicianRepository repo;

  setUp(() {
    service = _MockService();
    repo = MusicianRepository(service: service);
  });

  test('sin servicio propio crea uno por defecto', () {
    expect(MusicianRepository(), isA<MusicianRepository>());
  });

  group('getMusicianWorks', () {
    test('mapea las obras e ignora elementos que no son mapas', () async {
      when(() => service.getMusicianWorks('ana')).thenAnswer((_) async => [
            {'id': 'w1', 'title': 'Canción', 'work_type': 'STUDIO'},
            'basura',
          ]);
      final obras = await repo.getMusicianWorks('ana');
      expect(obras, hasLength(1));
      expect(obras.single.title, 'Canción');
      expect(obras.single.workType, 'STUDIO');
    });

    test('traduce un 404', () async {
      when(() => service.getMusicianWorks('ana')).thenThrow(_http(404));
      expect(repo.getMusicianWorks('ana'),
          throwsA('Músico no encontrado.'));
    });
  });

  group('getMusicianReviews', () {
    test('mapea las reseñas', () async {
      when(() => service.getMusicianReviews('ana')).thenAnswer((_) async => [
            {
              'id': 'r1',
              'rating': 4,
              'comment': 'Bien',
              'reviewer': {'name': 'Luis'},
            },
          ]);
      final r = await repo.getMusicianReviews('ana');
      expect(r.single.reviewerName, 'Luis');
      expect(r.single.rating, 4);
    });

    test('traduce un 404', () async {
      when(() => service.getMusicianReviews('ana')).thenThrow(_http(404));
      expect(repo.getMusicianReviews('ana'), throwsA('Músico no encontrado.'));
    });
  });

  group('getFollowingSlugs', () {
    test('devuelve un conjunto sin repetidos', () async {
      when(() => service.getFollowingSlugs())
          .thenAnswer((_) async => ['a', 'b', 'a']);
      expect(await repo.getFollowingSlugs(), {'a', 'b'});
    });

    test('traduce un 401', () async {
      when(() => service.getFollowingSlugs()).thenThrow(_http(401));
      expect(repo.getFollowingSlugs(), throwsA('Tu sesión expiró. Inicia sesión de nuevo.'));
    });
  });

  group('addReview', () {
    test('mapea la reseña creada', () async {
      when(() => service.addReview('ana', 5, 'Genial')).thenAnswer((_) async =>
          {'id': 'r9', 'rating': 5, 'comment': 'Genial', 'reviewer_name': 'Yo'});
      final r = await repo.addReview('ana', 5, 'Genial');
      expect(r.id, 'r9');
      expect(r.comment, 'Genial');
    });

    test('traduce un 404', () async {
      when(() => service.addReview('ana', 5, null)).thenThrow(_http(404));
      expect(repo.addReview('ana', 5, null), throwsA('Músico no encontrado.'));
    });
  });
}
