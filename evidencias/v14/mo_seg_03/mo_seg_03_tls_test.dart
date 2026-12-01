// MO-SEG-03 (evidencia V-0017, no se sube al repo): la app rechaza un servidor con un certificado no confiable.
//
// El servidor de evidencias/v14/mo_seg_03/servidor_tls.py presenta un certificado autofirmado en 127.0.0.1:8443
// (adb reverse tcp:8443 tcp:8443). Si la app valida certificados, el saludo TLS falla y no se envía nada.
//
//   flutter test integration_test/mo_seg_03_tls_test.dart -d <dispositivo> \
//     --dart-define=API_BASE_URL=https://127.0.0.1:8443

import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:narino_cultura/bootstrap.dart';
import 'package:narino_cultura/core/constants/api_constants.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/core/utils/storage_utils.dart';
import 'package:narino_cultura/features/auth/presentation/screens/login_screen.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';

import 'support/app_de_prueba.dart';
import 'support/entorno_pruebas.dart';
import 'support/espera.dart';

void main() {
  EntornoPruebas.exigirEntornoSeguro();
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(prepararArranque);
  setUp(StorageUtils.clearTokens);

  testWidgets('MO-SEG-03: la API rechaza el certificado no confiable', (tester) async {
    Object? error;
    try {
      await ApiClient.instance.dio.post(
        ApiConstants.login,
        data: {'email': 'comprador@demo.test', 'password': 'NoImporta123!'},
      );
    } catch (e) {
      error = e;
    }
    expect(error, isA<DioException>());
    final dio = error! as DioException;
    debugPrint('MO-SEG-03 API: tipo=${dio.type} causa=${dio.error}');
    expect(dio.error, isA<HandshakeException>());
    expect(dio.response, isNull, reason: 'No debe llegar ninguna respuesta del servidor');
    expect(await StorageUtils.hasToken(), isFalse);
  });

  testWidgets('MO-SEG-03: el login no entra y avisa del error de conexión', (tester) async {
    final login = find.byType(LoginScreen);
    await AppDePrueba.abrir(tester, login);
    await tester.enterText(
        find.descendant(of: login, matching: find.widgetWithText(TextFormField, 'Correo electrónico')),
        'comprador@demo.test');
    await tester.enterText(
        find.descendant(of: login, matching: find.widgetWithText(TextFormField, 'Contraseña')),
        'NoImporta123!');
    await AppDePrueba.tocar(tester, find.widgetWithText(NcPrimaryButton, 'Iniciar sesión'));

    final aviso = find.descendant(of: login, matching: find.byType(NcBanner));
    await Espera.hasta(tester, aviso);
    debugPrint('MO-SEG-03 UI: aviso «${tester.widget<NcBanner>(aviso).message}»');
    expect(login, findsOneWidget);
    expect(await StorageUtils.hasToken(), isFalse);
  });
}
