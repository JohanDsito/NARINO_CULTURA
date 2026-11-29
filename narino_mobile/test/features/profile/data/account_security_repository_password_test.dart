import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/core/network/api_error.dart';
import 'package:narino_cultura/features/profile/data/account_security_repository.dart';
import 'package:narino_cultura/features/profile/data/account_security_service.dart';

class _MockService extends Mock implements AccountSecurityService {}

void main() {
  late _MockService service;
  late AccountSecurityRepository repo;

  setUp(() {
    service = _MockService();
    repo = AccountSecurityRepository(service: service);
  });

  test('puede construirse sin servicio (usa el real)', () {
    expect(AccountSecurityRepository(), isA<AccountSecurityRepository>());
  });

  group('changePassword', () {
    test('delega en el servicio con la clave actual y la nueva', () async {
      when(() => service.changePassword(
            current: any(named: 'current'),
            nueva: any(named: 'nueva'),
          )).thenAnswer((_) async {});

      await repo.changePassword(current: 'vieja', nueva: 'nueva123');

      verify(() => service.changePassword(current: 'vieja', nueva: 'nueva123'))
          .called(1);
    });

    test('traduce un error de conexión a un mensaje entendible', () async {
      when(() => service.changePassword(
            current: any(named: 'current'),
            nueva: any(named: 'nueva'),
          )).thenThrow(DioException(
        requestOptions: RequestOptions(path: '/x'),
        type: DioExceptionType.connectionError,
      ));

      await expectLater(
        repo.changePassword(current: 'a', nueva: 'b'),
        throwsA(ApiError.sinConexion),
      );
    });
  });

  test('revokeOtherSessions traduce un 500 al mensaje de servidor', () async {
    when(() => service.revokeOtherSessions()).thenThrow(DioException(
      requestOptions: RequestOptions(path: '/x'),
      type: DioExceptionType.badResponse,
      response: Response(
          requestOptions: RequestOptions(path: '/x'), statusCode: 500),
    ));

    await expectLater(
        repo.revokeOtherSessions(), throwsA(ApiError.errorServidor));
  });
}
