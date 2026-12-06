import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/features/pilot/presentation/providers/pilot_controller.dart';

import '../../support/pilot_falso.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PilotServiceFalso servicio;
  late PilotController control;
  late DateTime ahora;

  PilotController crear() => PilotController(servicio, intervalo: const Duration(seconds: 5), reloj: () => ahora);

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    servicio = PilotServiceFalso();
    ahora = DateTime(2026, 12, 2, 10);
    control = crear();
  });

  tearDown(() {
    if (control.mounted) control.dispose();
  });

  Future<String?> guardado() => const FlutterSecureStorage().read(key: PilotController.clave);

  group('entrar', () {
    test('con el código lo guarda en mayúsculas y muestra la prueba', () async {
      expect(await control.unirse(' abc234 '), isTrue);
      expect(servicio.llamadas, ['ver ABC234']);
      expect(await guardado(), 'ABC234');
      expect(control.state.activo, isTrue);
      expect(control.state.recibida, ahora);
      expect(servicio.escuchando, 1);
    });

    test('un código que no sirve muestra el mensaje del backend', () async {
      servicio.falla = errorPiloto(404, 'El código de la prueba no es válido o ya venció.');
      expect(await control.unirse('ZZZZZZ'), isFalse);
      expect(control.state.error, 'El código de la prueba no es válido o ya venció.');
      expect(control.state.activo, isFalse);
      expect(await guardado(), isNull);
    });

    test('sin red lo dice sin inventar un motivo', () async {
      servicio.falla = errorPiloto(500);
      await control.unirse('ABC234');
      expect(control.state.error, PilotController.sinConexion);
    });
  });

  group('con el QR o el enlace', () {
    test('canjea el token, guarda el código de ingreso y muestra la prueba', () async {
      final futuro = control.canjear('tok-123');
      expect(control.state.ocupado, isTrue);
      expect(await futuro, isTrue);
      expect(servicio.llamadas, ['canjear tok-123']);
      expect(await guardado(), 'ABC234');
      expect(control.state.activo, isTrue);
    });

    test('un enlace usado o vencido muestra el motivo y no entra', () async {
      servicio.falla = errorPiloto(404, 'Este enlace ya se usó o venció.');
      expect(await control.canjear('tok-123'), isFalse);
      expect(control.state.error, 'Este enlace ya se usó o venció.');
      expect(control.state.activo, isFalse);
      expect(await guardado(), isNull);
    });

    test('6-dic: abrir otra vez el enlace con la prueba ya en curso sigue en ella', () async {
      await control.unirse('ABC234');
      servicio.fallaCanjear = errorPiloto(404, 'Este enlace ya se usó o venció.');
      expect(await control.canjear('tok-123'), isTrue);
      expect(servicio.llamadas.skip(1), ['canjear tok-123', 'ver ABC234']);
      expect(control.state.activo, isTrue);
      expect(control.state.error, isNull);
    });

    test('6-dic: tras cerrar la app, el código guardado también vale', () async {
      FlutterSecureStorage.setMockInitialValues({PilotController.clave: 'ABC234'});
      servicio.fallaCanjear = errorPiloto(404, 'Este enlace ya se usó o venció.');
      expect(await control.canjear('tok-123'), isTrue);
      expect(control.state.codigo, 'ABC234');
    });

    test('si la prueba guardada ya no existe, muestra el motivo del enlace', () async {
      FlutterSecureStorage.setMockInitialValues({PilotController.clave: 'ABC234'});
      servicio.falla = errorPiloto(404, 'La sesión no existe.');
      servicio.fallaCanjear = errorPiloto(404, 'Este enlace ya se usó o venció.');
      expect(await control.canjear('tok-123'), isFalse);
      expect(control.state.error, 'Este enlace ya se usó o venció.');
      expect(control.state.activo, isFalse);
    });
  });

  group('el consentimiento y el cuestionario', () {
    setUp(() async {
      servicio.siguiente = sesionPilotoJson(consentida: false);
      await control.unirse('ABC234');
    });

    test('firmar manda los datos y deja la sesión firmada', () async {
      servicio.siguiente = sesionPilotoJson();
      expect(await control.firmar({'nombre': 'Ana'}), isEmpty);
      expect(servicio.llamadas.last, 'consent ABC234');
      expect(servicio.enviado, {'nombre': 'Ana'});
      expect(control.state.sesion!.consentida, isTrue);
    });

    test('responder va a su paso', () async {
      servicio.siguiente = sesionPilotoJson(respondida: true);
      expect(await control.responder({'municipio': 'Pasto'}), isEmpty);
      expect(servicio.llamadas.last, 'answers ABC234');
      expect(control.state.sesion!.respondida, isTrue);
    });

    test('un 400 da el primer error de cada campo y la sesión no cambia', () async {
      servicio.falla = errorPiloto(400, null, {
        'nombre': ['Escriba su nombre.', 'Otro.'],
        'firma': 'Falta la firma.',
        'vacio': [],
      });
      expect(await control.firmar({}), {'nombre': 'Escriba su nombre.', 'firma': 'Falta la firma.'});
      expect(control.state.sesion!.consentida, isFalse);
    });

    test('el motivo de un 409 va como error general', () async {
      servicio.falla = errorPiloto(409, 'El consentimiento ya está firmado.');
      expect(await control.firmar({}), {'general': 'El consentimiento ya está firmado.'});
    });

    test('una respuesta que llega con el control ya desechado no se aplica ni falla', () async {
      final puerta = Completer<void>();
      servicio.puerta = puerta.future;
      final pendiente = control.firmar({});
      control.dispose();
      puerta.complete();
      expect(await pendiente, isEmpty);
    });

    test('sin respuesta del servidor dice que no hay conexión', () async {
      servicio.falla = sinConexionPiloto();
      expect(await control.responder({}), {'general': PilotController.sinConexion});
      servicio.falla = errorPiloto(502, null, 'Bad gateway');
      expect(await control.responder({}), {'general': PilotController.sinConexion});
    });
  });

  group('al abrir la app', () {
    test('sin código guardado no hace nada', () async {
      await control.cargar();
      expect(servicio.llamadas, isEmpty);
    });

    test('sigue la prueba que estaba en curso', () async {
      FlutterSecureStorage.setMockInitialValues({PilotController.clave: 'ABC234'});
      await control.cargar();
      expect(servicio.llamadas, ['ver ABC234']);
      expect(control.state.activo, isTrue);
    });

    test('si el código venció sale del modo piloto', () async {
      FlutterSecureStorage.setMockInitialValues({PilotController.clave: 'ABC234'});
      servicio.falla = errorPiloto(404, 'vencido');
      await control.cargar();
      expect(await guardado(), isNull);
      expect(control.state.activo, isFalse);
    });

    test('sin red conserva el código para más tarde', () async {
      FlutterSecureStorage.setMockInitialValues({PilotController.clave: 'ABC234'});
      servicio.falla = errorPiloto(503);
      await control.cargar();
      expect(await guardado(), 'ABC234');
    });
  });

  group('acciones', () {
    setUp(() async => control.unirse('ABC234'));

    test('empezar, pedir ayuda y no pude van a su acción', () async {
      await control.empezar();
      await control.pedirAyuda();
      await control.noPude();
      expect(servicio.llamadas.skip(1), ['start ABC234', 'help ABC234', 'give-up ABC234']);
    });

    test('un rechazo de la API es un error solo con una tarea en curso', () async {
      servicio.alRechazo!();
      expect(servicio.llamadas.length, 1);
      servicio.siguiente = sesionPilotoJson(estados: {'T1': 'en_curso'});
      await control.empezar();
      servicio.alRechazo!();
      await pumpEventQueue();
      expect(servicio.llamadas.last, 'error ABC234');
    });

    test('la búsqueda de músicos solo cuenta con la T4 en curso', () async {
      servicio.siguiente = sesionPilotoJson(estados: {'T1': 'en_curso'});
      await control.empezar();
      control.marcarBusqueda();
      expect(servicio.llamadas.last, 'start ABC234');

      servicio.siguiente = sesionPilotoJson(actual: 'T4', estados: {'T1': 'terminada'});
      await control.empezar();
      control.marcarBusqueda();
      expect(servicio.llamadas.last, 'start ABC234');

      servicio.siguiente = sesionPilotoJson(actual: 'T4', estados: {'T1': 'terminada', 'T4': 'en_curso'});
      await control.empezar();
      control.marcarBusqueda();
      await pumpEventQueue();
      expect(servicio.llamadas.last, 'search ABC234');
    });

    test('6-dic: cada inicio de sesión enlaza la prueba, aunque ya estuviera enlazada a la cuenta de antes', () async {
      await control.enlazar();
      expect(servicio.llamadas.last, 'link ABC234');
      // Otra cuenta entra después (la participante crea la suya): el backend pasa la prueba a ella
      servicio.siguiente = sesionPilotoJson(enlazada: true);
      await control.enlazar();
      expect(servicio.llamadas.where((l) => l.startsWith('link')).length, 2);
      expect(control.state.error, isNull);
    });

    test('un error de una acción se muestra y la prueba sigue a la vista', () async {
      servicio.falla = errorPiloto(409, 'Esta prueba ya está enlazada a otra cuenta.');
      await control.enlazar();
      expect(control.state.error, 'Esta prueba ya está enlazada a otra cuenta.');
      expect(control.state.activo, isTrue);
      await control.pedirAyuda();
      expect(control.state.activo, isTrue);
    });

    test('dos toques seguidos a un botón mandan una sola acción', () async {
      final puerta = Completer<void>();
      servicio.puerta = puerta.future;
      final primera = control.pedirAyuda();
      expect(control.state.ocupado, isTrue);
      await control.pedirAyuda();
      await control.empezar();
      puerta.complete();
      await primera;
      expect(servicio.llamadas.skip(1), ['help ABC234']);
      expect(control.state.ocupado, isFalse);
      // Con la respuesta ya recibida el botón vuelve a servir
      servicio.puerta = null;
      await control.pedirAyuda();
      expect(servicio.llamadas.skip(1), ['help ABC234', 'help ABC234']);
    });

    test('un botón que falla también lo libera', () async {
      servicio.falla = errorPiloto(409, 'Ya empezaste esta tarea.');
      await control.empezar();
      expect(control.state.ocupado, isFalse);
      servicio.falla = null;
      await control.empezar();
      expect(servicio.llamadas.skip(1), ['start ABC234', 'start ABC234']);
    });

    test('lo que responde el servidor después de salir no vuelve a meter al celular en la prueba', () async {
      final puerta = Completer<void>();
      servicio.puerta = puerta.future;
      final accion = control.pedirAyuda();
      final enlace = control.enlazar();
      servicio.siguiente = sesionPilotoJson(actual: 'T4', estados: {'T1': 'terminada', 'T4': 'en_curso'});
      await control.salir();
      puerta.complete();
      await accion;
      await enlace;
      expect(control.state.activo, isFalse);
      expect(control.state.codigo, isNull);

      // Igual con un error: no se muestra fuera de la prueba
      await control.unirse('ABC234');
      final otra = Completer<void>();
      servicio
        ..puerta = otra.future
        ..falla = errorPiloto(409, 'No hay una tarea en curso.');
      final fallida = control.pedirAyuda();
      final enlaceFallido = control.enlazar();
      await control.salir();
      otra.complete();
      await fallida;
      await enlaceFallido;
      expect(control.state.error, isNull);
      expect(control.state.activo, isFalse);
    });

    test('salir borra el código y deja de escuchar los rechazos', () async {
      await control.salir();
      expect(await guardado(), isNull);
      expect(control.state.activo, isFalse);
      expect(servicio.escuchando, 0);
    });
  });

  test('sin prueba activa las acciones no llaman al backend', () async {
    await control.empezar();
    await control.enlazar();
    control.reportarError();
    control.marcarBusqueda();
    expect(servicio.llamadas, isEmpty);
  });

  test('con una tarea en curso comprueba cada 5 s y para al terminarla', () {
    fakeAsync((async) {
      servicio.siguiente = sesionPilotoJson(estados: {'T1': 'en_curso'});
      control.unirse('ABC234');
      async.flushMicrotasks();
      async.elapse(const Duration(seconds: 10));
      expect(servicio.llamadas, ['ver ABC234', 'ver ABC234', 'ver ABC234']);

      // Sin red un momento: sigue intentando
      servicio.falla = errorPiloto(503);
      async.elapse(const Duration(seconds: 5));
      expect(control.state.activo, isTrue);

      servicio
        ..falla = null
        ..siguiente = sesionPilotoJson(actual: 'T4', estados: {'T1': 'terminada'});
      async.elapse(const Duration(seconds: 5));
      final llamadas = servicio.llamadas.length;
      async.elapse(const Duration(seconds: 30));
      expect(servicio.llamadas.length, llamadas);
    });
  });

  test('un enlace que falla sin conexión se reintenta en la siguiente comprobación; uno rechazado, no', () {
    fakeAsync((async) {
      servicio.siguiente = sesionPilotoJson(estados: {'T1': 'en_curso'});
      control.unirse('ABC234');
      async.flushMicrotasks();
      servicio.falla = sinConexionPiloto();
      control.enlazar();
      async.flushMicrotasks();
      expect(control.state.error, PilotController.sinConexion);

      // La siguiente comprobación vuelve a enlazar, y ya con red pasa a la siguiente tarea
      servicio
        ..falla = null
        ..siguiente = sesionPilotoJson(enlazada: true, actual: 'T4', estados: {'T1': 'terminada'});
      async.elapse(const Duration(seconds: 5));
      expect(servicio.llamadas.last, 'link ABC234');
      expect(control.state.sesion!.tareaActual!.id, 'T4');
      expect(control.state.error, isNull);

      // Si el backend lo rechaza (la prueba ya es de otra cuenta), no insiste
      servicio.siguiente = sesionPilotoJson(estados: {'T1': 'en_curso'});
      control.unirse('ABC234');
      async.flushMicrotasks();
      servicio.falla = errorPiloto(409, 'Esta prueba ya está enlazada a otra cuenta.');
      control.enlazar();
      async.flushMicrotasks();
      servicio.falla = null;
      final enlaces = servicio.llamadas.where((l) => l.startsWith('link')).length;
      async.elapse(const Duration(seconds: 15));
      expect(servicio.llamadas.where((l) => l.startsWith('link')).length, enlaces);
    });
  });

  test('una comprobación que vuelve después de salir no reabre la prueba', () {
    fakeAsync((async) {
      servicio.siguiente = sesionPilotoJson(estados: {'T1': 'en_curso'});
      control.unirse('ABC234');
      async.flushMicrotasks();
      final puerta = Completer<void>();
      servicio.puerta = puerta.future;
      async.elapse(const Duration(seconds: 5));
      control.salir();
      async.flushMicrotasks();
      puerta.complete();
      async.flushMicrotasks();
      expect(control.state.activo, isFalse);
    });
  });

  test('al desecharlo deja de comprobar', () {
    fakeAsync((async) {
      servicio.siguiente = sesionPilotoJson(estados: {'T1': 'en_curso'});
      control.unirse('ABC234');
      async.flushMicrotasks();
      control.dispose();
      async.elapse(const Duration(seconds: 30));
      expect(servicio.llamadas, ['ver ABC234']);
      expect(servicio.escuchando, 0);
    });
  });

  test('una respuesta que llega con el control ya desechado no se aplica', () async {
    final pendiente = control.unirse('ABC234');
    control.dispose();
    await pendiente;
    expect(servicio.escuchando, 0);
  });

  test('si el almacenamiento seguro falla, el celular no está en una prueba', () async {
    final roto = PilotController(servicio, almacen: _AlmacenRoto());
    await roto.cargar();
    expect(servicio.llamadas, isEmpty);
    roto.dispose();
  });

  test('con un enlace usado y el almacenamiento seguro dañado, muestra el motivo del enlace', () async {
    final roto = PilotController(servicio, almacen: _AlmacenRoto());
    servicio.fallaCanjear = errorPiloto(404, 'Este enlace ya se usó o venció.');
    expect(await roto.canjear('tok-123'), isFalse);
    expect(roto.state.error, 'Este enlace ya se usó o venció.');
    expect(servicio.llamadas, ['canjear tok-123']);
    roto.dispose();
  });
}

class _AlmacenRoto extends FlutterSecureStorage {
  @override
  Future<String?> read({
    required String key,
    AppleOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    AppleOptions? mOptions,
    WindowsOptions? wOptions,
  }) =>
      Future.error(Exception('keystore dañado'));
}
