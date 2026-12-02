import 'aviso_push.dart';

/// Las notificaciones push del celular. Va detrás de esta interfaz para poder probar la app sin Firebase.
abstract class Mensajeria {
  /// Prepara el servicio. `false` si la app no tiene Firebase configurado: el push queda apagado.
  Future<bool> iniciar();

  /// Pide permiso para mostrar notificaciones (Android 13 o más reciente lo pide la primera vez).
  Future<bool> pedirPermiso();

  /// Registra este celular en Firebase Cloud Messaging. Su identificador llega después por [registros].
  Future<void> registrar();

  /// Lo da de baja: deja de recibir push.
  Future<void> desregistrar();

  /// El Firebase Installation ID (FID) de este celular, cada vez que Firebase lo registra o lo renueva.
  Stream<String> get registros;

  /// Avisos que llegan con la app abierta (Android no los muestra en la barra).
  Stream<AvisoPush> get avisosEnPantalla;

  /// Notificaciones que la persona tocó con la app en segundo plano.
  Stream<AvisoPush> get avisosTocados;

  /// La notificación que abrió la app estando cerrada, si fue así.
  Future<AvisoPush?> avisoQueAbrioLaApp();
}
