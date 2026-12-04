import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:narino_cultura/features/profile/presentation/screens/privacy_policy_screen.dart';

import '../../../../support/profile_pump.dart';

const _canalAlmacen =
    MethodChannel('plugins.it_nomads.com/flutter_secure_storage');

void main() {
  tearDown(() => TestDefaultBinaryMessengerBinding
      .instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_canalAlmacen, null));

  testWidgets('si se sale antes de saber si hay sesión, no navega ni avisa',
      (tester) async {
    final lectura = Completer<String?>();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_canalAlmacen, (call) => lectura.future);
    final router = await pumpProfileRouted(
      tester,
      const Scaffold(body: Text('INICIO')),
      extraRoutes: [
        GoRoute(path: '/p', builder: (_, __) => const PrivacyPolicyScreen())
      ],
      size: const Size(800, 6000),
    );
    router.push('/p');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Eliminar tu cuenta'));
    await tester.pump();
    router.pop();
    await tester.pumpAndSettle();
    lectura.complete('tok');
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('INICIO'), findsOneWidget);
    expect(find.text('RUTA /profile/delete-account'), findsNothing);
  });
}
