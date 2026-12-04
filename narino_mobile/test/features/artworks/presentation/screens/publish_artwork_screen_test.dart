import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart' show MultipartFile;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:narino_cultura/core/network/faltan_datos_para_vender.dart';
import 'package:narino_cultura/core/providers/leer_bytes_provider.dart';
import 'package:narino_cultura/features/artworks/domain/medidas.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_model.dart';
import 'package:narino_cultura/features/artworks/domain/artwork_state.dart';
import 'package:narino_cultura/features/artworks/presentation/providers/artwork_provider.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/publish_artwork_screen.dart';

import '../../../../support/covb_api.dart';
import '../../../../support/covb_app.dart';
import '../../../../support/covb_artwork_notifier.dart';
import '../../../../support/covb_artwork_repo.dart';
import '../../../../support/firmas_archivo.dart';
import 'package:narino_cultura/core/constants/limites.dart';
import '../../../../support/largo_campo.dart';

const _selector = MethodChannel('plugins.flutter.io/image_picker');

/// PNG de 1x1 píxel.
final _png = base64Decode(
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==');

ArtworkModel _obra({
  String estado = 'disponible',
  double? precio = 5000,
  List<String> imagenes = const [],
  String? tecnica = 'Tamo',
  double? altoCm,
  double? pesoKg,
  bool esFragil = false,
}) =>
    ArtworkModel(
      id: '7',
      titulo: 'Máscara',
      descripcion: 'Descripción previa',
      categoria: 'Pintura',
      categoriaId: 1,
      tecnica: tecnica,
      dimensiones: '50 x 70',
      precio: precio,
      estado: estado,
      imagenes: imagenes,
      artistaId: 'a',
      artistaNombre: 'Ana',
      viewsCount: 0,
      esFavorito: false,
      creadoEn: DateTime(2025),
      altoCm: altoCm,
      pesoKg: pesoKg,
      esFragil: esFragil,
    );

void main() {
  late CovbArtworkNotifier notifier;
  late CovbArtworkRepo repo;
  late File imagen;
  final peticionesImagen = <Map<dynamic, dynamic>>[];
  String? rutaElegida;

  setUp(() => covbInstalarApi((_) => (status: 200, data: <String, dynamic>{})));

  setUp(() {
    peticionesImagen.clear();
    imagen = File('${Directory.systemTemp.path}/covb_portada_test.png')
      ..writeAsBytesSync(_png);
    rutaElegida = imagen.path;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_selector, (call) async {
      if (call.method == 'pickImage') {
        peticionesImagen.add(call.arguments as Map);
        return rutaElegida;
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_selector, null);
    try {
      imagen.deleteSync();
    } on FileSystemException {
      // En Windows el archivo sigue abierto por el decodificador de imágenes.
    }
  });

  Future<void> abrir(
    WidgetTester tester, {
    String? editar,
    ArtworkModel? obra,
    bool categorias = true,
    Object? errorCarga,
    ArtworkModel? resultado,
    String? errorAlGuardar,
    bool borrarOk = true,
    Future<void>? puertaRepo,
    Future<void>? puertaNotifier,
    bool asentar = true,
    List<int> firmaPortada = firmaPng,
    int largoPortada = 64,
    Future<Uint8List> Function(XFile foto)? leerBytes,
    Object? lanzarAlPublicar,
  }) async {
    notifier = CovbArtworkNotifier(const ArtworkState())
      ..resultado = resultado
      ..errorAlGuardar = errorAlGuardar
      ..borrarOk = borrarOk
      ..lanzarAlPublicar = lanzarAlPublicar
      ..puerta = puertaNotifier;
    repo = CovbArtworkRepo(
      categorias: categorias
          ? const [
              CategoryModel(id: 1, name: 'Pintura', slug: 'p'),
              CategoryModel(id: 2, name: 'Escultura', slug: 'e'),
            ]
          : const [],
      detalle: obra,
    )
      ..error = errorCarga
      ..puerta = puertaRepo;
    tester.view.physicalSize = const Size(360, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final router =
        covbRouterApilado(PublishArtworkScreen(artworkIdToEdit: editar));
    await tester.pumpWidget(covbApp(
      const SizedBox(),
      router: router,
      overrides: [
        artworkProvider.overrideWith((_) => notifier),
        artworkRepositoryProvider.overrideWithValue(repo),
        categoriesProvider.overrideWith((ref) async => repo.categorias),
        // Leer la foto del disco necesita el reloj real: se entregan sus bytes, con la firma de su formato
        leerBytesProvider.overrideWithValue(leerBytes ?? (_) async => archivoCon(firmaPortada, largoPortada)),
        // Y la parte que se sube, sin tocar el disco: enviar no tiene que esperar al reloj real
        archivoParaSubirProvider.overrideWithValue(
            (foto) async => MultipartFile.fromBytes(archivoCon(firmaPortada, largoPortada), filename: foto.name)),
      ],
    ));
    router.push('/pantalla');
    if (asentar) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }
  }

  Future<void> elegirImagen(WidgetTester tester) async {
    await tester.tap(find.byType(AspectRatio).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Elegir de la galería'));
    await tester.pumpAndSettle();
  }

  /// Toca el botón y deja pasar los cuadros de la publicación (la foto se arma sin tocar el disco).
  Future<void> enviar(WidgetTester tester, String etiqueta) async {
    await tester.tap(find.text(etiqueta).last);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
  }

  Finder campo(String etiqueta) => find.widgetWithText(TextFormField, etiqueta);

  group('publicar', () {
    testWidgets('muestra el formulario vacío y sin el botón de IA',
        (tester) async {
      await abrir(tester);
      expect(find.text('Publicar obra'), findsNWidgets(2),
          reason: 'título de la barra y botón');
      expect(find.text('Imagen de portada'), findsOneWidget);
      expect(find.text('Toca para agregar la portada'), findsOneWidget);
      expect(find.text('Pintura'), findsOneWidget);
      expect(find.text('Escribir con IA'), findsNothing);
      expect(find.byTooltip('Eliminar obra'), findsNothing);
    });

    testWidgets('mientras no llegan las categorías avisa que cargan',
        (tester) async {
      await abrir(tester, categorias: false);
      expect(find.text('Cargando categorías…'), findsOneWidget);
    });

    testWidgets('enviar vacío marca los campos y dice qué falta',
        (tester) async {
      await abrir(tester);
      await tester.tap(find.text('Publicar obra').last);
      await tester.pumpAndSettle();
      expect(find.text('Ponle un título a tu obra'), findsOneWidget);
      expect(find.text('Escribe un precio mayor que 0'), findsOneWidget);
      expect(find.text('Elige una categoría'), findsOneWidget);
      expect(find.text('Falta una categoría y la imagen de portada.'),
          findsOneWidget);
      expect(notifier.llamadas, isEmpty);
    });

    testWidgets('MO-EXP-02: un título de 500 caracteres se corta en el límite del backend (255)',
        (tester) async {
      await abrir(tester);
      await tester.enterText(campo('Título'), 'Ñ' * 500);
      expect(
        tester
            .widget<TextField>(find.descendant(
                of: campo('Título'), matching: find.byType(TextField)))
            .controller!
            .text,
        'Ñ' * Limites.tituloObra,
      );
    });

    testWidgets(
        'MO-EXP-02: con todo lo obligatorio, 10.000.000.000 no publica y 9.999.999.999 publica una vez',
        (tester) async {
      await abrir(tester, resultado: _obra());
      await elegirImagen(tester);
      await tester.enterText(campo('Título'), 'Obra cara');
      await tester.tap(find.text('Escultura'));
      await tester.pump();

      // Un dígito más que el máximo del backend: no sale ninguna llamada
      await tester.enterText(campo('Precio en pesos'), '10000000000');
      await enviar(tester, 'Publicar obra');
      expect(find.text(r'El precio no puede pasar de $9.999.999.999'),
          findsOneWidget);
      expect(notifier.llamadas, isEmpty);

      // El máximo exacto: publica, una sola vez y con ese precio
      await tester.enterText(campo('Precio en pesos'), '9999999999');
      await enviar(tester, 'Publicar obra');
      expect(notifier.llamadas, ['publish']);
      final campos = {
        for (final f in notifier.ultimoForm!.fields) f.key: f.value
      };
      expect(campos['price'], '9999999999.0');
    });

    testWidgets('MO-EXP-02: publicar obra corta en los mismos límites que la web', (tester) async {
      await abrir(tester);
      expect(largoDelCampo(tester, 'Título'), Limites.tituloObra);
      expect(largoDelCampo(tester, 'Descripción'), Limites.descripcionObra);
      expect(largoDelCampo(tester, 'Dimensiones (opcional)'), Limites.dimensiones);
    });

    testWidgets('con título y precio pero sin categoría ni imagen no publica',
        (tester) async {
      await abrir(tester);
      await tester.enterText(campo('Título'), 'Mi obra');
      await tester.enterText(campo('Precio en pesos'), '2000');
      await tester.tap(find.text('Publicar obra').last);
      await tester.pumpAndSettle();
      expect(find.text('Ponle un título a tu obra'), findsNothing);
      expect(find.text('Falta una categoría y la imagen de portada.'),
          findsOneWidget);
      expect(notifier.llamadas, isEmpty);
    });

    testWidgets('con categoría pero sin imagen solo reclama la imagen',
        (tester) async {
      await abrir(tester);
      await tester.enterText(campo('Título'), 'Mi obra');
      await tester.enterText(campo('Precio en pesos'), '2000');
      await tester.tap(find.text('Escultura'));
      await tester.pump();
      await tester.tap(find.text('Publicar obra').last);
      await tester.pumpAndSettle();
      expect(find.text('Falta la imagen de portada.'), findsOneWidget);
    });

    testWidgets('en modo Exhibición no exige precio y envía price 0',
        (tester) async {
      await abrir(tester, resultado: _obra());
      await tester.tap(find.text('Exhibición'));
      await tester.pumpAndSettle();
      expect(find.textContaining('sin opción de compra'), findsOneWidget);
      await elegirImagen(tester);
      await tester.enterText(campo('Título'), 'Solo para ver');
      await tester.tap(find.text('Pintura'));
      await tester.pump();
      await enviar(tester, 'Publicar obra');
      final campos = {
        for (final f in notifier.ultimoForm!.fields) f.key: f.value
      };
      expect(campos['price'], '0.0');
      expect(campos['title'], 'Solo para ver');
    });

    testWidgets('la portada se revisa al elegirla: avisa formatos y tope, y rechaza otro formato o una muy pesada',
        (tester) async {
      await abrir(tester, firmaPortada: firmaGif);
      await tester.tap(find.byType(AspectRatio).first);
      await tester.pumpAndSettle();
      expect(find.text('JPEG, PNG, WebP o HEIC, de hasta 10 MB.'), findsOneWidget);
      await tester.tap(find.text('Elegir de la galería'));
      await tester.pumpAndSettle();
      expect(find.text('La imagen debe ser JPEG, PNG, WebP o HEIC.'), findsOneWidget);
      expect(find.text('Cambiar'), findsNothing);
    });

    // Revisar la portada toma un momento: si la persona sale de la pantalla mientras tanto, no pasa nada
    testWidgets('si sale de la pantalla mientras se revisa la portada, no se usa', (tester) async {
      final lectura = Completer<Uint8List>();
      await abrir(tester, leerBytes: (_) => lectura.future);
      await tester.tap(find.byType(AspectRatio).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Elegir de la galería'));
      await tester.pump();
      GoRouter.of(tester.element(find.byType(PublishArtworkScreen))).pop();
      await tester.pumpAndSettle();
      expect(find.byType(PublishArtworkScreen), findsNothing);

      lectura.complete(archivoCon(firmaGif));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('una portada de más de 10 MB no se elige', (tester) async {
      await abrir(tester, largoPortada: 10 * 1024 * 1024 + 1);
      await elegirImagen(tester);
      expect(find.text('La imagen no puede pesar más de 10 MB.'), findsOneWidget);
      expect(find.text('Cambiar'), findsNothing);
    });

    testWidgets('publica con imagen, categoría y datos y abre la obra',
        (tester) async {
      await abrir(tester, resultado: _obra());
      await elegirImagen(tester);
      expect(find.text('Cambiar'), findsOneWidget);
      expect(peticionesImagen.single['source'], 1, reason: 'galería');

      await tester.enterText(campo('Título'), '  Mi obra  ');
      await tester.enterText(campo('Descripción'), 'Una historia');
      await tester.enterText(campo('Dimensiones (opcional)'), '30 x 30');
      await tester.enterText(campo('Precio en pesos'), '2500');
      await tester.tap(find.text('Escultura'));
      await tester.pump();
      await tester.tap(find.byType(DropdownButtonFormField<String?>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tamo').last);
      await tester.pumpAndSettle();

      await enviar(tester, 'Publicar obra');

      expect(notifier.llamadas, ['publish']);
      final campos = {
        for (final f in notifier.ultimoForm!.fields) f.key: f.value
      };
      expect(campos['title'], 'Mi obra');
      expect(campos['description'], 'Una historia');
      expect(campos['category'], '2');
      expect(campos['technique'], 'Tamo');
      expect(campos['dimensions'], '30 x 30');
      expect(campos['price'], '2500.0');
      expect(notifier.ultimoForm!.files.single.key, 'main_image');
      expect(find.text('ruta: /artworks/7'), findsOneWidget);
      expect(find.text('¡Tu obra ya está publicada!'), findsOneWidget);
    });

    testWidgets('si publicar falla muestra el error del servidor',
        (tester) async {
      await abrir(tester, errorAlGuardar: 'Título repetido');
      await elegirImagen(tester);
      await tester.enterText(campo('Título'), 'Mi obra');
      await tester.enterText(campo('Precio en pesos'), '2500');
      await tester.tap(find.text('Pintura'));
      await tester.pump();
      await enviar(tester, 'Publicar obra');
      expect(find.text('Título repetido'), findsOneWidget);
      expect(find.text('Publicar obra'), findsNWidgets(2),
          reason: 'sigue en el formulario');
    });

    testWidgets('si publicar falla sin mensaje no muestra aviso',
        (tester) async {
      await abrir(tester);
      await elegirImagen(tester);
      await tester.enterText(campo('Título'), 'Mi obra');
      await tester.enterText(campo('Precio en pesos'), '2500');
      await tester.tap(find.text('Pintura'));
      await tester.pump();
      await enviar(tester, 'Publicar obra');
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('el precio solo admite dígitos', (tester) async {
      await abrir(tester);
      await tester.enterText(campo('Precio en pesos'), '12.5abc');
      expect(find.widgetWithText(TextFormField, '125'), findsOneWidget);
    });
  });

  group('elegir la portada', () {
    testWidgets('con la cámara pide la fuente de cámara', (tester) async {
      await abrir(tester);
      await tester.tap(find.byType(AspectRatio).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tomar una foto'));
      await tester.pumpAndSettle();
      expect(peticionesImagen.single['source'], 0, reason: 'cámara');
      expect(peticionesImagen.single['maxWidth'], 1600.0);
      expect(find.text('Cambiar'), findsOneWidget);
    });

    testWidgets('si el selector se cancela no cambia nada', (tester) async {
      await abrir(tester);
      rutaElegida = null;
      await elegirImagen(tester);
      expect(find.text('Toca para agregar la portada'), findsOneWidget);
    });

    testWidgets('cerrar la hoja sin elegir no abre el selector',
        (tester) async {
      await abrir(tester);
      await tester.tap(find.byType(AspectRatio).first);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(peticionesImagen, isEmpty);
    });
  });

  group('editar', () {
    testWidgets('precarga los datos de la obra', (tester) async {
      await abrir(tester, editar: '7', obra: _obra());
      expect(find.text('Editar obra'), findsOneWidget);
      expect(find.text('Guardar cambios'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Máscara'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Descripción previa'),
          findsOneWidget);
      expect(find.widgetWithText(TextFormField, '5000'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, '50 x 70'), findsOneWidget);
      expect(find.text('Tamo'), findsOneWidget);
      expect(find.byTooltip('Eliminar obra'), findsOneWidget);
    });

    testWidgets('si la carga falla avisa con el error', (tester) async {
      await abrir(tester, editar: '7', obra: _obra(), errorCarga: 'No existe');
      expect(find.text('No existe'), findsOneWidget);
      expect(find.byTooltip('Eliminar obra'), findsNothing);
    });

    testWidgets('mientras carga la obra muestra el indicador', (tester) async {
      repo = CovbArtworkRepo(detalle: _obra());
      notifier = CovbArtworkNotifier(const ArtworkState());
      await tester.pumpWidget(covbApp(
        const PublishArtworkScreen(artworkIdToEdit: '7'),
        overrides: [
          artworkProvider.overrideWith((_) => notifier),
          artworkRepositoryProvider.overrideWithValue(repo),
          categoriesProvider.overrideWith((ref) async => const []),
        ],
      ));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      await tester.pumpAndSettle();
    });

    testWidgets('guardar sin imagen nueva actualiza y abre la obra',
        (tester) async {
      await abrir(tester,
          editar: '7', obra: _obra(), resultado: _obra(precio: 5000));
      await enviar(tester, 'Guardar cambios');
      expect(notifier.llamadas, ['update:7']);
      expect(notifier.ultimoForm!.files, isEmpty);
      expect(find.text('ruta: /artworks/7'), findsOneWidget);
      expect(find.text('Cambios guardados'), findsOneWidget);
    });

    testWidgets('bajar el precio avisa que los favoritos recibirán aviso',
        (tester) async {
      await abrir(tester,
          editar: '7', obra: _obra(), resultado: _obra(precio: 4000));
      await tester.enterText(campo('Precio en pesos'), '4000');
      await enviar(tester, 'Guardar cambios');
      expect(find.textContaining('recibirán un aviso'), findsOneWidget);
      expect(
          notifier.ultimoForm!.fields.firstWhere((f) => f.key == 'price').value,
          '4000.0');
    });

    testWidgets('una obra vendida no se puede editar ni eliminar',
        (tester) async {
      await abrir(tester, editar: '7', obra: _obra(estado: 'vendida'));
      expect(find.textContaining('ya fue vendida'), findsOneWidget);
      expect(find.text('Guardar cambios'), findsNothing);
      expect(find.byTooltip('Eliminar obra'), findsNothing);
      final titulo = tester.widget<TextFormField>(campo('Título'));
      expect(titulo.enabled, isFalse);
      // La portada no responde al toque.
      await tester.tap(find.byType(AspectRatio).first, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('Elegir de la galería'), findsNothing);
    });

    testWidgets('una obra en subasta no se puede eliminar', (tester) async {
      await abrir(tester, editar: '7', obra: _obra(estado: 'en_subasta'));
      expect(find.byTooltip('Eliminar obra'), findsNothing);
      expect(find.text('Guardar cambios'), findsOneWidget);
    });

    testWidgets('una obra sin precio se carga en modo Exhibición',
        (tester) async {
      await abrir(tester,
          editar: '7', obra: _obra(precio: null, tecnica: null));
      expect(find.textContaining('sin opción de compra'), findsOneWidget);
    });

    testWidgets('con una imagen actual la muestra en la portada',
        (tester) async {
      await abrir(tester,
          editar: '7', obra: _obra(imagenes: const ['http://localhost/a.png']));
      expect(find.text('Toca para agregar la portada'), findsNothing);
      expect(find.text('Cambiar'), findsOneWidget);
    });
  });

  group('salir de la pantalla mientras se espera', () {
    Future<void> salir(WidgetTester tester) async {
      Navigator.of(tester.element(find.byType(PublishArtworkScreen))).pop();
      await tester.pumpAndSettle();
    }

    testWidgets('al cargar la obra', (tester) async {
      final puerta = Completer<void>();
      await abrir(tester,
          editar: '7', obra: _obra(), puertaRepo: puerta.future, asentar: false);

      await salir(tester);
      puerta.complete();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('al guardar los cambios', (tester) async {
      final puerta = Completer<void>();
      await abrir(tester,
          editar: '7',
          obra: _obra(),
          resultado: _obra(precio: 5000),
          puertaNotifier: puerta.future);
      await tester.tap(find.text('Guardar cambios').last);
      await tester.pump();

      await salir(tester);
      puerta.complete();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });

    testWidgets('al eliminar la obra', (tester) async {
      final puerta = Completer<void>();
      await abrir(tester,
          editar: '7', obra: _obra(), puertaNotifier: puerta.future);
      await tester.tap(find.byTooltip('Eliminar obra'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
      await tester.pump();

      await salir(tester);
      puerta.complete();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
    });
  });

  group('eliminar desde la edición', () {
    testWidgets('confirmar elimina y vuelve al catálogo', (tester) async {
      await abrir(tester, editar: '7', obra: _obra());
      await tester.tap(find.byTooltip('Eliminar obra'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
      await tester.pumpAndSettle();
      expect(notifier.llamadas, ['delete:7']);
      expect(find.text('ruta: /catalog'), findsOneWidget);
    });

    testWidgets('cancelar no elimina', (tester) async {
      await abrir(tester, editar: '7', obra: _obra());
      await tester.tap(find.byTooltip('Eliminar obra'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();
      expect(notifier.llamadas, isEmpty);
    });

    testWidgets('si falla avisa y se queda', (tester) async {
      await abrir(tester, editar: '7', obra: _obra(), borrarOk: false);
      await tester.tap(find.byTooltip('Eliminar obra'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Eliminar'));
      await tester.pumpAndSettle();
      expect(find.text('No se pudo eliminar la obra.'), findsOneWidget);
      expect(find.text('Editar obra'), findsOneWidget);
    });
  });

  // V-0037: medidas para el envío, lo que falta para vender y los dos toques seguidos
  group('logística', () {
    Future<void> llenarObligatorio(WidgetTester tester) async {
      await elegirImagen(tester);
      await tester.enterText(campo('Título'), 'Mi obra');
      await tester.enterText(campo('Precio en pesos'), '2500');
      await tester.tap(find.text('Pintura'));
      await tester.pump();
    }

    Map<String, String> enviados() => {for (final f in notifier.ultimoForm!.fields) f.key: f.value};

    testWidgets('publica con las medidas, con coma o punto, y si es frágil', (tester) async {
      await abrir(tester, resultado: _obra());
      await llenarObligatorio(tester);
      await tester.enterText(campo('Alto (cm)'), '60,5');
      await tester.enterText(campo('Ancho (cm)'), '40');
      await tester.enterText(campo('Peso (kg)'), '2.35');
      await tester.tap(find.text('Es frágil (vidrio, cerámica, piezas que se quiebran)'));
      await tester.pump();
      await enviar(tester, 'Publicar obra');
      expect(notifier.llamadas, ['publish']);
      final campos = enviados();
      expect(campos['height_cm'], '60.5');
      expect(campos['width_cm'], '40');
      expect(campos['depth_cm'], '', reason: 'vacía: el backend la deja en null');
      expect(campos['weight_kg'], '2.35');
      expect(campos['is_fragile'], 'true');
    });

    testWidgets('sin medidas las manda vacías y no frágil', (tester) async {
      await abrir(tester, resultado: _obra());
      await llenarObligatorio(tester);
      await enviar(tester, 'Publicar obra');
      final campos = enviados();
      expect([campos['height_cm'], campos['width_cm'], campos['depth_cm'], campos['weight_kg']], ['', '', '', '']);
      expect(campos['is_fragile'], 'false');
    });

    testWidgets('una medida mal escrita o en cero no publica y dice por qué', (tester) async {
      await abrir(tester, resultado: _obra());
      await llenarObligatorio(tester);
      await tester.enterText(campo('Alto (cm)'), '60,55');
      await tester.enterText(campo('Ancho (cm)'), '0');
      await tester.enterText(campo('Peso (kg)'), '2,345');
      await enviar(tester, 'Publicar obra');
      expect(find.text(mensajeCentimetros), findsOneWidget);
      expect(find.text(mensajeMayorQueCero), findsOneWidget);
      expect(find.text(mensajeKilos), findsOneWidget);
      expect(notifier.llamadas, isEmpty);
    });

    testWidgets('al editar precarga las medidas y si es frágil', (tester) async {
      await abrir(tester, editar: '7', obra: _obra(altoCm: 60, pesoKg: 2.35, esFragil: true), resultado: _obra());
      expect(find.widgetWithText(TextFormField, '60'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, '2,35'), findsOneWidget);
      expect(tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value, isTrue);
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pump();
      await enviar(tester, 'Guardar cambios');
      expect(enviados()['is_fragile'], 'false');
      expect(enviados()['height_cm'], '60');
    });

    testWidgets('en una obra vendida las medidas no se editan', (tester) async {
      await abrir(tester, editar: '7', obra: _obra(estado: 'vendida'));
      expect(tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).onChanged, isNull);
      expect(tester.widget<TextFormField>(campo('Alto (cm)')).enabled, isFalse);
    });

    testWidgets('sin datos para vender muestra qué falta junto al botón y lleva a completarlo', (tester) async {
      await abrir(tester,
          lanzarAlPublicar: const FaltanDatosParaVender(
              'Para vender, primero configura tus envíos en tu perfil.', ['shipping']));
      await llenarObligatorio(tester);
      await enviar(tester, 'Publicar obra');
      expect(find.text('Para vender, primero configura tus envíos en tu perfil.'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing, reason: 'no es un error del formulario');
      expect(find.text('Publicar obra'), findsNWidgets(2), reason: 'sigue en el formulario');

      // Al volver a intentar, el aviso se quita mientras se envía; si vuelve a faltar, vuelve a salir
      final puerta = Completer<void>();
      notifier.puerta = puerta.future;
      await tester.tap(find.text('Publicar obra').last);
      await tester.pump();
      expect(find.text('Completa tus datos para vender'), findsNothing);
      puerta.complete();
      await tester.pumpAndSettle();
      notifier.puerta = null;

      await tester.tap(find.text('Completa tus datos para vender'));
      await tester.pumpAndSettle();
      expect(find.text('ruta: /profile/shipping'), findsOneWidget);
    });

    testWidgets('dos toques seguidos publican una sola vez', (tester) async {
      final puerta = Completer<void>();
      await abrir(tester, resultado: _obra(), puertaNotifier: puerta.future);
      await llenarObligatorio(tester);
      await tester.tap(find.text('Publicar obra').last);
      await tester.tap(find.text('Publicar obra').last);
      puerta.complete();
      await tester.pumpAndSettle();
      expect(notifier.llamadas, ['publish']);
    });
  });
}
