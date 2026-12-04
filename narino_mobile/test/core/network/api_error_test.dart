import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/api_error.dart';
import 'package:narino_cultura/features/auth/data/auth_repository.dart';
import 'package:narino_cultura/features/legal/domain/textos_legales.dart';

DioException _network(DioExceptionType type) => DioException(
      requestOptions: RequestOptions(path: '/x'),
      type: type,
    );

DioException _http(int code, [Object? data]) => DioException(
      requestOptions: RequestOptions(path: '/x'),
      type: DioExceptionType.badResponse,
      response: Response(
        requestOptions: RequestOptions(path: '/x'),
        statusCode: code,
        data: data,
      ),
    );

void main() {
  group('ApiError.message (MO-DISP-03, MO-USA-02)', () {
    test('distingue tiempo agotado de sin conexión', () {
      for (final type in [
        DioExceptionType.connectionTimeout,
        DioExceptionType.sendTimeout,
        DioExceptionType.receiveTimeout,
      ]) {
        expect(ApiError.message(_network(type)), ApiError.tiempoAgotado);
      }
      expect(
        ApiError.message(_network(DioExceptionType.connectionError)),
        ApiError.sinConexion,
      );
    });

    test('MO-SEG-03: un certificado no confiable dice que la conexión no es segura, sin detalles', () {
      final handshake = DioException(
        requestOptions: RequestOptions(path: '/x'),
        error: const HandshakeException(
            'Handshake error in client', OSError('CERTIFICATE_VERIFY_FAILED: self signed certificate')),
      );
      expect(handshake.type, DioExceptionType.unknown);
      expect(ApiError.message(handshake), ApiError.conexionNoSegura);
      expect(ApiError.message(_network(DioExceptionType.badCertificate)),
          ApiError.conexionNoSegura);
      expect(ApiError.conexionNoSegura, isNot(contains('CERTIFICATE')));
      expect(ApiError.conexionNoSegura, isNot(contains('Handshake')));

      // Otro error desconocido sigue siendo el genérico
      final otro = DioException(
          requestOptions: RequestOptions(path: '/x'), error: StateError('x'));
      expect(ApiError.message(otro), ApiError.inesperado);
    });

    test('un 5xx nunca muestra el cuerpo (HTML o traceback)', () {
      expect(
        ApiError.message(_http(500, '<html><body>Server Error (500)</body></html>')),
        ApiError.errorServidor,
      );
      expect(
        ApiError.message(_http(502, {'detail': 'Traceback (most recent call last): ...'})),
        ApiError.errorServidor,
      );
    });

    test('un cuerpo de texto crudo no se muestra aunque no sea 5xx', () {
      expect(
        ApiError.message(_http(400, 'Bad Request: <script>')),
        ApiError.inesperado,
      );
    });

    test('toma los mensajes de DRF: detail, non_field_errors y campos', () {
      expect(ApiError.message(_http(400, {'detail': 'Obra vendida.'})), 'Obra vendida.');
      expect(
        ApiError.message(_http(400, {
          'non_field_errors': ['Credenciales inválidas.'],
        })),
        'Credenciales inválidas.',
      );
      expect(
        ApiError.message(_http(400, {
          'price': ['Asegúrese de que este valor sea mayor que 0.'],
        })),
        'Asegúrese de que este valor sea mayor que 0.',
      );
    });

    test('ignora mensajes demasiado largos para ser de una persona', () {
      expect(
        ApiError.message(_http(400, {'detail': 'x' * 500})),
        ApiError.inesperado,
      );
    });

    test('los textos propios por código tienen prioridad', () {
      expect(
        ApiError.message(_http(404), byStatus: const {404: 'Obra no encontrada.'}),
        'Obra no encontrada.',
      );
      expect(ApiError.message(_http(404)), ApiError.noEncontrado);
      expect(ApiError.message(_http(401)), ApiError.sesionExpirada);
      expect(ApiError.message(_http(429)), ApiError.demasiadosIntentos);
    });

    test('un 403 usa el mensaje del backend si lo hay', () {
      expect(
        ApiError.message(_http(403, {'detail': 'Solo el dueño puede editarla.'})),
        'Solo el dueño puede editarla.',
      );
      expect(ApiError.message(_http(403)), ApiError.sinPermiso);
    });
  });

  group('AuthRepository.friendlyLoginMessage (MO-USA-02)', () {
    test('credenciales inválidas dice qué hacer', () {
      expect(
        AuthRepository.friendlyLoginMessage('Credenciales inválidas.'),
        contains('¿Olvidaste tu contraseña?'),
      );
    });

    test('correo sin verificar indica abrir el enlace', () {
      expect(
        AuthRepository.friendlyLoginMessage(
            'Debe verificar su email antes de iniciar sesión.'),
        contains('confirma tu correo'),
      );
    });

    test('un mensaje desconocido del backend se muestra tal cual', () {
      expect(AuthRepository.friendlyLoginMessage('Otro motivo.'), 'Otro motivo.');
    });
  });

  group('V-0037 (G): con legal_pending', () {
    const porAceptar = {
      'detail': 'Actualizamos los Términos y condiciones y la Política de privacidad. Acéptalos para continuar: si no '
          'ves cómo, entra en la web o actualiza la app.',
      'code': 'legal_pending',
    };

    test('no repite el texto para las apps anteriores: la app ya abrió su pantalla para aceptar', () {
      expect(ApiError.message(_http(400, porAceptar)), kAceptaParaContinuar);
      // Ni con un texto propio para el 400 de esa pantalla
      expect(ApiError.message(_http(400, porAceptar), byStatus: {400: 'Otro'}), kAceptaParaContinuar);
      expect(ApiError.extractMessage(porAceptar), kAceptaParaContinuar);
      expect(kAceptaParaContinuar, 'Acepta los términos y la política para continuar.');
    });

    test('otro código sigue con el detail del servidor', () {
      const otro = {'detail': 'Elige cómo recibir tu obra antes de pagar.', 'code': 'delivery_required'};
      expect(ApiError.message(_http(400, otro)), 'Elige cómo recibir tu obra antes de pagar.');
      expect(ApiError.extractMessage(otro), 'Elige cómo recibir tu obra antes de pagar.');
    });
  });

  group('fieldMessage', () {
    test('devuelve el primer mensaje del campo (lista o texto)', () {
      expect(ApiError.fieldMessage({'password': ['Muy corta.', 'x']}, 'password'),
          'Muy corta.');
      expect(ApiError.fieldMessage({'token': 'Inválido.'}, 'token'), 'Inválido.');
    });

    test('devuelve null si falta el campo, está vacío o la respuesta no es un mapa',
        () {
      expect(ApiError.fieldMessage({'otro': ['x']}, 'password'), isNull);
      expect(ApiError.fieldMessage({'password': <String>[]}, 'password'), isNull);
      expect(ApiError.fieldMessage('texto', 'password'), isNull);
      expect(ApiError.fieldMessage(null, 'password'), isNull);
    });
  });

  group('messagesOutside', () {
    test('une los mensajes de los campos que no están en la lista', () {
      final data = {
        'email': ['Ya existe.'],
        'accept_privacy_policy': ['Debes aceptar la política.'],
        'non_field_errors': ['Algo general.'],
      };
      expect(ApiError.messagesOutside(data, {'email'}),
          'Debes aceptar la política. Algo general.');
    });

    test('devuelve null si no queda nada o la respuesta no es un mapa', () {
      expect(ApiError.messagesOutside({'email': ['x']}, {'email'}), isNull);
      expect(ApiError.messagesOutside({'role': <String>[]}, {'email'}), isNull);
      expect(ApiError.messagesOutside('texto', {'email'}), isNull);
      expect(ApiError.messagesOutside(null, {'email'}), isNull);
    });
  });
}
