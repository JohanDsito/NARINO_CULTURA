import 'dart:async';

import 'package:narino_cultura/core/push/aviso_push.dart';
import 'package:narino_cultura/core/push/mensajeria.dart';

/// [Mensajeria] en memoria: las pruebas deciden si Firebase arranca, si la persona da permiso y qué avisos llegan.
class MensajeriaFalsa implements Mensajeria {
  MensajeriaFalsa({this.arranca = true, this.permiso = true, this.inicial});

  bool arranca;
  bool permiso;
  AvisoPush? inicial;

  /// Lo que lanzan registrar y desregistrar, si no es `null`.
  Object? falla;
  int registrados = 0;
  int desregistrados = 0;
  int permisosPedidos = 0;

  final fids = StreamController<String>.broadcast();
  final enPantalla = StreamController<AvisoPush>.broadcast();
  final tocados = StreamController<AvisoPush>.broadcast();

  Future<void> cerrar() async {
    await fids.close();
    await enPantalla.close();
    await tocados.close();
  }

  @override
  Future<bool> iniciar() async => arranca;

  @override
  Future<bool> pedirPermiso() async {
    permisosPedidos++;
    return permiso;
  }

  @override
  Future<void> registrar() async {
    if (falla != null) throw falla!;
    registrados++;
  }

  @override
  Future<void> desregistrar() async {
    if (falla != null) throw falla!;
    desregistrados++;
  }

  @override
  Stream<String> get registros => fids.stream;

  @override
  Stream<AvisoPush> get avisosEnPantalla => enPantalla.stream;

  @override
  Stream<AvisoPush> get avisosTocados => tocados.stream;

  @override
  Future<AvisoPush?> avisoQueAbrioLaApp() async => inicial;
}
