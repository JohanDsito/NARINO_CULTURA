import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/core/push/aviso_push.dart';
import 'package:narino_cultura/features/notifications/data/notifications_service.dart';
import 'package:narino_cultura/features/notifications/presentation/providers/push_controller.dart';

import '../../../../support/mensajeria_falsa.dart';

class _MockService extends Mock implements NotificationsService {}

void main() {
  late MensajeriaFalsa mensajeria;
  late _MockService service;
  late PushController push;
  late List<String> tocados;
  late List<String> enPantalla;

  setUp(() {
    mensajeria = MensajeriaFalsa();
    service = _MockService();
    when(() => service.registrarCelular(any())).thenAnswer((_) async {});
    when(() => service.quitarCelular(any())).thenAnswer((_) async {});
    push = PushController(mensajeria, service);
    tocados = [];
    enPantalla = [];
  });

  tearDown(() async {
    push.dispose();
    await mensajeria.cerrar();
  });

  Future<void> escuchar() =>
      push.escuchar(alTocar: (a) => tocados.add(a.titulo!), enPantalla: (a) => enPantalla.add(a.titulo!));

  Future<void> llega(String fid) async {
    mensajeria.fids.add(fid);
    await pumpEventQueue();
  }

  group('escuchar', () {
    test('entrega los avisos tocados y los que llegan con la app abierta', () async {
      await escuchar();

      mensajeria.tocados.add(const AvisoPush(titulo: 'tocado'));
      mensajeria.enPantalla.add(const AvisoPush(titulo: 'en pantalla'));
      await pumpEventQueue();

      expect(tocados, ['tocado']);
      expect(enPantalla, ['en pantalla']);
    });

    test('el aviso que abrió la app cerrada se entrega como tocado', () async {
      mensajeria.inicial = const AvisoPush(titulo: 'abrió la app');

      await escuchar();

      expect(tocados, ['abrió la app']);
    });

    test('escuchar dos veces no entrega dos veces el mismo aviso', () async {
      await escuchar();
      await escuchar();

      mensajeria.tocados.add(const AvisoPush(titulo: 'uno'));
      await pumpEventQueue();

      expect(tocados, ['uno']);
    });

    test('si Firebase no arranca no escucha nada', () async {
      mensajeria
        ..arranca = false
        ..inicial = const AvisoPush(titulo: 'abrió la app');

      await escuchar();
      mensajeria.tocados.add(const AvisoPush(titulo: 'tocado'));
      await pumpEventQueue();

      expect(tocados, isEmpty);
    });

    test('al desechar deja de entregar avisos', () async {
      await escuchar();

      push.dispose();
      mensajeria.tocados.add(const AvisoPush(titulo: 'tocado'));
      await pumpEventQueue();

      expect(tocados, isEmpty);
    });
  });

  group('alEntrar', () {
    test('pide permiso, registra el celular y manda cada FID al backend', () async {
      await push.alEntrar();
      await llega('fid-1');
      // Firebase renueva el FID: el nuevo también se guarda
      await llega('fid-2');

      expect(mensajeria.registrados, 1);
      verify(() => service.registrarCelular('fid-1')).called(1);
      verify(() => service.registrarCelular('fid-2')).called(1);
    });

    test('entrar otra vez no duplica el registro de cada FID', () async {
      await push.alEntrar();
      await push.alEntrar();
      await llega('fid-1');

      expect(mensajeria.registrados, 2);
      verify(() => service.registrarCelular('fid-1')).called(1);
    });

    test('sin permiso no registra el celular', () async {
      mensajeria.permiso = false;

      await push.alEntrar();
      await llega('fid-1');

      expect(mensajeria.registrados, 0);
      verifyNever(() => service.registrarCelular(any()));
    });

    test('si Firebase no arranca no pide permiso', () async {
      mensajeria.arranca = false;

      await push.alEntrar();

      expect(mensajeria.permisosPedidos, 0);
    });

    test('un fallo de Firebase o del backend no frena el inicio de sesión', () async {
      mensajeria.falla = Exception('sin Google Play');
      await expectLater(push.alEntrar(), completes);

      when(() => service.registrarCelular(any())).thenThrow(Exception('sin red'));
      await llega('fid-1');

      verify(() => service.registrarCelular('fid-1')).called(1);
    });
  });

  group('alSalir', () {
    test('quita el celular en el backend y lo da de baja en Firebase', () async {
      await push.alEntrar();
      await llega('fid-1');

      await push.alSalir();
      // Lo que Firebase entregue después ya no es de esta cuenta
      await llega('fid-2');

      verify(() => service.quitarCelular('fid-1')).called(1);
      expect(mensajeria.desregistrados, 1);
      verifyNever(() => service.registrarCelular('fid-2'));
    });

    test('sin celular registrado no hace nada', () async {
      await push.alSalir();

      verifyNever(() => service.quitarCelular(any()));
      expect(mensajeria.desregistrados, 0);
    });

    test('si el backend falla igual da de baja el celular, y un fallo de Firebase no frena la salida', () async {
      await push.alEntrar();
      await llega('fid-1');
      when(() => service.quitarCelular(any())).thenThrow(Exception('sesión vencida'));

      await push.alSalir();
      expect(mensajeria.desregistrados, 1);

      await push.alEntrar();
      await llega('fid-2');
      mensajeria.falla = Exception('sin Google Play');
      await expectLater(push.alSalir(), completes);
      verify(() => service.quitarCelular('fid-2')).called(1);
    });
  });
}
