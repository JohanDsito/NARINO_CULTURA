import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/core/network/api_error.dart';
import 'package:narino_cultura/features/profile/data/account_security_repository.dart';
import 'package:narino_cultura/features/profile/domain/pendientes_de_la_cuenta.dart';
import 'package:narino_cultura/features/profile/data/account_security_service.dart';

class _MockAccountSecurityService extends Mock
    implements AccountSecurityService {}

/// Construye un [DioException] como el que lanzaría Dio ante una respuesta
/// HTTP con [statusCode], para probar el manejo de errores del repositorio.
DioException _httpError(int statusCode, {Object? data}) {
  final options = RequestOptions(path: '/test');
  return DioException(
    requestOptions: options,
    type: DioExceptionType.badResponse,
    response: Response(
      requestOptions: options,
      statusCode: statusCode,
      data: data,
    ),
  );
}

void main() {
  late _MockAccountSecurityService service;
  late AccountSecurityRepository repo;

  setUp(() {
    service = _MockAccountSecurityService();
    repo = AccountSecurityRepository(service: service);
  });

  group('deleteAccount', () {
    test('llama al servicio con la contraseña dada', () async {
      when(() => service.deleteAccount(password: any(named: 'password')))
          .thenAnswer((_) async {});

      await repo.deleteAccount(password: '1234');

      verify(() => service.deleteAccount(password: '1234')).called(1);
    });

    test('traduce un 403 a un mensaje entendible', () async {
      when(() => service.deleteAccount(password: any(named: 'password')))
          .thenThrow(_httpError(403));

      await expectLater(
        repo.deleteAccount(password: 'mala'),
        throwsA('No tienes permiso para realizar esta acción.'),
      );
    });

    test('V-0035: el único administrador (409) ve el aviso del servidor', () async {
      const aviso = 'Eres el único administrador: crea otro antes de eliminar tu cuenta.';
      when(() => service.deleteAccount(password: any(named: 'password')))
          .thenThrow(_httpError(409, data: {'detail': aviso, 'code': 'last_admin'}));

      await expectLater(repo.deleteAccount(password: '1234'), throwsA(aviso));
    });

    test('V-0037: con algo por cerrar (409) trae la lista del servidor', () async {
      when(() => service.deleteAccount(password: any(named: 'password'))).thenThrow(_httpError(409, data: {
        'detail': 'Antes de eliminar tu cuenta, cierra lo que tienes pendiente.',
        'code': 'pending_items',
        'pending': ['Tienes 1 reclamo abierto: espera a que se resuelva antes de eliminar tu cuenta.'],
      }));

      await expectLater(
        repo.deleteAccount(password: '1234'),
        throwsA(isA<PendientesDeLaCuenta>()
            .having((e) => e.mensaje, 'mensaje', 'Antes de eliminar tu cuenta, cierra lo que tienes pendiente.')
            .having((e) => e.pendientes, 'pendientes',
                ['Tienes 1 reclamo abierto: espera a que se resuelva antes de eliminar tu cuenta.'])),
      );
    });

    test('un pending_items sin lista no rompe: queda solo el mensaje', () async {
      when(() => service.deleteAccount(password: any(named: 'password'))).thenThrow(
          _httpError(409, data: {'detail': 'Antes de eliminar tu cuenta, cierra lo que tienes pendiente.', 'code': 'pending_items'}));

      await expectLater(
        repo.deleteAccount(password: '1234'),
        throwsA(isA<PendientesDeLaCuenta>()
            .having((e) => e.toString(), 'texto', 'Antes de eliminar tu cuenta, cierra lo que tienes pendiente.')),
      );
    });

    test('con un pago en curso (409) muestra el aviso temporal del servidor', () async {
      const aviso = 'Hay un pago en curso por una de las obras: no se puede '
          'eliminar todavía. Intenta de nuevo en unas horas.';
      when(() => service.deleteAccount(password: any(named: 'password')))
          .thenThrow(_httpError(409,
              data: {'detail': aviso, 'code': 'payment_in_progress'}));

      await expectLater(
        repo.deleteAccount(password: '1234'),
        throwsA(aviso),
      );
    });

    test('traduce un error inesperado a un mensaje genérico', () async {
      when(() => service.deleteAccount(password: any(named: 'password')))
          .thenThrow(_httpError(500));

      await expectLater(
        repo.deleteAccount(password: '1234'),
        throwsA(ApiError.errorServidor),
      );
    });
  });
}
