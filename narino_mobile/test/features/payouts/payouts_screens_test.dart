// Con una llave nueva el constructor se ejecuta en la prueba (const no lo ejecuta): la línea queda cubierta.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/features/payouts/data/payouts_repository.dart';
import 'package:narino_cultura/features/payouts/domain/datos_de_pago_model.dart';
import 'package:narino_cultura/features/payouts/domain/mis_pagos_model.dart';
import 'package:narino_cultura/features/payouts/presentation/providers/payouts_provider.dart';
import 'package:narino_cultura/features/payouts/presentation/screens/my_payouts_screen.dart';
import 'package:narino_cultura/features/payouts/presentation/screens/payout_account_screen.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';

import 'payouts_data_test.dart' show bancoJson, liquidacionJson;

class _Repo extends PayoutsRepository {
  Object? errorPagos;
  Object? errorDatos;
  Object? errorGuardar;
  Completer<void>? puertaGuardar;
  MisPagosModel pagos = MisPagosModel.fromJson(const {'pending_total': '0', 'paid_total': '0', 'results': []});
  DatosDePagoModel? datos;
  final guardados = <DatosDePagoModel>[];

  @override
  Future<MisPagosModel> getMisPagos() async => errorPagos == null ? pagos : throw errorPagos!;

  @override
  Future<DatosDePagoModel?> getDatosDePago() async => errorDatos == null ? datos : throw errorDatos!;

  @override
  Future<DatosDePagoModel> guardarDatosDePago(DatosDePagoModel d) async {
    if (puertaGuardar != null) await puertaGuardar!.future;
    if (errorGuardar != null) throw errorGuardar!;
    guardados.add(d);
    return d;
  }
}

