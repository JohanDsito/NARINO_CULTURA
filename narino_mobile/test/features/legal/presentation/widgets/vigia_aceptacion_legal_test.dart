import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/features/auth/domain/auth_state.dart';
import 'package:narino_cultura/features/auth/presentation/providers/auth_provider.dart';
import 'package:narino_cultura/features/legal/data/aviso_por_aceptar.dart';
import 'package:narino_cultura/features/legal/data/legal_service.dart';
import 'package:narino_cultura/features/legal/presentation/providers/legal_providers.dart';
import 'package:narino_cultura/features/legal/presentation/widgets/vigia_aceptacion_legal.dart';

import '../../../../support/cobd_auth.dart';

class _Servicio extends LegalService {
  bool falta = true;
  Object? falla;
  Completer<void>? espera;
  int preguntas = 0;

  @override
  Future<bool> pendiente() async {
    preguntas++;
    await espera?.future;
    if (falla case final f?) throw f;
    return falta;
  }
}

/// La sesión que la prueba abre y cierra.
class _Auth extends AuthNotifier {
  _Auth() : super(CobdRepoAuth());

  void entrar() => state = const AuthState(status: AuthStatus.authenticated);

  void salir() => state = const AuthState(status: AuthStatus.unauthenticated);
}

void main() {
  late _Servicio servicio;
  late _Auth auth;
  late int abiertas;
  late ProviderContainer contenedor;

  setUpAll(() => ApiClient.instance.init());

  setUp(() {
    servicio = _Servicio();
    abiertas = 0;
    FlutterSecureStorage.setMockInitialValues({});
  });

  Future<void> montar(WidgetTester tester, {bool conSesion = false, Key? llave}) async {
    if (conSesion) FlutterSecureStorage.setMockInitialValues({'jwt_access_token': 'token'});
    await tester.pumpWidget(ProviderScope(
      overrides: [
        legalServiceProvider.overrideWithValue(servicio),
        abrirAceptacionLegalProvider.overrideWithValue(() => abiertas++),
        authProvider.overrideWith((ref) => _Auth()),
      ],
      child: MaterialApp(home: VigiaAceptacionLegal(key: llave, child: const Text('APP'))),
    ));
    await tester.pump();
    contenedor = ProviderScope.containerOf(tester.element(find.text('APP')));
    auth = contenedor.read(authProvider.notifier) as _Auth;
  }

  testWidgets('al abrir la app con la sesión iniciada y algo por aceptar, la pide', (tester) async {
    await montar(tester, conSesion: true);
    expect(find.text('APP'), findsOneWidget);
    expect(abiertas, 1);
  });

  testWidgets('al abrir la app con todo aceptado, no la pide', (tester) async {
    servicio.falta = false;
    await montar(tester, conSesion: true);
    expect((servicio.preguntas, abiertas), (1, 0));
  });

  testWidgets('sin sesión ni pregunta', (tester) async {
    await montar(tester);
    expect((servicio.preguntas, abiertas), (0, 0));
  });

  testWidgets('sin red no la abre: se abrirá cuando una acción la necesite', (tester) async {
    servicio.falla = Exception('sin red');
    await montar(tester, conSesion: true);
    expect((servicio.preguntas, abiertas), (1, 0));
  });

  testWidgets('una acción que responde legal_pending la abre, aunque se haya dicho «Ahora no»', (tester) async {
    await montar(tester);
    contenedor.read(aplazamientoLegalProvider.notifier).aplazar();
    avisoPorAceptar.value++;
    expect(abiertas, 1);
  });

  testWidgets('al entrar la pide, y «Ahora no» de la visita anterior ya no cuenta', (tester) async {
    await montar(tester);
    contenedor.read(aplazamientoLegalProvider.notifier).aplazar();
    auth.entrar();
    await tester.pump();
    expect(contenedor.read(aplazamientoLegalProvider), isFalse);
    expect(abiertas, 1);
    // Un cambio que no es entrar (seguir con la sesión, salir) no pregunta de nuevo
    auth.salir();
    await tester.pump();
    expect(servicio.preguntas, 1);
  });

  testWidgets('con «Ahora no» en esta visita no se abre sola', (tester) async {
    servicio.espera = Completer<void>();
    await montar(tester, conSesion: true);
    // Dijo «Ahora no» mientras se preguntaba
    contenedor.read(aplazamientoLegalProvider.notifier).aplazar();
    servicio.espera!.complete();
    await tester.pump();
    expect(abiertas, 0);
  });

  testWidgets('aplazada desde antes, ni pregunta', (tester) async {
    await montar(tester);
    contenedor.read(aplazamientoLegalProvider.notifier).aplazar();
    final antes = servicio.preguntas;
    // La pantalla que vigila se vuelve a montar con la sesión iniciada: el aplazamiento sigue
    await montar(tester, conSesion: true, llave: const ValueKey(2));
    expect((servicio.preguntas, abiertas), (antes, 0));
  });

  testWidgets('si se cierra mientras pregunta, no abre nada', (tester) async {
    servicio.espera = Completer<void>();
    await montar(tester, conSesion: true);
    await tester.pumpWidget(const SizedBox());
    servicio.espera!.complete();
    await tester.pump();
    expect(abiertas, 0);
  });
}
