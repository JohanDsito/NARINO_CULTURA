// Las pantallas se construyen sin `const` a propósito: así la línea del constructor queda ejecutada (cobertura).
import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/providers/leer_bytes_provider.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen/zoom_gallery.dart';
import 'package:narino_cultura/features/shipping/domain/envio_model.dart';
import 'package:narino_cultura/features/shipping/domain/reclamo_model.dart';
import 'package:narino_cultura/features/shipping/presentation/widgets/envio_del_comprador.dart';
import 'package:narino_cultura/features/shipping/presentation/widgets/reclamos/reclamo_del_comprador.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';

import '../../support/firmas_archivo.dart';
import '../../support/imagen_respaldo.dart';
import '../../support/profile_fake_image_picker.dart';
import '../marketplace/support/mkt_install_fake_url_launcher.dart';
import 'reclamos_data_test.dart' show reclamoJson;
import 'shipping_data_test.dart' show envioJson;
import 'support/repo_falso.dart';

const _motivos = [
  {'code': 'NO_LLEGO', 'label': 'No ha llegado'},
  {'code': 'DANADA', 'label': 'Llegó dañada'},
  {'code': 'RETRACTO', 'label': 'Quiero devolverla'},
  {'code': 'CANCELAR', 'label': 'Quiero cancelar el pedido'},
];

