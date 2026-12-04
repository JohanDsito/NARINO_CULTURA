import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../../core/push/aviso_push.dart';
import '../../../../core/push/mensajeria.dart';
import '../../data/notifications_service.dart';

/// Lleva los avisos al celular como notificaciones push: registra el celular al iniciar sesión, lo quita al
/// cerrarla y entrega a la app los avisos que llegan con ella abierta o que la persona toca.
///
/// Un fallo del push nunca frena el inicio ni el cierre de sesión: los avisos siguen en la bandeja y por correo.
class PushController {
  PushController(this._mensajeria, this._service);

  final Mensajeria _mensajeria;
  final NotificationsService _service;
  String? _fid;
  StreamSubscription<String>? _registros;
  final List<StreamSubscription<AvisoPush>> _avisos = [];

  /// Escucha los avisos desde que abre la app (también el que la abrió estando cerrada).
  Future<void> escuchar({
    required void Function(AvisoPush aviso) alTocar,
    required void Function(AvisoPush aviso) enPantalla,
  }) async {
    if (!await _mensajeria.iniciar() || _avisos.isNotEmpty) return;
    _avisos
      ..add(_mensajeria.avisosTocados.listen(alTocar))
      ..add(_mensajeria.avisosEnPantalla.listen(enPantalla));
    final inicial = await _mensajeria.avisoQueAbrioLaApp();
    if (inicial != null) alTocar(inicial);
  }

  /// Tras iniciar sesión: pide permiso y registra este celular a nombre de quien entró. Firebase entrega el FID
  /// por [Mensajeria.registros], ahora y cada vez que lo renueva; cada uno se manda al backend.
  Future<void> alEntrar() async {
    try {
      if (!await _mensajeria.iniciar()) return;
      // Si la persona no da permiso, no se registra: no le llegaría nada
      if (!await _mensajeria.pedirPermiso()) return;
      _registros ??= _mensajeria.registros.listen(_registrar);
      await _mensajeria.registrar();
    } catch (e) {
      debugPrint('No se pudo registrar el celular para el push: $e');
    }
  }

  Future<void> _registrar(String fid) async {
    _fid = fid;
    try {
      await _service.registrarCelular(fid);
    } catch (e) {
      debugPrint('No se pudo guardar el celular para el push: $e');
    }
  }

  /// Antes de cerrar sesión (con la sesión todavía válida): este celular deja de recibir los avisos de esa cuenta.
  Future<void> alSalir() async {
    final fid = _fid;
    _fid = null;
    // Deja de recibir FIDs en el acto; no hace falta esperar al cancel (en un stream broadcast no espera nada)
    _registros?.cancel();
    _registros = null;
    if (fid == null) return;
    try {
      await _service.quitarCelular(fid);
    } catch (e) {
      debugPrint('No se pudo quitar el celular del push: $e');
    }
    try {
      await _mensajeria.desregistrar();
    } catch (e) {
      debugPrint('No se pudo dar de baja el push: $e');
    }
  }

  void dispose() {
    _registros?.cancel();
    for (final s in _avisos) {
      s.cancel();
    }
  }
}
