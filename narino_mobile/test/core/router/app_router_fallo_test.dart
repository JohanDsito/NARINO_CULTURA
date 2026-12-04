import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/core/router/app_router.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';

import '../../support/cobd_almacen_roto.dart';
import '../../support/cobd_harness.dart';

// Sin setMockInitialValues: el llavero seguro responde con error.
void main() {
  setUpAll(() => ApiClient.instance.init());

  testWidgets('si el llavero falla, el router no deja pasar y va al login',
      (tester) async {
    cobdRomperAlmacen();
    cobdPantalla(tester, ancho: 800, alto: 3000);
    late GoRouter router;
    await tester.pumpWidget(ProviderScope(
      child: Consumer(builder: (context, ref, _) {
        router = ref.watch(appRouterProvider);
        return MaterialApp.router(theme: AppTheme.light, routerConfig: router);
      }),
    ));
    await cobdAsentar(tester);
    router.go('/home');
    await cobdAsentar(tester, pasos: 12);
    expect(router.routerDelegate.currentConfiguration.uri.path, '/login');
  });
}
