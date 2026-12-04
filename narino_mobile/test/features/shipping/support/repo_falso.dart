import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/features/marketplace/domain/order_model.dart';
import 'package:narino_cultura/features/payouts/domain/datos_de_pago_model.dart';
import 'package:narino_cultura/features/shipping/data/shipping_repository.dart';
import 'package:narino_cultura/features/shipping/domain/cotizacion_model.dart';
import 'package:narino_cultura/features/shipping/domain/direccion_model.dart';
import 'package:narino_cultura/features/shipping/domain/divipola_model.dart';
import 'package:narino_cultura/features/shipping/domain/envio_model.dart';
import 'package:narino_cultura/features/shipping/domain/envios_model.dart';
import 'package:narino_cultura/features/shipping/presentation/providers/shipping_provider.dart';

import '../shipping_data_test.dart' show direccionJson, divipolaJson, envioJson, grupoJson;

/// Repositorio de la entrega en memoria: cada llamada queda anotada y cada una puede fallar o esperar.
class RepoFalso extends ShippingRepository {
  List<DireccionModel> direcciones = [DireccionModel.fromJson(direccionJson)];
  CotizacionModel cotizacion = CotizacionModel.fromJson({'groups': [grupoJson()]});
  Object? errorDirecciones;
  Object? errorDivipola;
  Object? errorGuardar;
  Object? errorAccion;
  Object? errorCotizar;
  Object? errorFijar;
  Object? errorRecibi;
  EnviosModel? envios;
  Object? errorVendedor;
  final enviadas = <Map<String, Object?>>[];
  final listas = <String>[];
  final codigos = <(String, String)>[];
  Object? errorEnvios;
  Object? errorGuardarEnvios;
  final enviosGuardados = <EnviosModel>[];
  Completer<void>? puerta;

  final guardadas = <DireccionModel>[];
  final principales = <String>[];
  final borradas = <String>[];
  final cotizadas = <String?>[];
  final fijadas = <Map<String, Object?>>[];
  final recibidos = <String>[];

  /// Los pasos del reclamo (F, RF46): cuál y con qué datos.
  final reclamos = <(String, Map<String, Object?>)>[];
  Object? errorReclamo;

  Future<void> _esperar() async {
    if (puerta != null) await puerta!.future;
  }

  @override
  Future<DivipolaModel> getDivipola() async =>
      errorDivipola == null ? DivipolaModel.fromJson(divipolaJson) : throw errorDivipola!;

  @override
  Future<List<DireccionModel>> getDirecciones() async => errorDirecciones == null ? direcciones : throw errorDirecciones!;

  @override
  Future<DireccionModel> guardarDireccion(DireccionModel d) async {
    await _esperar();
    if (errorGuardar != null) throw errorGuardar!;
    guardadas.add(d);
    return DireccionModel(
        id: d.id.isEmpty ? 'd9' : d.id, destinatario: d.destinatario, telefono: d.telefono, municipio: d.municipio,
        direccion: d.direccion);
  }

  @override
  Future<void> hacerPrincipal(String id) async {
    await _esperar();
    if (errorAccion != null) throw errorAccion!;
    principales.add(id);
  }

  @override
  Future<void> borrarDireccion(String id) async {
    await _esperar();
    if (errorAccion != null) throw errorAccion!;
    borradas.add(id);
  }

  @override
  Future<CotizacionModel> cotizarCarrito(String? direccionId) async {
    cotizadas.add(direccionId);
    return errorCotizar == null ? cotizacion : throw errorCotizar!;
  }

  @override
  Future<CotizacionModel> cotizarOrden(String orderId, String? direccionId) async {
    cotizadas.add(direccionId);
    return errorCotizar == null ? cotizacion : throw errorCotizar!;
  }

  @override
  Future<OrderModel> fijarEntrega(String orderId,
      {required String? direccionId, required List<Map<String, String>> entregas, required int total}) async {
    await _esperar();
    if (errorFijar != null) throw errorFijar!;
    fijadas.add({'orden': orderId, 'direccion': direccionId, 'entregas': entregas, 'total': total});
    return OrderModel.fromJson({'id': orderId, 'shipments': [envioJson]});
  }

  @override
  Future<EnvioModel> marcarEnviada(String envioId,
      {required String transportadora, required String guia, String enlace = '', MultipartFile? foto}) async {
    await _esperar();
    if (errorVendedor != null) throw errorVendedor!;
    enviadas.add({'envio': envioId, 'transportadora': transportadora, 'guia': guia, 'enlace': enlace, 'foto': foto?.filename});
    return EnvioModel.fromJson({...envioJson, 'status': 'ENVIADO'});
  }

  @override
  Future<EnvioModel> marcarLista(String envioId) async {
    await _esperar();
    if (errorVendedor != null) throw errorVendedor!;
    listas.add(envioId);
    return EnvioModel.fromJson({...envioJson, 'status': 'LISTO_PARA_RECOGER'});
  }

