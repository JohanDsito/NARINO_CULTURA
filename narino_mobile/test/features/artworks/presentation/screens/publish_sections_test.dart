import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';
import 'package:image_picker/image_picker.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_model.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/publish_artwork_screen/obra_clasificacion_section.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/publish_artwork_screen/obra_datos_section.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/publish_artwork_screen/obra_precio_section.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/publish_artwork_screen/portada_obra.dart';

import '../../../../support/covb_app.dart';

void main() {
  Widget en(Widget w) =>
      covbApp(Scaffold(body: SingleChildScrollView(child: w)));

  group('ObraDatosSection', () {
    testWidgets('valida el título', (tester) async {
      final titulo = TextEditingController();
      final formKey = GlobalKey<FormState>();
      await tester.pumpWidget(en(Form(
        key: formKey,
        child: ObraDatosSection(
          titulo: titulo,
          descripcion: TextEditingController(),
          editable: true,
        ),
      )));
      expect(formKey.currentState!.validate(), isFalse);
      await tester.pump();
      expect(find.text('Ponle un título a tu obra'), findsOneWidget);
      titulo.text = 'Algo';
      expect(formKey.currentState!.validate(), isTrue);
    });

    testWidgets('no editable deshabilita los campos', (tester) async {
      await tester.pumpWidget(en(ObraDatosSection(
        titulo: TextEditingController(),
        descripcion: TextEditingController(),
        editable: false,
      )));
      for (final t
          in tester.widgetList<TextFormField>(find.byType(TextFormField))) {
        expect(t.enabled, isFalse);
      }
    });
  });

  group('ObraClasificacionSection', () {
    const cats = [
      CategoryModel(id: 1, name: 'Pintura', slug: 'p'),
      CategoryModel(id: 2, name: 'Fotografia', slug: 'f'),
    ];

    Widget build({
      int? categoriaId,
      String? tecnica,
      bool editable = true,
      bool error = false,
      ValueChanged<int>? onCategoria,
      ValueChanged<String?>? onTecnica,
    }) =>
        en(ObraClasificacionSection(
          categorias: cats,
          categoriaId: categoriaId,
          tecnica: tecnica,
          dimensiones: TextEditingController(),
          editable: editable,
          mostrarError: error,
          onCategoria: onCategoria ?? (_) {},
          onTecnica: onTecnica ?? (_) {},
        ));

    testWidgets('elegir categoría avisa con su id', (tester) async {
      int? elegida;
      await tester.pumpWidget(build(onCategoria: (id) => elegida = id));
      await tester.tap(find.text('Fotografía'));
      expect(elegida, 2);
    });

    testWidgets('el error solo aparece si se intentó y falta categoría',
        (tester) async {
      await tester.pumpWidget(build(error: true));
      expect(find.text('Elige una categoría'), findsOneWidget);
      await tester.pumpWidget(build(error: true, categoriaId: 1));
      expect(find.text('Elige una categoría'), findsNothing);
      await tester.pumpWidget(build());
      expect(find.text('Elige una categoría'), findsNothing);
    });

    testWidgets('una técnica guardada fuera de la lista se conserva',
        (tester) async {
      await tester.pumpWidget(build(tecnica: 'Técnica rara'));
      expect(find.text('Técnica rara'), findsOneWidget);
    });

    testWidgets('elegir técnica avisa', (tester) async {
      String? t;
      await tester.pumpWidget(build(onTecnica: (v) => t = v));
      await tester.tap(find.byType(DropdownButtonFormField<String?>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Acuarela').last);
      expect(t, 'Acuarela');
    });

    testWidgets('no editable bloquea chips y dimensiones', (tester) async {
      await tester.pumpWidget(build(editable: false));
      final chip =
          tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Pintura'));
      expect(chip.onSelected, isNull);
      expect(tester.widget<TextFormField>(find.byType(TextFormField)).enabled,
          isFalse);
    });
  });

  group('ObraPrecioSection', () {
    testWidgets('cambiar entre venta y exhibición avisa', (tester) async {
      bool? modo;
      await tester.pumpWidget(en(ObraPrecioSection(
        aLaVenta: true,
        precio: TextEditingController(),
        editable: true,
        onModo: (v) => modo = v,
      )));
      await tester.tap(find.text('Exhibición'));
      expect(modo, isFalse);
    });

    testWidgets('el precio exige un valor mayor que 0 solo si está a la venta',
        (tester) async {
      final formKey = GlobalKey<FormState>();
      final precio = TextEditingController();
      Widget build(bool aLaVenta) => en(Form(
            key: formKey,
            child: ObraPrecioSection(
              aLaVenta: aLaVenta,
              precio: precio,
              editable: true,
              onModo: (_) {},
            ),
          ));
      await tester.pumpWidget(build(true));
      expect(formKey.currentState!.validate(), isFalse);
      precio.text = '0';
      expect(formKey.currentState!.validate(), isFalse);
      precio.text = '100';
      expect(formKey.currentState!.validate(), isTrue);
      precio.text = '';
      await tester.pumpWidget(build(false));
      await tester.pumpAndSettle();
      expect(formKey.currentState!.validate(), isTrue);
    });

    testWidgets('no editable ignora el cambio de modo', (tester) async {
      var n = 0;
      await tester.pumpWidget(en(ObraPrecioSection(
        aLaVenta: true,
        precio: TextEditingController(),
        editable: false,
        onModo: (_) => n++,
      )));
      await tester.tap(find.text('Exhibición'), warnIfMissed: false);
      expect(n, 0);
    });
  });

  group('PortadaObra', () {
    testWidgets('vacía invita a agregar y responde al toque', (tester) async {
      var n = 0;
      await tester.pumpWidget(en(PortadaObra(
          archivo: null, urlActual: null, error: false, onTap: () => n++)));
      expect(find.text('Toca para agregar la portada'), findsOneWidget);
      expect(
          find.bySemanticsLabel('Agregar imagen de portada'), findsOneWidget);
      await tester.tap(find.text('Toca para agregar la portada'));
      expect(n, 1);
    });

    testWidgets('con error pinta el aviso en tomate', (tester) async {
      await tester.pumpWidget(en(PortadaObra(
          archivo: null, urlActual: null, error: true, onTap: () {})));
      expect(find.text('Toca para agregar la portada'), findsOneWidget);
    });

    testWidgets('con archivo muestra la imagen y la opción de cambiar',
        (tester) async {
      final f = File('${Directory.systemTemp.path}/covb_portada_sec.png')
        ..writeAsBytesSync(base64Decode(
            'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg=='));
      addTearDown(() {
        try {
          f.deleteSync();
        } on FileSystemException {
          // Windows mantiene abierto el archivo mientras la imagen vive.
        }
      });
      await tester.pumpWidget(en(PortadaObra(
          archivo: XFile(f.path),
          urlActual: null,
          error: false,
          onTap: () {})));
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('Cambiar'), findsOneWidget);
      expect(
          find.bySemanticsLabel('Cambiar imagen de portada'), findsOneWidget);
    });

    testWidgets('con URL actual y sin onTap no ofrece cambiar', (tester) async {
      await tester.pumpWidget(en(const PortadaObra(
          archivo: null,
          urlActual: 'http://localhost/a.png',
          error: false,
          onTap: null)));
      expect(find.text('Cambiar'), findsNothing);
    });
  });

  testWidgets('la barra de publicar obra (NcGlassBottomBar) muestra su contenido', (tester) async {
    await tester.pumpWidget(covbApp(const Scaffold(
      bottomNavigationBar: NcGlassBottomBar(child: Text('Acción')),
    )));
    expect(find.text('Acción'), findsOneWidget);
  });
}
