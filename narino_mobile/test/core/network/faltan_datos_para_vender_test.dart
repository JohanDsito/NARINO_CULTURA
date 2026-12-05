import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/faltan_datos_para_vender.dart';

DioException _respuesta(Object? data) {
  final o = RequestOptions(path: '/x');
  return DioException(
    requestOptions: o,
    type: DioExceptionType.badResponse,
    response: Response(requestOptions: o, statusCode: 400, data: data),
  );
}

// V-0037: el 400 del backend cuando al artista le faltan datos para vender
void main() {
  test('con `missing` toma el mensaje y lo que falta', () {
    final e = FaltanDatosParaVender.de(_respuesta({
      'detail': 'Para vender, primero completa tus datos de pago y tus envíos en tu perfil.',
      'missing': ['payout_account', 'shipping'],
    }))!;
    expect(e.mensaje, 'Para vender, primero completa tus datos de pago y tus envíos en tu perfil.');
    expect(e.faltan, ['payout_account', 'shipping']);
    expect(e.toString(), e.mensaje);
  });

  test('lleva primero a los datos de pago; si solo faltan los envíos, a los envíos', () {
    expect(const FaltanDatosParaVender('m', ['payout_account', 'shipping']).ruta, '/profile/payout-account');
    expect(const FaltanDatosParaVender('m', ['shipping']).ruta, '/profile/shipping');
  });

  test('otro error no lo es', () {
    expect(FaltanDatosParaVender.de(_respuesta({'detail': 'Otra cosa'})), isNull);
    expect(FaltanDatosParaVender.de(_respuesta({'missing': []})), isNull);
    expect(FaltanDatosParaVender.de(_respuesta({'missing': 'shipping'})), isNull);
    expect(FaltanDatosParaVender.de(_respuesta('<html>')), isNull);
    expect(FaltanDatosParaVender.de(DioException(requestOptions: RequestOptions(path: '/x'))), isNull);
  });
}