void main() {
  late _Repo repo;
  setUp(() => repo = _Repo());

  /// Monta [pantalla] encima de `inicio`, con `/profile/payout-account` como destino de prueba.
  Future<void> abrir(WidgetTester tester, Widget pantalla) async {
    tester.view.physicalSize = const Size(430 * 3, 1600 * 3);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, __) => const Scaffold(body: Text('inicio'))),
      GoRoute(path: '/aqui', builder: (_, __) => pantalla),
      GoRoute(path: '/profile/payout-account', builder: (_, __) => const Scaffold(body: Text('ruta:datos'))),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [payoutsRepositoryProvider.overrideWithValue(repo)],
      child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
    ));
    router.push('/aqui');
    await tester.pumpAndSettle();
  }

  group('Mis pagos', () {
    testWidgets('totales, destino enmascarado y cada liquidación', (tester) async {
      repo.pagos = MisPagosModel.fromJson({
        'pending_total': '150000.00',
        'paid_total': '135000.00',
        'payout_account': {'method': 'BANCO', 'bank_name': 'Bancolombia', 'account': '•••• 5678', 'holder_name': 'Ana'},
        'results': [
          liquidacionJson,
          {...liquidacionJson, 'id': 'p2', 'status': 'PENDIENTE', 'commission_amount': '0', 'paid_at': null},
        ],
      });
      await abrir(tester, MyPayoutsScreen(key: UniqueKey()));
      expect(find.text('Por pagarte'), findsOneWidget);
      expect(find.text('Te transferimos a Bancolombia •••• 5678, a nombre de Ana.'), findsOneWidget);
      expect(find.text('Te pagamos el 1 de diciembre de 2026 · referencia TRF-9'), findsOneWidget);
      expect(find.textContaining('menos 10.00 % de comisión'), findsOneWidget);
      expect(find.text('Pagada'), findsOneWidget);
      expect(find.text('Por pagar'), findsOneWidget);
      await tester.tap(find.text('Cambiar datos de pago'));
      await tester.pumpAndSettle();
      expect(find.text('ruta:datos'), findsOneWidget);
    });

    testWidgets('sin datos de pago ni ventas lo explica; una anulada se marca así', (tester) async {
      await abrir(tester, MyPayoutsScreen(key: UniqueKey()));
      expect(find.textContaining('Todavía no registras tus datos de pago'), findsOneWidget);
      expect(find.text('Registrar datos de pago'), findsOneWidget);
      expect(find.text('Aún no tienes pagos'), findsOneWidget);
    });

    testWidgets('V-0037: lo retenido hasta la entrega, con el envío y el motivo', (tester) async {
      repo.pagos = MisPagosModel.fromJson({
        'held_total': '147000.00',
        'pending_total': '0',
        'paid_total': '0',
        'results': [
          {
            ...liquidacionJson,
            'status': 'RETENIDA',
            'net_amount': '147000.00',
            'shipping_amount': '12000.00',
            'paid_at': null,
            'hold_reason': 'Se libera cuando se confirme la entrega.',
          },
        ],
      });
      await abrir(tester, MyPayoutsScreen(key: UniqueKey()));
      expect(find.text('Retenido'), findsOneWidget);
      expect(find.textContaining('hasta la entrega'), findsNothing);
      expect(find.text('\$147.000'), findsNWidgets(2));
      expect(find.textContaining('incluye \$12.000 del envío'), findsOneWidget);
      expect(find.text('Se libera cuando se confirme la entrega.'), findsOneWidget);
      expect(find.text('Retenida'), findsOneWidget);
    });

    testWidgets('una liquidación anulada', (tester) async {
      repo.pagos = MisPagosModel.fromJson({
        'pending_total': '0',
        'paid_total': '0',
        'results': [{...liquidacionJson, 'status': 'ANULADA', 'created_at': null}],
      });
      await abrir(tester, MyPayoutsScreen(key: UniqueKey()));
      expect(find.text('Anulada'), findsOneWidget);
      expect(find.text('Orden #ABCD1234 · \$150.000 menos 10.00 % de comisión'), findsOneWidget);
    });

    testWidgets('si falla, lo dice y se puede reintentar; también al deslizar', (tester) async {
      repo.errorPagos = 'Sin conexión';
      await abrir(tester, MyPayoutsScreen(key: UniqueKey()));
      expect(find.text('No pudimos cargar tus pagos'), findsOneWidget);
      repo.errorPagos = null;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(find.text('Aún no tienes pagos'), findsOneWidget);
      await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
      await tester.pumpAndSettle();
      expect(find.text('Por pagarte'), findsOneWidget);
    });
  });

  group('Datos de pago', () {
    Finder campo(String etiqueta) => find.widgetWithText(TextFormField, etiqueta);
    Future<void> guardar(WidgetTester tester) async {
      await tester.tap(find.text('Guardar datos de pago'));
      await tester.pumpAndSettle();
    }

    Future<void> elegir(WidgetTester tester, String actual, String opcion) async {
      await tester.tap(find.text(actual).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text(opcion).last);
      await tester.pumpAndSettle();
    }

    testWidgets('la primera vez valida la cuenta bancaria con los mensajes del servidor', (tester) async {
      await abrir(tester, PayoutAccountScreen(key: UniqueKey()));
      await tester.enterText(campo('Número de documento'), '12.345');
      await tester.enterText(campo('Número de cuenta'), '12-34');
      await guardar(tester);
      expect(find.text('Escribe el nombre del titular.'), findsOneWidget);
      expect(find.textContaining('sin espacios ni puntos'), findsOneWidget);
      expect(find.text('Escribe el banco.'), findsOneWidget);
      expect(find.text('Elige si la cuenta es de ahorros o corriente.'), findsOneWidget);
      expect(find.text('Escribe el número de cuenta, solo dígitos (6 a 20).'), findsOneWidget);
      expect(repo.guardados, isEmpty);
    });

    // Lo que se vio en el celular: el error se montaba en la etiqueta del campo siguiente, el del documento se
    // cortaba, los errores seguían después de corregir y el del banco pasaba al celular de Nequi.
    testWidgets('los errores no se montan, caben, se van al corregir y no pasan de un campo a otro', (tester) async {
      await abrir(tester, PayoutAccountScreen(key: UniqueKey()));
      await guardar(tester);
      final etiquetaSiguiente = tester.getTopLeft(find.text('Tipo de documento')).dy;
      expect(tester.getBottomLeft(find.text('Escribe el nombre del titular.')).dy, lessThan(etiquetaSiguiente));
      final documento = tester.widget<TextField>(
          find.descendant(of: campo('Número de documento'), matching: find.byType(TextField)));
      expect(documento.decoration!.errorMaxLines, 2);

      await tester.enterText(campo('Titular'), 'Ana Barniz');
      await tester.pumpAndSettle();
      expect(find.text('Escribe el nombre del titular.'), findsNothing);
      expect(find.text('Escribe el banco.'), findsOneWidget, reason: 'los demás siguen marcados hasta corregirlos');

      await elegir(tester, 'Cuenta bancaria', 'Nequi');
      expect(find.text('Escribe el banco.'), findsNothing);
      expect(find.textContaining('Escribe el celular de Nequi'), findsNothing, reason: 'aún no lo ha tocado');
      await tester.enterText(campo('Celular de Nequi'), '300');
      await tester.pumpAndSettle();
      expect(find.text('Escribe el celular de Nequi: 10 dígitos, empieza por 3.'), findsOneWidget);
    });

    testWidgets('con sus datos guardados, los cambia a Nequi y vuelve', (tester) async {
      repo.datos = DatosDePagoModel.fromJson(bancoJson);
      await abrir(tester, PayoutAccountScreen(key: UniqueKey()));
      expect(find.text('Ana Pérez'), findsOneWidget);
      await elegir(tester, 'Cédula de ciudadanía', 'Pasaporte');
      await elegir(tester, 'Cuenta bancaria', 'Nequi');
      expect(campo('Banco'), findsNothing);
      await tester.enterText(campo('Celular de Nequi'), '2001234567');
      await guardar(tester);
      expect(find.text('Escribe el celular de Nequi: 10 dígitos, empieza por 3.'), findsOneWidget);
      await tester.enterText(campo('Celular de Nequi'), '3001234567');
      await guardar(tester);
      final d = repo.guardados.single;
      expect((d.medio, d.celularNequi, d.tipoDocumento), ('NEQUI', '3001234567', 'PASAPORTE'));
      expect(find.text('inicio'), findsOneWidget);
      expect(find.text('Guardamos tus datos de pago.'), findsOneWidget);
    });

    testWidgets('elige el tipo de cuenta y guarda una cuenta bancaria nueva', (tester) async {
      await abrir(tester, PayoutAccountScreen(key: UniqueKey()));
      await tester.enterText(campo('Titular'), 'Ana');
      await tester.enterText(campo('Número de documento'), '1085123456');
      await tester.enterText(campo('Banco'), 'Bancolombia');
      await tester.enterText(campo('Número de cuenta'), '0012345678');
      await tester.tap(find.text('Tipo de cuenta'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Corriente').last);
      await tester.pumpAndSettle();
      await guardar(tester);
      expect(repo.guardados.single.tipoCuenta, 'CORRIENTE');
    });

    testWidgets('si el servidor rechaza, muestra su mensaje y deja volver a intentar', (tester) async {
      repo
        ..datos = DatosDePagoModel.fromJson(bancoJson)
        ..errorGuardar = 'No tienes perfil de artista.'
        ..puertaGuardar = Completer<void>();
      await abrir(tester, PayoutAccountScreen(key: UniqueKey()));
      await tester.tap(find.text('Guardar datos de pago'));
      await tester.pump();
      // Mientras guarda no se puede volver a tocar
      expect(tester.widget<NcPrimaryButton>(find.byType(NcPrimaryButton)).onPressed, isNull);
      repo.puertaGuardar!.complete();
      await tester.pumpAndSettle();
      expect(find.text('No tienes perfil de artista.'), findsOneWidget);
      expect(find.text('Guardar datos de pago'), findsOneWidget);
    });

    testWidgets('dos toques seguidos guardan una sola vez', (tester) async {
      repo
        ..datos = DatosDePagoModel.fromJson(bancoJson)
        ..puertaGuardar = Completer<void>();
      await abrir(tester, PayoutAccountScreen(key: UniqueKey()));
      await tester.tap(find.text('Guardar datos de pago'));
      await tester.tap(find.text('Guardar datos de pago'));
      repo.puertaGuardar!.complete();
      await tester.pumpAndSettle();
      expect(repo.guardados, hasLength(1));
      expect(find.text('inicio'), findsOneWidget);
    });

    testWidgets('si no se pueden cargar, lo dice y se puede reintentar', (tester) async {
      repo.errorDatos = 'Sin conexión';
      await abrir(tester, PayoutAccountScreen(key: UniqueKey()));
      expect(find.text('No pudimos cargar tus datos de pago'), findsOneWidget);
      repo.errorDatos = null;
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();
      expect(campo('Titular'), findsOneWidget);
    });
  });
}