  @override
  Future<EnvioModel> confirmarConCodigo(String envioId, String codigo) async {
    await _esperar();
    if (errorVendedor != null) throw errorVendedor!;
    codigos.add((envioId, codigo));
    return EnvioModel.fromJson({...envioJson, 'status': 'ENTREGADO'});
  }

  @override
  Future<EnviosModel?> getEnvios() async => errorEnvios == null ? envios : throw errorEnvios!;

  @override
  Future<EnviosModel> guardarEnvios(EnviosModel e) async {
    await _esperar();
    if (errorGuardarEnvios != null) throw errorGuardarEnvios!;
    enviosGuardados.add(e);
    return e;
  }

  Future<EnvioModel> _reclamo(String paso, Map<String, Object?> datos) async {
    await _esperar();
    if (errorReclamo != null) throw errorReclamo!;
    reclamos.add((paso, datos));
    return EnvioModel.fromJson(envioJson);
  }

  @override
  Future<EnvioModel> abrirReclamo(String envioId,
          {required String motivo, String descripcion = '', List<MultipartFile> fotos = const []}) =>
      _reclamo('abrir', {
        'envio': envioId,
        'motivo': motivo,
        'descripcion': descripcion,
        'fotos': [for (final f in fotos) f.filename],
      });

  @override
  Future<EnvioModel> aceptarCancelacion(String reclamoId) => _reclamo('aceptar', {'reclamo': reclamoId});

  @override
  Future<EnvioModel> responderReclamo(String reclamoId, {String respuesta = '', List<MultipartFile> fotos = const []}) =>
      _reclamo('responder', {'reclamo': reclamoId, 'respuesta': respuesta, 'fotos': [for (final f in fotos) f.filename]});

  @override
  Future<EnvioModel> darDireccionDeDevolucion(String reclamoId, String direccion) =>
      _reclamo('direccion', {'reclamo': reclamoId, 'direccion': direccion});

  @override
  Future<EnvioModel> recibiLaDevolucion(String reclamoId) => _reclamo('devolucion', {'reclamo': reclamoId});

  @override
  Future<EnvioModel> enviarCuentaDelReembolso(String reclamoId, DatosDePagoModel cuenta) =>
      _reclamo('cuenta', {'reclamo': reclamoId, ...cuenta.toJson()});

  @override
  Future<EnvioModel> recibiMiObra(String envioId) async {
    if (errorRecibi != null) throw errorRecibi!;
    recibidos.add(envioId);
    return EnvioModel.fromJson({...envioJson, 'status': 'ENTREGADO'});
  }
}

/// Monta [pantalla] encima de `inicio`. Las rutas a las que navega muestran `ruta:<ubicación>`, menos el formulario de
/// dirección, que vuelve con [nueva] al tocar «Volver con la dirección».
Future<GoRouter> montar(
  WidgetTester tester,
  Widget pantalla, {
  required List<Override> overrides,
  DireccionModel? nueva,
}) async {
  tester.view.physicalSize = const Size(430 * 3, 1800 * 3);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  Widget stub(GoRouterState s) => Scaffold(body: Text('ruta:${s.uri}'));
  final router = GoRouter(routes: [
    GoRoute(path: '/', builder: (_, __) => const Scaffold(body: Text('inicio'))),
    GoRoute(path: '/aqui', builder: (_, __) => pantalla),
    GoRoute(
      path: '/profile/addresses/form',
      builder: (context, s) => Scaffold(
        body: Column(children: [
          Text('formulario:${(s.extra as DireccionModel?)?.id ?? 'nueva'}'),
          TextButton(onPressed: () => context.pop(nueva), child: const Text('Volver con la dirección')),
        ]),
      ),
    ),
    for (final p in ['/marketplace/checkout', '/profile/addresses']) GoRoute(path: p, builder: (_, s) => stub(s)),
  ]);
  addTearDown(router.dispose);
  await tester.pumpWidget(ProviderScope(
    overrides: overrides,
    child: MaterialApp.router(theme: AppTheme.light, routerConfig: router),
  ));
  router.push('/aqui');
  await asentar(tester);
  return router;
}

/// Deja correr un segundo: alcanza para que termine la transición de una ruta (la que sale se desmonta a los ~600 ms).
/// No usa `pumpAndSettle` porque un botón que carga gira sin parar.
Future<void> asentar(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

List<Override> conRepo(RepoFalso repo) => [shippingRepositoryProvider.overrideWithValue(repo)];

/// La miniatura N de las fotos de un reclamo que se llaman [nombre] («Tus fotos», «Fotos del comprador»).
Finder miniatura(String nombre, int n) =>
    find.byWidgetPredicate((w) => w is Semantics && w.properties.label == '$nombre: foto $n');

/// Las miniaturas de las fotos elegidas para mandar, dibujadas con los bytes que se leyeron.
final miniaturas = find.byWidgetPredicate((w) => w is Image && w.image is MemoryImage);
