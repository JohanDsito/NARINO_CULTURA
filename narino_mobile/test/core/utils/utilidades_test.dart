import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/constants/api_constants.dart';
import 'package:narino_cultura/core/constants/app_constants.dart';
import 'package:narino_cultura/core/constants/env_constants.dart';
import 'package:narino_cultura/core/network/api_error.dart';
import 'package:narino_cultura/core/utils/money.dart';
import 'package:narino_cultura/core/utils/storage_utils.dart';

void main() {
  group('formatCOP', () {
    test('agrupa los miles con punto', () {
      expect(formatCOP(0), r'$0');
      expect(formatCOP(999), r'$999');
      expect(formatCOP(1000), r'$1.000');
      expect(formatCOP(1250000), r'$1.250.000');
      expect(formatCOP(1234567.89), r'$1.234.568');
      // Formato del producto: sin espacio y sin decimales, igual que el backend y la web.
      expect(formatCOP(410000), r'$410.000');
    });

    test(
        'la mitad exacta va al par, como format_price del backend (valores sacados de format_price)',
        () {
      expect(formatCOP(0.5), r'$0');
      expect(formatCOP(1.5), r'$2');
      expect(formatCOP(2.5), r'$2');
      expect(formatCOP(3.5), r'$4');
      expect(formatCOP(1000.4), r'$1.000');
      expect(formatCOP(1000.5), r'$1.000');
      expect(formatCOP(1000.6), r'$1.001');
      expect(formatCOP(1001.5), r'$1.002');
      expect(formatCOP(410000.50), r'$410.000');
      expect(formatCOP(999999.5), r'$1.000.000');
    });

    test(
        'un negativo lleva el signo después del \$, como el backend; un casi cero queda \$0',
        () {
      expect(formatCOP(-5000), r'$-5.000');
      expect(formatCOP(-2.5), r'$-2');
      expect(formatCOP(-0.2), r'$0');
    });
  });

  group('StorageUtils', () {
    setUp(() => FlutterSecureStorage.setMockInitialValues({}));

    test('guarda, lee y borra los tokens', () async {
      expect(await StorageUtils.hasToken(), isFalse);
      await StorageUtils.saveTokens(accessToken: 'a', refreshToken: 'r');
      expect(await StorageUtils.getAccessToken(), 'a');
      expect(await StorageUtils.getRefreshToken(), 'r');
      expect(await StorageUtils.hasToken(), isTrue);

      await StorageUtils.clearTokens();
      expect(await StorageUtils.getAccessToken(), isNull);
      expect(await StorageUtils.getRefreshToken(), isNull);
      expect(await StorageUtils.hasToken(), isFalse);
    });

    test('un token vacío no cuenta como sesión', () async {
      await StorageUtils.saveTokens(accessToken: '', refreshToken: 'r');
      expect(await StorageUtils.hasToken(), isFalse);
    });
  });

  group('constantes', () {
    test('ApiConstants usa la URL del entorno', () {
      expect(ApiConstants.baseUrl, EnvConstants.apiBaseUrl);
      expect(ApiConstants.auctionWsBase, EnvConstants.auctionWsBaseUrl);
      expect(ApiConstants.login, startsWith('/api/v1/'));
      expect(ApiConstants.eventDetail, contains('{id}'));
      expect(ApiConstants.musicianDetail, contains('{slug}'));
      expect(ApiConstants.sendTimeout, greaterThan(ApiConstants.connectTimeout));
    });

    test('AppConstants', () {
      expect(AppConstants.appName, 'Nariño Cultura');
      expect(AppConstants.accessTokenKey, isNotEmpty);
      expect(AppConstants.refreshTokenKey, isNotEmpty);
    });
  });

  group('ApiError.isNetwork', () {
    DioException de(DioExceptionType t) =>
        DioException(requestOptions: RequestOptions(path: '/x'), type: t);

    test('es de red cuando no hubo respuesta del servidor', () {
      for (final t in [
        DioExceptionType.connectionTimeout,
        DioExceptionType.sendTimeout,
        DioExceptionType.receiveTimeout,
        DioExceptionType.connectionError,
      ]) {
        expect(ApiError.isNetwork(de(t)), isTrue, reason: '$t');
      }
    });

    test('una respuesta con error HTTP o una cancelación no es de red', () {
      expect(ApiError.isNetwork(de(DioExceptionType.badResponse)), isFalse);
      expect(ApiError.isNetwork(de(DioExceptionType.cancel)), isFalse);
      expect(ApiError.isNetwork(de(DioExceptionType.unknown)), isFalse);
    });
  });
}
