// Las pantallas se construyen sin `const` a propósito: así la línea del constructor queda ejecutada (cobertura).
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/providers/leer_bytes_provider.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/zoom_gallery.dart';
import 'package:narino_cultura/features/shipping/domain/reclamo_model.dart';
import 'package:narino_cultura/features/shipping/presentation/widgets/envio_del_vendedor.dart';
import 'package:narino_cultura/features/shipping/presentation/widgets/reclamos/reclamo_del_vendedor.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';

import '../../support/firmas_archivo.dart';
import '../../support/profile_fake_image_picker.dart';
import '../marketplace/support/mkt_install_fake_url_launcher.dart';
import 'envio_del_vendedor_test.dart' show venta;
import 'reclamos_data_test.dart' show reclamoJson;
import 'support/repo_falso.dart';

void main() {
  late RepoFalso repo;
  late List<String> abiertas;
  late int cambios;
  setUp(() {
    repo = RepoFalso();
    abiertas = installMktFakeUrlLauncher();
    cambios = 0;
  });

  Future<dynamic> ver(WidgetTester tester, Map<String, dynamic> reclamo) => montar(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: EnvioDelVendedor(
              key: UniqueKey(),
              venta: venta({'status': 'EN_RECLAMO', 'claim': reclamoJson(reclamo)}),
              onCambio: () => cambios++,
            ),
          ),
        ),
        overrides: [
          ...conRepo(repo),
          leerBytesProvider.overrideWithValue((_) async => archivoCon(firmaPng)),
          archivoParaSubirProvider
              .overrideWithValue((f) async => MultipartFile.fromBytes(archivoCon(firmaPng), filename: f.name)),
        ],
      );

  Future<void> tocar(WidgetTester tester, String texto) async {
    await tester.ensureVisible(find.text(texto).last);
    await tester.tap(find.text(texto).last);
    await asentar(tester);
  }

  test('una venta con un reclamo abierto sigue en «Pedidos por entregar»', () {
    expect(venta({'status': 'EN_RECLAMO'}).porEntregar, isTrue);
    expect(venta({'status': 'CANCELADO'}).porEntregar, isFalse);
  });

  group('cancelar antes del despacho', () {
    testWidgets('pide confirmar; cancelada la confirmación no pasa nada; aceptada, avisa y recarga', (tester) async {
      await ver(tester, {'reason': 'CANCELAR', 'reason_display': 'Quiero cancelar el pedido', 'description': ''});
      expect(find.text('El comprador reportó: Quiero cancelar el pedido'), findsOneWidget);
      expect(find.textContaining('Pidió cancelar antes del despacho'), findsOneWidget);
      expect(find.text('Contar tu versión'), findsNothing, reason: 'en una cancelación no hay versión');
      await tocar(tester, 'Aceptar la cancelación');
      expect(find.text('¿Aceptas cancelar el pedido?'), findsOneWidget);
      await tocar(tester, 'Cancelar');
      expect(repo.reclamos, isEmpty);
      await tocar(tester, 'Aceptar la cancelación');
      await tocar(tester, 'Aceptar la cancelación');
      expect(repo.reclamos.single.$1, 'aceptar');
      expect(find.text('Cancelamos el pedido y le avisamos al comprador.'), findsOneWidget);
      expect(cambios, 1);
    });

    testWidgets('dos toques abren una sola confirmación; si falla, lo dice', (tester) async {
      repo.errorReclamo = 'Este reclamo ya se resolvió.';
      await ver(tester, {'reason': 'CANCELAR'});
      // Dos activaciones antes de redibujar (un toque doble lo frena el Navigator al abrir el diálogo; el teclado o la
      // accesibilidad no): una sola confirmación
      final aceptar = tester.widget<NcPrimaryButton>(find.widgetWithText(NcPrimaryButton, 'Aceptar la cancelación'));
      aceptar.onPressed!();
      aceptar.onPressed!();
      await asentar(tester);
      expect(find.byType(AlertDialog), findsOneWidget);
      await tocar(tester, 'Aceptar la cancelación');
      expect(find.text('Este reclamo ya se resolvió.'), findsOneWidget);
      expect(cambios, 0);
    });

    testWidgets('salir con la confirmación abierta o mientras se acepta no rompe nada', (tester) async {
      var router = await ver(tester, {'reason': 'CANCELAR'});
      await tocar(tester, 'Aceptar la cancelación');
      router.go('/');
      await asentar(tester);
      expect(tester.takeException(), isNull);

      repo.puerta = Completer<void>();
      router = await ver(tester, {'reason': 'CANCELAR'});
      await tocar(tester, 'Aceptar la cancelación');
      await tocar(tester, 'Aceptar la cancelación');
      router.pop();
      await asentar(tester);
      repo.puerta!.complete();
      await asentar(tester);
      expect(repo.reclamos, hasLength(1));
      expect(cambios, 0);
      expect(tester.takeException(), isNull);
    });
  });

  group('retracto', () {
    testWidgets('sin dirección: la pide, la manda una vez y recarga', (tester) async {
      repo.puerta = Completer<void>();
      await ver(tester, {'reason': 'RETRACTO', 'reason_display': 'Quiero devolverla', 'description': ''});
      expect(find.text('Ejerció el derecho de retracto: escribe a dónde te devuelve la obra.'), findsOneWidget);
      await tocar(tester, 'Dársela al comprador');
      expect(find.text('Escribe la dirección de devolución.'), findsOneWidget);
      await tester.enterText(find.widgetWithText(TextField, 'Dirección de devolución: a dónde te la devuelven'),
          ' Calle 10 # 5-20 ');
      await tester.tap(find.text('Dársela al comprador'));
      await tester.tap(find.text('Dársela al comprador'));
      repo.puerta!.complete();
      await asentar(tester);
      expect(repo.reclamos.single.$2, {'reclamo': 'c1', 'direccion': 'Calle 10 # 5-20'});
      expect(find.text('Le dimos la dirección al comprador.'), findsOneWidget);
      expect(find.text('Escribe la dirección de devolución.'), findsNothing);
      expect(cambios, 1);
    });

    testWidgets('si falla al dar la dirección lo dice; salir mientras se guarda no rompe nada', (tester) async {
      repo.errorReclamo = 'Esta devolución ya se resolvió.';
      var router = await ver(tester, {'reason': 'RETRACTO'});
      await tester.enterText(find.byType(TextField).first, 'Calle 10');
      await tocar(tester, 'Dársela al comprador');
      expect(find.text('Esta devolución ya se resolvió.'), findsOneWidget);

      repo
        ..errorReclamo = null
        ..puerta = Completer<void>();
      router = await ver(tester, {'reason': 'RETRACTO'});
      await tester.enterText(find.byType(TextField).first, 'Calle 10');
      await tocar(tester, 'Dársela al comprador');
      router.pop();
      await asentar(tester);
      repo.puerta!.complete();
      await asentar(tester);
      expect(cambios, 0);
      expect(tester.takeException(), isNull);
    });

    testWidgets('con dirección: «Recibí la devolución» con confirmación', (tester) async {
      await ver(tester, {'reason': 'RETRACTO', 'return_address': 'Carrera 27 # 19-40, Pasto'});
      expect(
          find.text('Ejerció el derecho de retracto: te devuelve la obra a Carrera 27 # 19-40, Pasto. Cuando la '
              'recibas, márcalo.'),
          findsOneWidget);
      await tocar(tester, 'Recibí la devolución');
      expect(find.text('¿Ya tienes la obra de vuelta?'), findsOneWidget);
      await tocar(tester, 'Recibí la devolución');
      expect(repo.reclamos.single.$1, 'devolucion');
      expect(find.text('Registramos la devolución.'), findsOneWidget);
    });
  });

  group('su versión', () {
    testWidgets('lo que reportó con sus fotos; la versión pide texto o foto y la manda con las fotos', (tester) async {
      installProfileFakeImagePicker(imagePath: fotoFalsa('empaque.png'));
      await ver(tester, {'photos': ['https://cdn.test/c1.jpg']});
      expect(find.text('El marco llegó partido'), findsOneWidget);
      expect(find.text('La administración lo revisa. Mientras tanto, tu pago de esta venta queda retenido.'),
          findsOneWidget);
      await tester.tap(miniatura('Fotos del comprador', 1));
      await asentar(tester);
      expect(tester.widget<ZoomGallery>(find.byType(ZoomGallery)).images, ['https://cdn.test/c1.jpg']);
      expect(abiertas, isEmpty, reason: 'se abre en la app, no en el navegador');
      Navigator.of(tester.element(find.byType(ZoomGallery))).pop();
      await asentar(tester);

      await tocar(tester, 'Contar tu versión');
      await tocar(tester, 'Enviar a la administración');
      expect(find.text('Escribe tu versión o adjunta una foto.'), findsOneWidget);
      for (var i = 0; i < 3; i++) {
        await tocar(tester, 'Agregar foto');
        await tocar(tester, 'Elegir de la galería');
      }
      expect(find.text('Agregar foto'), findsNothing, reason: 'hasta 3');
      await tester.enterText(find.widgetWithText(TextField, 'Tu versión'), ' La empaqué en doble caja ');
      await tocar(tester, 'Enviar a la administración');
      expect(repo.reclamos.single.$2, {
        'reclamo': 'c1',
        'respuesta': 'La empaqué en doble caja',
        'fotos': ['empaque.png', 'empaque.png', 'empaque.png'],
      });
      expect(find.text('Le pasamos tu versión a la administración.'), findsOneWidget);
      expect(find.text('Contar tu versión'), findsOneWidget, reason: 'el formulario se cierra');
      expect(cambios, 1);
    });

    testWidgets('en un teléfono angosto, la ayuda de «Tu versión» se lee completa', (tester) async {
      await ver(tester, const {});
      tester.view.physicalSize = const Size(320 * 3, 1800 * 3);
      await asentar(tester);
      await tocar(tester, 'Contar tu versión');
      final ayuda = tester.renderObject<RenderParagraph>(find.textContaining('Por ejemplo, la guía de entrega'));
      expect(ayuda.didExceedMaxLines, isFalse);
    });

    testWidgets('ya contada: se ve con sus fotos; al cambiarla avisa que las nuevas reemplazan', (tester) async {
      await ver(tester, {
        'artist_response': 'Va en camino',
        'artist_photos': ['https://cdn.test/a.jpg'],
        'artist_responded_at': '2026-12-08T10:00:00Z',
      });
      expect(find.text('Tu versión: Va en camino'), findsOneWidget);
      expect(find.text('Tus fotos:'), findsOneWidget);
      expect(find.text('Si adjuntas fotos nuevas, reemplazan a estas.'), findsNothing);
      await tocar(tester, 'Cambiar tu versión');
      expect(find.text('Va en camino'), findsOneWidget);
      expect(find.text('Si adjuntas fotos nuevas, reemplazan a estas.'), findsOneWidget);
      await tocar(tester, 'Cancelar');
      expect(find.text('Cambiar tu versión'), findsOneWidget);
    });

    testWidgets('solo con fotos dice «Tu versión» sin texto', (tester) async {
      await ver(tester, {'artist_response': '', 'artist_responded_at': '2026-12-08T10:00:00Z'});
      expect(find.text('Tu versión'), findsOneWidget);
      await tocar(tester, 'Cambiar tu versión');
      expect(find.text('Si adjuntas fotos nuevas, reemplazan a estas.'), findsNothing);
    });

    testWidgets('si falla lo dice; dos toques mandan una vez; salir mientras se manda no rompe nada',
        (tester) async {
      repo
        ..errorReclamo = 'Este reclamo ya se resolvió.'
        ..puerta = Completer<void>();
      var router = await ver(tester, const {});
      await tocar(tester, 'Contar tu versión');
      await tester.enterText(find.byType(TextField), 'Va en camino');
      await tester.ensureVisible(find.text('Enviar a la administración'));
      await tester.tap(find.text('Enviar a la administración'));
      await tester.tap(find.text('Enviar a la administración'));
      repo.puerta!.complete();
      await asentar(tester);
      expect(find.text('Este reclamo ya se resolvió.'), findsOneWidget);
      expect(find.text('Enviar a la administración'), findsOneWidget);
      expect(repo.reclamos, isEmpty);

      repo
        ..errorReclamo = null
        ..puerta = Completer<void>();
      router = await ver(tester, const {});
      await tocar(tester, 'Contar tu versión');
      await tester.enterText(find.byType(TextField), 'Va en camino');
      await tocar(tester, 'Enviar a la administración');
      router.pop();
      await asentar(tester);
      repo.puerta!.complete();
      await asentar(tester);
      expect(repo.reclamos, hasLength(1));
      expect(cambios, 0);
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('cerrado: en qué quedó, con la razón', (tester) async {
    await ver(tester, {'status': 'RECHAZADO', 'status_display': 'A favor del artista', 'decision_note': 'Bien embalada.'});
    expect(find.text('La administración lo resolvió a tu favor: tu pago de esta venta sigue su curso.'), findsOneWidget);
    expect(find.text('Razón: Bien embalada.'), findsOneWidget);
    expect(find.text('Contar tu versión'), findsNothing);
  });

  test('en qué quedó, en cada caso', () {
    String en(Map<String, dynamic> c) => ReclamoDelVendedor.enQueVa(ReclamoModel.fromJson(reclamoJson(c)));
    expect(en({'status': 'POR_REEMBOLSAR', 'reason': 'CANCELAR'}),
        'Se canceló el pedido: no lo despaches. La obra vuelve a estar disponible.');
    expect(en({'status': 'POR_REEMBOLSAR', 'reason': 'RETRACTO', 'returned_at': '2026-12-10T10:00:00Z'}),
        'Confirmaste que recibiste la obra. La obra vuelve a estar disponible.');
    expect(en({'status': 'REEMBOLSADO', 'reason': 'RETRACTO'}),
        'Se resolvió a favor del comprador: le devolvemos su dinero y tu pago de esta venta se anuló.');
  });
}
