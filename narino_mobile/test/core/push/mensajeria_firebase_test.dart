import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/core/push/aviso_push.dart';
import 'package:narino_cultura/core/push/mensajeria_firebase.dart';

class _MockMessaging extends Mock implements FirebaseMessaging {}

NotificationSettings _ajustes(AuthorizationStatus estado) => NotificationSettings(
      alert: AppleNotificationSetting.notSupported,
      announcement: AppleNotificationSetting.notSupported,
      authorizationStatus: estado,
      badge: AppleNotificationSetting.notSupported,
      carPlay: AppleNotificationSetting.notSupported,
      lockScreen: AppleNotificationSetting.notSupported,
      notificationCenter: AppleNotificationSetting.notSupported,
      showPreviews: AppleShowPreviewSetting.notSupported,
      timeSensitive: AppleNotificationSetting.notSupported,
      criticalAlert: AppleNotificationSetting.notSupported,
      sound: AppleNotificationSetting.notSupported,
      providesAppNotificationSettings: AppleNotificationSetting.notSupported,
    );

const _pago = RemoteMessage(
  notification: RemoteNotification(title: 'Te pagamos una venta', body: 'Te transferimos \$90.000.'),
  data: {'url': '/dashboard/payouts', 'notification_id': 'n1'},
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _MockMessaging fm;
  late StreamController<RemoteMessage> enPantalla;
  late StreamController<RemoteMessage> tocados;
  late MensajeriaFirebase mensajeria;

  setUp(() {
    fm = _MockMessaging();
    enPantalla = StreamController<RemoteMessage>.broadcast();
    tocados = StreamController<RemoteMessage>.broadcast();
    mensajeria = MensajeriaFirebase(
      iniciarFirebase: () async {},
      mensajeria: () => fm,
      enPantalla: enPantalla.stream,
      tocados: tocados.stream,
    );
  });

  tearDown(() async {
    await enPantalla.close();
    await tocados.close();
  });

  void esUnPago(AvisoPush aviso) {
    expect(aviso.titulo, 'Te pagamos una venta');
    expect(aviso.texto, 'Te transferimos \$90.000.');
    expect(aviso.datos, {'url': '/dashboard/payouts', 'notification_id': 'n1'});
  }

  group('iniciar', () {
    test('arranca Firebase una sola vez', () async {
      var veces = 0;
      final m = MensajeriaFirebase(iniciarFirebase: () async => veces++, mensajeria: () => fm);

      expect(await m.iniciar(), isTrue);
      expect(await m.iniciar(), isTrue);
      expect(veces, 1);
    });

    test('sin la configuración de Firebase el push queda apagado', () async {
      final m = MensajeriaFirebase(iniciarFirebase: () => Future.error(Exception('sin google-services.json')));

      expect(await m.iniciar(), isFalse);
    });

    test('por defecto usa Firebase, que en las pruebas no tiene configuración', () async {
      final m = MensajeriaFirebase();

      expect(await m.iniciar(), isFalse);
      // Sin Firebase no hay instancia de mensajería: PushController atrapa el error
      expect(m.registrar, throwsA(isA<FirebaseException>()));
      expect(m.avisosEnPantalla, isA<Stream<AvisoPush>>());
      expect(m.avisosTocados, isA<Stream<AvisoPush>>());
    });
  });

  group('pedirPermiso', () {
    for (final (estado, da) in [
      (AuthorizationStatus.authorized, true),
      (AuthorizationStatus.provisional, true),
      (AuthorizationStatus.denied, false),
      (AuthorizationStatus.notDetermined, false),
    ]) {
      test('${estado.name}: ${da ? 'puede' : 'no puede'} recibir avisos', () async {
        when(() => fm.requestPermission()).thenAnswer((_) async => _ajustes(estado));

        expect(await mensajeria.pedirPermiso(), da);
      });
    }
  });

  test('registra, da de baja y entrega cada FID nuevo', () async {
    when(() => fm.register()).thenAnswer((_) async {});
    when(() => fm.unregister()).thenAnswer((_) async {});
    when(() => fm.onRegistered).thenAnswer((_) => Stream.value('fid-1'));

    await mensajeria.registrar();
    await mensajeria.desregistrar();

    verify(() => fm.register()).called(1);
    verify(() => fm.unregister()).called(1);
    expect(await mensajeria.registros.toList(), ['fid-1']);
  });

  test('convierte los mensajes de Firebase en avisos', () async {
    final enPantallaFut = mensajeria.avisosEnPantalla.first;
    final tocadosFut = mensajeria.avisosTocados.first;
    enPantalla.add(_pago);
    tocados.add(_pago);

    esUnPago(await enPantallaFut);
    esUnPago(await tocadosFut);
  });

  test('un mensaje sin notificación da un aviso sin título ni texto', () async {
    final fut = mensajeria.avisosEnPantalla.first;
    enPantalla.add(const RemoteMessage(data: {'type': 'X'}));

    final aviso = await fut;
    expect(aviso.titulo, isNull);
    expect(aviso.texto, isNull);
  });

  test('entrega el aviso que abrió la app, o ninguno', () async {
    when(() => fm.getInitialMessage()).thenAnswer((_) async => _pago);
    esUnPago((await mensajeria.avisoQueAbrioLaApp())!);

    when(() => fm.getInitialMessage()).thenAnswer((_) async => null);
    expect(await mensajeria.avisoQueAbrioLaApp(), isNull);
  });
}
