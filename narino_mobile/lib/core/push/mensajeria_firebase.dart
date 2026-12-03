import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'aviso_push.dart';
import 'mensajeria.dart';

/// [Mensajeria] con Firebase Cloud Messaging. La configuración sale de `android/app/google-services.json`; sin ese
/// archivo (p. ej. en el CI) Firebase no arranca y el push queda apagado.
///
/// El celular se identifica con su Firebase Installation ID (FID), no con el token de antes (obsoleto en
/// firebase_messaging 17). En Android hay que activarlo en el manifiesto: `firebase_messaging_installation_id_enabled`.
class MensajeriaFirebase implements Mensajeria {
  MensajeriaFirebase({
    Future<void> Function()? iniciarFirebase,
    FirebaseMessaging Function()? mensajeria,
    Stream<RemoteMessage>? enPantalla,
    Stream<RemoteMessage>? tocados,
  })  : _iniciarFirebase = iniciarFirebase ?? (() => Firebase.initializeApp()),
        _mensajeria = mensajeria ?? (() => FirebaseMessaging.instance),
        _enPantalla = enPantalla,
        _tocados = tocados;

  final Future<void> Function() _iniciarFirebase;
  final FirebaseMessaging Function() _mensajeria;
  final Stream<RemoteMessage>? _enPantalla;
  final Stream<RemoteMessage>? _tocados;
  Future<bool>? _iniciado;

  FirebaseMessaging get _fm => _mensajeria();

  static AvisoPush _aviso(RemoteMessage m) =>
      AvisoPush(titulo: m.notification?.title, texto: m.notification?.body, datos: m.data);

  @override
  Future<bool> iniciar() => _iniciado ??= () async {
        try {
          await _iniciarFirebase();
          return true;
        } catch (e) {
          debugPrint('Push apagado: Firebase no arrancó ($e)');
          return false;
        }
      }();

  @override
  Future<bool> pedirPermiso() async {
    final ajustes = await _fm.requestPermission();
    return ajustes.authorizationStatus == AuthorizationStatus.authorized ||
        ajustes.authorizationStatus == AuthorizationStatus.provisional;
  }

  @override
  Future<void> registrar() => _fm.register();

  @override
  Future<void> desregistrar() => _fm.unregister();

  @override
  Stream<String> get registros => _fm.onRegistered;

  @override
  Stream<AvisoPush> get avisosEnPantalla => (_enPantalla ?? FirebaseMessaging.onMessage).map(_aviso);

  @override
  Stream<AvisoPush> get avisosTocados => (_tocados ?? FirebaseMessaging.onMessageOpenedApp).map(_aviso);

  @override
  Future<AvisoPush?> avisoQueAbrioLaApp() async {
    final m = await _fm.getInitialMessage();
    return m == null ? null : _aviso(m);
  }
}