void main() {
  late RepoFalso repo;
  late List<String> abiertas;
  late Uint8List bytes;
  setUp(() {
    repo = RepoFalso();
    abiertas = installMktFakeUrlLauncher();
    bytes = archivoCon(firmaPng);
  });

  List<Override> overrides({Future<Uint8List> Function(Object)? leer}) => [
        ...conRepo(repo),
        leerBytesProvider.overrideWithValue((f) => leer == null ? Future.value(bytes) : leer(f)),
        archivoParaSubirProvider.overrideWithValue((f) async => MultipartFile.fromBytes(bytes, filename: f.name)),
      ];

  Future<dynamic> ver(WidgetTester tester, Map<String, dynamic> cambios,
          {Future<Uint8List> Function(Object)? leer}) =>
      montar(
        tester,
        Scaffold(
          body: SingleChildScrollView(
            child: EnvioDelComprador(
                key: UniqueKey(), envio: EnvioModel.fromJson({...envioJson, ...cambios}), orderId: 'o1'),
          ),
        ),
        overrides: overrides(leer: leer),
      );

  Future<void> tocar(WidgetTester tester, String texto) async {
    await tester.ensureVisible(find.text(texto).last);
    await tester.tap(find.text(texto).last);
    await asentar(tester);
  }

  Future<void> agregarFoto(WidgetTester tester) async {
    await tocar(tester, 'Agregar foto');
    await tocar(tester, 'Elegir de la galería');
  }

  Finder campo(String etiqueta) => find.widgetWithText(TextField, etiqueta);

  group('el reclamo en el pedido', () {
    testWidgets('abierto: lo que reportó, sus fotos y en qué va, sin la insignia del envío', (tester) async {
      await ver(tester, {
        'status': 'EN_RECLAMO',
        'claim': reclamoJson({'photos': ['https://cdn.test/c1.jpg', 'javascript:alert(1)']}),
      });
      expect(find.text('Reportaste: Llegó dañada'), findsOneWidget);
      expect(find.text('Abierto'), findsOneWidget);
      expect(find.text('En reclamo'), findsNothing);
      expect(find.text('El marco llegó partido'), findsOneWidget);
      expect(find.text('La administración lo revisa y te avisa la decisión.'), findsOneWidget);
      expect(miniatura('Tus fotos', 2), findsNothing, reason: 'solo enlaces http(s)');
      await tester.tap(miniatura('Tus fotos', 1));
      await asentar(tester);
      expect(tester.widget<ZoomGallery>(find.byType(ZoomGallery)).images, ['https://cdn.test/c1.jpg']);
      expect(abiertas, isEmpty, reason: 'se abre en la app, no en el navegador');
      Navigator.of(tester.element(find.byType(ZoomGallery))).pop();
      await asentar(tester);
      expect(find.byType(ZoomGallery), findsNothing);
      expect(find.text('Tengo un problema'), findsNothing, reason: 'con un reclamo no trae motivos');

      // Mientras carga, y si no carga, la miniatura es un recuadro con el ícono de imagen
      final respaldos = RespaldosDeImagen(tester);
      for (final respaldo in [respaldos.placeholder, respaldos.error]) {
        await respaldos.mostrar(respaldo);
        expect(find.byIcon(Icons.image_outlined), findsOneWidget);
      }
    });

    testWidgets('entregada y reembolsada: la fecha de entrega sigue, sin «Cancelado» y sin fotos ni descripción',
        (tester) async {
      await ver(tester, {
        'status': 'CANCELADO',
        'delivered_at': '2026-12-04T15:00:00Z',
        'delivery_confirmed_by': 'COMPRADOR',
        'claim': reclamoJson({
          'status': 'REEMBOLSADO',
          'status_display': 'Reembolsado',
          'description': '',
          'photos': <String>[],
          'refund_method': 'TRANSFERENCIA',
          'refund_reference': 'TRF-1',
          'decision_note': 'La caja llegó golpeada.',
        }),
      });
      expect(find.text('Cancelado'), findsNothing);
      expect(find.text('Reembolsado'), findsOneWidget);
      expect(find.text('Entregada el 4 de diciembre. Confirmaste que la recibiste.'), findsOneWidget);
      expect(find.text('Te devolvimos \$112.000 por transferencia · referencia TRF-1.'), findsOneWidget);
      expect(find.text('Razón: La caja llegó golpeada.'), findsOneWidget);
      expect(find.textContaining('Tus fotos'), findsNothing);
    });

    testWidgets('el código para recoger solo se muestra por despachar o lista para recoger', (tester) async {
      for (final estado in ['LISTO_PARA_RECOGER', 'EN_RECLAMO', 'CANCELADO']) {
        await ver(tester, {'method': 'RECOGER', 'status': estado, 'pickup_address': 'Taller', 'pickup_code': 'K7Q2M'});
        expect(find.text('Código de entrega: K7Q2M'), estado == 'LISTO_PARA_RECOGER' ? findsOneWidget : findsNothing,
            reason: estado);
      }
    });

    test('en qué va, en cada estado', () {
      ReclamoModel r(Map<String, dynamic> c) => ReclamoModel.fromJson(reclamoJson(c));
      String que(Map<String, dynamic> c) => ReclamoDelComprador.queSigue(r(c), 'Ana');
      expect(que({'reason': 'CANCELAR'}),
          'Le pedimos a Ana que acepte cancelar tu pedido. Si no responde, la administración decide.');
      expect(que({'reason': 'RETRACTO', 'return_address': 'Calle 5'}),
          'Devuelve la obra a Calle 5. El envío de la devolución lo pagas tú. Te devolvemos \$112.000 cuando Ana '
          'confirme que la recibió.');
      expect(que({'reason': 'RETRACTO'}),
          'Ana nos va a dar la dirección para devolver la obra: te la enviamos apenas la tengamos.');
      expect(que({'status': 'POR_REEMBOLSAR'}), 'Te devolvemos \$112.000 y te enviamos la referencia.');
      expect(que({'status': 'POR_REEMBOLSAR', 'needs_refund_account': true, 'refund_account': 'Nequi •••• 4567'}),
          'Te devolvemos \$112.000 por transferencia a Nequi •••• 4567.');
      expect(que({'status': 'POR_REEMBOLSAR', 'needs_refund_account': true}),
          'Te devolvemos \$112.000 por transferencia: escribe la cuenta donde quieres recibirlo.');
      expect(que({'status': 'REEMBOLSADO', 'refund_method': 'WOMPI', 'refund_reference': 'w-1'}),
          'Te devolvimos \$112.000 por Wompi, al mismo medio con que pagaste · referencia w-1.');
      expect(que({'status': 'RECHAZADO'}), 'La administración lo resolvió a favor de Ana.');
    });
  });

  group('«Tengo un problema»', () {
    testWidgets('pide el motivo y qué pasó, revisa las fotos y lo manda con ellas', (tester) async {
      installProfileFakeImagePicker(imagePath: fotoFalsa('marco.png'));
      await ver(tester, {'status': 'ENTREGADO', 'claim_reasons': _motivos.sublist(1, 3)});
      await tocar(tester, 'Tengo un problema');
      await tocar(tester, 'Enviar');
      expect(find.text('Elige qué pasó.'), findsOneWidget);
      await tocar(tester, 'Llegó dañada');
      await tocar(tester, 'Enviar');
      expect(find.text('Cuéntanos qué pasó.'), findsOneWidget);
      expect(repo.reclamos, isEmpty);

      // Sin elegir de dónde, o sin elegir foto, no pasa nada
      await tocar(tester, 'Agregar foto');
      await tester.tapAt(const Offset(10, 10));
      await asentar(tester);
      expect(miniaturas, findsNothing);
      // Una foto que no es imagen se rechaza con el mensaje del backend
      bytes = archivoCon(firmaGif);
      await agregarFoto(tester);
      expect(find.text('La imagen debe ser JPEG, PNG, WebP o HEIC.'), findsOneWidget);
      bytes = archivoCon(firmaPng);
      await agregarFoto(tester);
      await agregarFoto(tester);
      expect(find.text('La imagen debe ser JPEG, PNG, WebP o HEIC.'), findsNothing);
      expect(miniaturas, findsNWidgets(2));
      await tocar(tester, 'Quitar');
      expect(miniaturas, findsOneWidget);

      await tester.enterText(campo('Cuéntanos qué pasó'), '  El marco llegó partido  ');
      await tocar(tester, 'Enviar');
      expect(repo.reclamos.single.$1, 'abrir');
      expect(repo.reclamos.single.$2, {
        'envio': 's1',
        'motivo': 'DANADA',
        'descripcion': 'El marco llegó partido',
        'fotos': ['marco.png'],
      });
      expect(find.text('Recibimos tu reporte.'), findsOneWidget);
      expect(find.text('Enviar'), findsNothing, reason: 'el formulario se cierra');
    });

    testWidgets('hasta 5 fotos: con 5 ya no deja agregar', (tester) async {
      installProfileFakeImagePicker(imagePath: fotoFalsa('marco.png'));
      await ver(tester, {'status': 'ENTREGADO', 'claim_reasons': _motivos.sublist(1, 2)});
      await tocar(tester, 'Tengo un problema');
      for (var i = 0; i < 5; i++) {
        await agregarFoto(tester);
      }
      expect(miniaturas, findsNWidgets(5));
      expect(find.text('Agregar foto'), findsNothing);
    });

    testWidgets('si no elige ninguna foto, queda sin foto', (tester) async {
      installProfileFakeImagePicker(imagePath: null);
      await ver(tester, {'status': 'ENTREGADO', 'claim_reasons': _motivos.sublist(1, 2)});
      await tocar(tester, 'Tengo un problema');
      await agregarFoto(tester);
      expect(find.text('Agregar foto'), findsOneWidget);
      expect(miniaturas, findsNothing);
    });

    testWidgets('salir mientras se revisa la foto no rompe nada', (tester) async {
      installProfileFakeImagePicker(imagePath: fotoFalsa('marco.png'));
      final lectura = Completer<Uint8List>();
      final router = await ver(tester, {'status': 'ENTREGADO', 'claim_reasons': _motivos.sublist(1, 2)},
          leer: (_) => lectura.future);
      await tocar(tester, 'Tengo un problema');
      await agregarFoto(tester);
      router.pop();
      await asentar(tester);
      lectura.complete(archivoCon(firmaPng));
      await asentar(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('al cambiar a cancelar no revisa ni manda lo escrito ni las fotos, que ya no se ven', (tester) async {
      installProfileFakeImagePicker(imagePath: fotoFalsa('marco.png'));
      await ver(tester, {'status': 'POR_DESPACHAR', 'claim_reasons': [_motivos.first, _motivos.last]});
      await tocar(tester, 'Tengo un problema');
      await tocar(tester, 'No ha llegado');
      await tester.enterText(campo('Cuéntanos qué pasó'), 'Nada');
      await agregarFoto(tester);
      await tocar(tester, 'Quiero cancelar el pedido');
      expect(campo('Cuéntanos qué pasó'), findsNothing);
      expect(find.text('Agregar foto'), findsNothing);
      expect(find.text('Le pedimos al artista que acepte. Si ya pasó su plazo de despacho, se cancela de una vez.'),
          findsOneWidget);
      await tocar(tester, 'Pedir la cancelación');
      expect(repo.reclamos.single.$2, {'envio': 's1', 'motivo': 'CANCELAR', 'descripcion': '', 'fotos': <String>[]});
      expect(find.text('Enviamos tu solicitud de cancelación.'), findsOneWidget);
    });

    testWidgets('antes del despacho solo pide cancelar, ya elegido', (tester) async {
      await ver(tester, {'status': 'POR_DESPACHAR', 'claim_reasons': [_motivos.last]});
      await tocar(tester, 'Tengo un problema');
      expect(campo('Cuéntanos qué pasó'), findsNothing);
      await tocar(tester, 'Pedir la cancelación');
      expect(repo.reclamos.single.$2['motivo'], 'CANCELAR');
    });

    testWidgets('el retracto no necesita explicación y dice quién paga la devolución', (tester) async {
      await ver(tester, {'status': 'ENTREGADO', 'claim_reasons': [_motivos[2]]});
      await tocar(tester, 'Tengo un problema');
      expect(find.textContaining('sin dar razones hasta 5 días hábiles'), findsOneWidget);
      expect(campo('Cuéntanos qué pasó (opcional)'), findsOneWidget);
      await tocar(tester, 'Enviar');
      expect(repo.reclamos.single.$2['motivo'], 'RETRACTO');
    });

    testWidgets('si falla lo dice y deja el formulario; dos toques envían una vez; «Cancelar» lo cierra',
        (tester) async {
      repo
        ..errorReclamo = 'El plazo para reportar un problema con este pedido terminó.'
        ..puerta = Completer<void>();
      await ver(tester, {'status': 'ENVIADO', 'claim_reasons': [_motivos.first]});
      await tocar(tester, 'Tengo un problema');
      await tester.enterText(campo('Cuéntanos qué pasó'), 'Nada');
      await tester.ensureVisible(find.text('Enviar'));
      await tester.tap(find.text('Enviar'));
      await tester.tap(find.text('Enviar'));
      await tester.pump();
      expect(tester.widget<NcPrimaryButton>(find.byType(NcPrimaryButton)).onPressed, isNull);
      repo.puerta!.complete();
      await asentar(tester);
      expect(find.text('El plazo para reportar un problema con este pedido terminó.'), findsOneWidget);
      expect(repo.reclamos, isEmpty);
      repo.errorReclamo = null;
      await tocar(tester, 'Enviar');
      expect(repo.reclamos, hasLength(1), reason: 'los dos toques de antes no se repitieron');
    });

    testWidgets('«Cancelar» cierra el formulario', (tester) async {
      await ver(tester, {'status': 'ENVIADO', 'claim_reasons': [_motivos.first]});
      await tocar(tester, 'Tengo un problema');
      await tocar(tester, 'Cancelar');
      expect(find.text('Tengo un problema'), findsOneWidget);
      expect(find.text('Enviar'), findsNothing);
    });

    testWidgets('salir mientras se envía no rompe nada', (tester) async {
      repo.puerta = Completer<void>();
      final router = await ver(tester, {'status': 'ENVIADO', 'claim_reasons': [_motivos.first]});
      await tocar(tester, 'Tengo un problema');
      await tester.enterText(campo('Cuéntanos qué pasó'), 'Nada');
      await tester.ensureVisible(find.text('Enviar'));
      await tester.tap(find.text('Enviar'));
      await tester.pump();
      router.pop();
      await asentar(tester);
      repo.puerta!.complete();
      await asentar(tester);
      expect(repo.reclamos, hasLength(1));
      expect(tester.takeException(), isNull);
    });
  });

  group('la cuenta del reembolso', () {
    final porReembolsar = {
      'status': 'EN_RECLAMO',
      'claim': reclamoJson({'status': 'POR_REEMBOLSAR', 'status_display': 'Por reembolsar', 'needs_refund_account': true}),
    };

    Future<void> llenar(WidgetTester tester) async {
      Finder f(String e) => find.widgetWithText(TextFormField, e);
      await tester.enterText(f('Titular'), 'Carmen Rosero');
      await tester.enterText(f('Número de documento'), '1085123456');
      await tester.enterText(f('Banco'), 'Bancolombia');
      await tester.enterText(f('Número de cuenta'), '12345678901');
      await tester.ensureVisible(find.text('Tipo de cuenta'));
      await tester.tap(find.text('Tipo de cuenta'));
      await asentar(tester);
      await tester.tap(find.text('Ahorros').last);
      await asentar(tester);
    }

    testWidgets('la pide con las reglas de los datos de pago y la manda una sola vez', (tester) async {
      repo.puerta = Completer<void>();
      await ver(tester, porReembolsar);
      expect(find.text('Cuenta para el reembolso'), findsOneWidget);
      expect(
          find.text('Solo la ve la administración, para hacerte la transferencia. Cuando te la hagamos, borramos los '
              'datos y guardamos solo los últimos 4 dígitos.'),
          findsOneWidget);
      expect(find.text('¿Dónde recibes el reembolso?'), findsOneWidget);
      await tocar(tester, 'Guardar la cuenta');
      expect(find.text('Escribe el nombre del titular.'), findsOneWidget);
      await llenar(tester);
      await tester.ensureVisible(find.text('Guardar la cuenta'));
      await tester.tap(find.text('Guardar la cuenta'));
      await tester.tap(find.text('Guardar la cuenta'));
      repo.puerta!.complete();
      await asentar(tester);
      expect(repo.reclamos.single.$1, 'cuenta');
      expect(repo.reclamos.single.$2,
          containsPair('account_number', '12345678901'));
      expect(find.text('Guardamos tu cuenta. Te avisamos cuando hagamos la transferencia.'), findsOneWidget);
    });

    testWidgets('si falla lo dice y deja reintentar; con la cuenta escrita ya no la pide', (tester) async {
      repo.errorReclamo = 'Escribe el número de cuenta, solo dígitos (6 a 20).';
      await ver(tester, porReembolsar);
      await llenar(tester);
      await tocar(tester, 'Guardar la cuenta');
      expect(find.text('Escribe el número de cuenta, solo dígitos (6 a 20).'), findsOneWidget);
      expect(find.text('Guardar la cuenta'), findsOneWidget);

      await ver(tester, {
        'status': 'EN_RECLAMO',
        'claim': reclamoJson({'status': 'POR_REEMBOLSAR', 'needs_refund_account': true, 'refund_account': 'Nequi •••• 4567'}),
      });
      expect(find.text('Cuenta para el reembolso'), findsNothing);
    });

    testWidgets('salir mientras se guarda no rompe nada', (tester) async {
      repo.puerta = Completer<void>();
      final router = await ver(tester, porReembolsar);
      await llenar(tester);
      await tester.ensureVisible(find.text('Guardar la cuenta'));
      await tester.tap(find.text('Guardar la cuenta'));
      await tester.pump();
      router.pop();
      await asentar(tester);
      repo.puerta!.complete();
      await asentar(tester);
      expect(repo.reclamos, hasLength(1));
      expect(tester.takeException(), isNull);
    });
  });

  group('«Recibí mi obra»', () {
    testWidgets('si no llegó bien, manda a «Tengo un problema»; dos toques abren una sola confirmación',
        (tester) async {
      await ver(tester, const {});
      // Dos activaciones antes de redibujar (un toque doble lo frena el Navigator al abrir el diálogo; el teclado o la
      // accesibilidad no): una sola confirmación
      final recibi = tester.widget<NcSecondaryButton>(find.widgetWithText(NcSecondaryButton, 'Recibí mi obra'));
      recibi.onPressed!();
      recibi.onPressed!();
      await asentar(tester);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.textContaining('no confirmes: usa «Tengo un problema».'), findsOneWidget);
      await tester.tap(find.text('Cancelar'));
      await asentar(tester);
      // Cancelada, se puede volver a abrir
      await tester.tap(find.text('Recibí mi obra'));
      await asentar(tester);
      expect(find.byType(AlertDialog), findsOneWidget);
    });

    testWidgets('salir con la confirmación abierta no rompe nada', (tester) async {
      final router = await ver(tester, const {});
      await tester.tap(find.text('Recibí mi obra'));
      await asentar(tester);
      router.go('/');
      await asentar(tester);
      expect(repo.recibidos, isEmpty);
      expect(tester.takeException(), isNull);
    });
  });
}
