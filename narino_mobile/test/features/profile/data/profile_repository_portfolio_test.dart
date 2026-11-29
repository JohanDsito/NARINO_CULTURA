import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/core/network/api_error.dart';
import 'package:narino_cultura/features/profile/data/profile_repository.dart';
import 'package:narino_cultura/features/profile/data/profile_service.dart';

class _MockProfileService extends Mock implements ProfileService {}

DioException _connectionError() => DioException(
      requestOptions: RequestOptions(path: '/x'),
      type: DioExceptionType.connectionError,
    );

void main() {
  late _MockProfileService service;
  late ProfileRepository repo;

  setUp(() {
    service = _MockProfileService();
    repo = ProfileRepository(service: service);
  });

  group('updatePortfolioItemOrder', () {
    test('envía el nuevo orden y mapea el elemento devuelto', () async {
      when(() => service.updatePortfolioItem('p1', 'i1', {'orden': 3}))
          .thenAnswer((_) async => {'id': 'i1', 'tipo': 'video', 'orden': 3});

      final item = await repo.updatePortfolioItemOrder(
          profileId: 'p1', itemId: 'i1', orden: 3);

      expect(item.id, 'i1');
      expect(item.isVideo, isTrue);
      expect(item.orden, 3);
    });

    test('traduce un error de conexión a un mensaje entendible', () async {
      when(() => service.updatePortfolioItem(any(), any(), any()))
          .thenThrow(_connectionError());

      await expectLater(
        repo.updatePortfolioItemOrder(profileId: 'p', itemId: 'i', orden: 0),
        throwsA(ApiError.sinConexion),
      );
    });
  });

  group('deletePortfolioItem', () {
    test('delega en el servicio con el perfil y el elemento', () async {
      when(() => service.deletePortfolioItem('p1', 'i1'))
          .thenAnswer((_) async {});

      await repo.deletePortfolioItem('p1', 'i1');

      verify(() => service.deletePortfolioItem('p1', 'i1')).called(1);
    });

    test('traduce un error de conexión a un mensaje entendible', () async {
      when(() => service.deletePortfolioItem(any(), any()))
          .thenThrow(_connectionError());

      await expectLater(
        repo.deletePortfolioItem('p', 'i'),
        throwsA(ApiError.sinConexion),
      );
    });
  });
}
