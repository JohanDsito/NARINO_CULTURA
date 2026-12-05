import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:narino_cultura/core/router/rutas_abiertas.dart';
import 'package:narino_cultura/features/legal/data/legal_service.dart';
import 'package:narino_cultura/features/legal/domain/textos_legales.dart';
import 'package:narino_cultura/features/legal/presentation/providers/legal_providers.dart';
import 'package:narino_cultura/features/legal/presentation/screens/aceptacion_legal_screen.dart';

import '../../../../support/cobd_harness.dart';

/// Cuenta las aceptaciones; cada una termina cuando la prueba lo dice.
class _Servicio extends LegalService {
  final pedidos = <Completer<void>>[];

  @override
  Future<void> aceptar() {
    final c = Completer<void>();
    pedidos.add(c);
    return c.future;
  }
}

void main() {
  late _Servicio servicio;
  late ProviderContainer contenedor;

  setUp(() => servicio = _Servicio());

  /// La pantalla encima del inicio, como la abre la app.
  Future<void> abrir(WidgetTester tester, {bool encima = true}) async {
    cobdPantalla(tester);
    final pantalla = encima
        ? Scaffold(
            body: Builder(
                builder: (context) => TextButton(
                    onPressed: () => context.push(kRutaAceptacionLegal), child: const Text('INICIO'))))
        : const AceptacionLegalScreen();
    await tester.pumpWidget(cobdApp(
      pantalla,
      overrides: [legalServiceProvider.overrideWithValue(servicio)],
      rutas: [GoRoute(path: kRutaAceptacionLegal, builder: (_, __) => const AceptacionLegalScreen())],
      destinos: ['/home', kRutaPoliticaPrivacidad, kRutaTerminos],
    ));
    if (encima) {
      await tester.tap(find.text('INICIO'));
      await tester.pumpAndSettle();
    }
    contenedor = ProviderScope.containerOf(tester.element(find.byType(AceptacionLegalScreen)));
  }

  Future<void> marcar(WidgetTester tester) async {
    await tester.tap(find.byType(Checkbox).first);
    await tester.tap(find.byType(Checkbox).last);
    await tester.pump();
  }

  Finder aceptar() => find.text('Aceptar y continuar');

  testWidgets('explica qué pasó y ofrece leer los dos documentos', (tester) async {
    await abrir(tester);
    expect(find.text(kTituloAceptacion), findsOneWidget);
    expect(find.text(kExplicacionAceptacion), findsOneWidget);
    expect(find.byType(Checkbox), findsNWidgets(2));
    expect(find.text(kAceptarPrivacidad), findsNothing);
  });

  testWidgets('sin las dos casillas no acepta y dice cuál falta', (tester) async {
    await abrir(tester);
    await tester.tap(aceptar());
    await tester.pump();
    expect(find.text(kAceptarPrivacidad), findsOneWidget);
    expect(find.text(kAceptarTerminos), findsOneWidget);
    await tester.tap(find.byType(Checkbox).first);
    await tester.pump();
    await tester.tap(aceptar());
    await tester.pump();
    expect(find.text(kAceptarPrivacidad), findsNothing);
    expect(find.text(kAceptarTerminos), findsOneWidget);
    expect(servicio.pedidos, isEmpty);
  });

  testWidgets('dos toques seguidos a «Aceptar» mandan una sola aceptación; al terminar avisa y vuelve', (tester) async {
    await abrir(tester);
    await marcar(tester);
    await tester.tap(aceptar());
    await tester.tap(aceptar(), warnIfMissed: false);
    await tester.pump();
    expect(servicio.pedidos, hasLength(1));
    servicio.pedidos.single.complete();
    await tester.pumpAndSettle();
    expect(find.text(kAceptados), findsOneWidget);
    expect(find.byType(AceptacionLegalScreen), findsNothing);
    expect(find.text('INICIO'), findsOneWidget);
    expect(contenedor.read(aplazamientoLegalProvider), isFalse);
  });

  testWidgets('si falla, lo dice y deja intentarlo de nuevo', (tester) async {
    await abrir(tester);
    await marcar(tester);
    await tester.tap(aceptar());
    await tester.pump();
    servicio.pedidos.single.completeError(DioException(
      requestOptions: RequestOptions(path: '/'),
      type: DioExceptionType.connectionError,
    ));
    await tester.pumpAndSettle();
    expect(find.textContaining('Sin conexión'), findsOneWidget);
    expect(find.byType(AceptacionLegalScreen), findsOneWidget);
    await tester.tap(aceptar());
    await tester.pump();
    expect(servicio.pedidos, hasLength(2));
  });

  testWidgets('si la persona sale mientras se guarda, no pasa nada', (tester) async {
    await abrir(tester);
    await marcar(tester);
    await tester.tap(aceptar());
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    servicio.pedidos.single.complete();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('si falla cuando la persona ya salió, no pasa nada', (tester) async {
    await abrir(tester);
    await marcar(tester);
    await tester.tap(aceptar());
    await tester.pump();
    await tester.pumpWidget(const SizedBox());
    servicio.pedidos.single.completeError(DioException(requestOptions: RequestOptions(path: '/')));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('«Ahora no» vuelve y la deja aplazada', (tester) async {
    await abrir(tester);
    await tester.tap(find.text('Ahora no'));
    await tester.pumpAndSettle();
    expect(find.text('INICIO'), findsOneWidget);
    expect(contenedor.read(aplazamientoLegalProvider), isTrue);
    expect(servicio.pedidos, isEmpty);
  });

  testWidgets('sin pantalla anterior, sale al inicio', (tester) async {
    await abrir(tester, encima: false);
    await tester.tap(find.text('Ahora no'));
    await tester.pumpAndSettle();
    expect(find.text('DESTINO /home'), findsOneWidget);
  });
}
