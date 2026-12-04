import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mocktail/mocktail.dart';
import 'package:narino_cultura/core/providers/leer_bytes_provider.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/features/musicians/data/musician_repository.dart';
import 'package:narino_cultura/features/musicians/domain/musician_model.dart';
import 'package:narino_cultura/features/musicians/presentation/providers/musician_provider.dart';
import 'package:narino_cultura/features/profile/domain/profile_model.dart';
import 'package:narino_cultura/features/profile/presentation/providers/profile_provider.dart';
import 'package:narino_cultura/features/profile/presentation/screens/edit_profile_screen.dart';
import 'package:narino_cultura/features/profile/presentation/screens/edit_profile_screen/edit_profile_chip.dart';
import 'package:narino_cultura/features/profile/presentation/screens/edit_profile_screen/edit_profile_about_section.dart';

import '../../../../support/firmas_archivo.dart';
import '../../../../support/profile_fake_image_picker.dart';
import '../../../../support/profile_fake_notifier.dart';
import '../../../../support/profile_mock_repository.dart';
import '../../../../support/profile_pump.dart';
import 'package:narino_cultura/core/constants/limites.dart';
import 'package:narino_cultura/core/utils/glosario.dart';
import 'package:narino_cultura/core/utils/telefono.dart';
import '../../../../support/largo_campo.dart';

class _MockMusicians extends Mock implements MusicianRepository {}

const _pngBase64 =
    'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';

ProfileModel _perfil({
  String disciplina = 'Pintura',
  String? bio = 'Mi bio',
  String? ciudad = 'Pasto',
  String? foto,
  Map<String, String> redes = const {'instagram': 'https://instagram.com/ana'},
  String tipo = 'INDIVIDUAL',
  String telefono = '',
  List<String> servicios = const [],
  List<ColaboradorTaller> colaboradores = const [],
  // Las cuentas reales siempre tienen apellido (V-0035)
  ContactoCuenta cuenta = const ContactoCuenta(apellido: 'Díaz'),
}) =>
    ProfileModel(
      id: 'ana',
      userId: 'u1',
      nombreArtistico: 'Ana Díaz',
      disciplina: disciplina,
      biografia: bio,
      ciudad: ciudad,
      fotoUrl: foto,
      seguidores: 0,
      siguiendo: 0,
      esSeguido: false,
      esVerificado: true,
      redesSociales: redes,
      totalObras: 0,
      obrasDisponibles: 0,
      tipoPerfil: tipo,
      telefonoContacto: telefono,
      servicios: servicios,
      colaboradores: colaboradores,
      cuenta: cuenta,
    );

const _generos = [
  MusicGenreModel(id: 1, name: 'Andina', slug: 'andina'),
  MusicGenreModel(id: 2, name: 'Cumbia', slug: 'cumbia'),
  MusicGenreModel(id: 3, name: 'Rock', slug: 'rock'),
];

const _sinContactoMusical = {
  'spotify_url': '',
  'soundcloud_url': '',
  'apple_music_url': '',
};

MusicianModel _musico({String slug = 'ana-musica', Map<String, String> contacto = const {}}) => MusicianModel(
      slug: slug,
      name: 'Ana',
      genres: const ['Cumbia'],
      aggregationType: 'DUO',
      isFollowing: false,
      followersCount: 0,
      averageRating: 0,
      reviewsCount: 0,
      isVerified: false,
      enlacesYContacto: contacto,
    );

void main() {
  late ProfileMockRepository repo;
  late _MockMusicians musicians;
  late Directory tmp;
  late String pngPath;

  setUpAll(() {
    tmp = Directory.systemTemp.createTempSync('edit_profile_test');
    pngPath = '${tmp.path}${Platform.pathSeparator}foto.png';
    File(pngPath).writeAsBytesSync(base64Decode(_pngBase64));
    registerFallbackValue(File('x'));
  });

  tearDownAll(() => tmp.deleteSync(recursive: true));

  setUp(() {
    repo = ProfileMockRepository();
    musicians = _MockMusicians();
    when(() => repo.updateMyProfile(
          nombreArtistico: any(named: 'nombreArtistico'),
          disciplina: any(named: 'disciplina'),
          biografia: any(named: 'biografia'),
          foto: any(named: 'foto'),
          artistId: any(named: 'artistId'),
          ciudad: any(named: 'ciudad'),
          tipoPerfil: any(named: 'tipoPerfil'),
          servicios: any(named: 'servicios'),
          colaboradores: any(named: 'colaboradores'),
          cambiosCuenta: any(named: 'cambiosCuenta'),
        )).thenAnswer((_) async => _perfil());
    when(() => musicians.getGenres()).thenAnswer((_) async => _generos);
    when(() => musicians.getMyProfile()).thenAnswer((_) async => null);
    when(() => musicians.saveMyProfile(
          artisticName: any(named: 'artisticName'),
          aggregationType: any(named: 'aggregationType'),
          genreIds: any(named: 'genreIds'),
          existingSlug: any(named: 'existingSlug'),
          enlacesYContacto: any(named: 'enlacesYContacto'),
        )).thenAnswer((_) async => _musico());
  });

  Future<GoRouter> abrir(
    WidgetTester tester, {
    ProfileModel? perfil,
    String? rol = 'artista',
    bool settle = true,
    Future<void> Function(String url)? limpiarCacheFoto,
    int largoFoto = 64,
    Future<Uint8List> Function(XFile foto)? leerBytes,
  }) async {
    return pumpProfilePushed(
      tester,
      EditProfileScreen(
        key: UniqueKey(),
        limpiarCacheFoto: limpiarCacheFoto ?? (_) async {},
      ),
      overrides: [
        profileRepositoryProvider.overrideWithValue(repo),
        myProfileProvider.overrideWith(
            (_) => profileFakeNotifier(repo, profile: perfil ?? _perfil())),
        currentUserRoleProvider.overrideWith((ref) async => rol),
        musicianRepositoryProvider.overrideWithValue(musicians),
        // Como un archivo real, la foto empieza con la firma de su formato (la app la revisa)
        leerBytesProvider.overrideWithValue(leerBytes ??
            (foto) async => archivoCon(foto.path.endsWith('.gif') ? firmaGif : firmaPng, largoFoto)),
      ],
      settle: settle,
    );
  }

  Finder campo(String etiqueta) =>
      find.widgetWithText(TextFormField, etiqueta);

  Future<void> guardar(WidgetTester tester) async {
    await tester.tap(find.text('Guardar cambios'));
    await tester.pumpAndSettle();
  }

  testWidgets('MO-EXP-02: editar perfil corta en los mismos límites que la web', (tester) async {
    await abrir(tester);
    expect(largoDelCampo(tester, 'Nombre artístico'), Limites.nombreArtistico);
    expect(largoDelCampo(tester, 'Municipio (opcional)'), Limites.municipio);
    expect(largoDelCampo(tester, 'Biografía (opcional)'), Limites.biografia);
  });

  group('carga inicial', () {
    testWidgets('rellena el formulario con los datos del perfil',
        (tester) async {
      // V-0035: los enlaces vienen de la cuenta
      await abrir(tester,
          perfil: _perfil(cuenta: const ContactoCuenta(apellido: 'Díaz', enlaces: {'instagram': 'https://instagram.com/ana'})));

      expect(find.text('Editar perfil'), findsOneWidget);
      expect(tester.widget<TextFormField>(campo('Nombre artístico')).controller!.text,
          'Ana Díaz');
      expect(
          tester
              .widget<TextFormField>(campo('Municipio (opcional)'))
              .controller!
              .text,
          'Pasto');
      expect(
          tester
              .widget<TextFormField>(campo('Biografía (opcional)'))
              .controller!
              .text,
          'Mi bio');
      expect(tester.widget<TextFormField>(campo('Instagram')).controller!.text,
          'https://instagram.com/ana');
      // La vista previa y el chip reflejan la disciplina (Pintura).
      expect(find.text('Pintura'), findsWidgets);
    });

    testWidgets('un comprador edita su nombre, apellido y contacto, sin datos de artista', (tester) async {
      await abrir(tester, rol: 'comprador');

      expect(campo('Nombre'), findsOneWidget);
      expect(campo('Apellido'), findsOneWidget);
      expect(campo('Teléfono (opcional)'), findsOneWidget);
      expect(find.text('Tu disciplina'), findsNothing);
      expect(find.text('Tus redes'), findsNothing);
      expect(find.text('Municipio (opcional)'), findsNothing);
    });

    testWidgets('V-0035: sin apellido, el aviso sale en su campo y no se guarda', (tester) async {
      // Una cuenta vieja, de antes de que el registro exigiera el apellido
      await abrir(tester, rol: 'comprador', perfil: _perfil(disciplina: '', cuenta: const ContactoCuenta()));
      await tester.enterText(campo('Teléfono (opcional)'), '3001234567');
      await guardar(tester);

      expect(find.text('Escribe tu apellido para guardar los cambios'), findsOneWidget);
      verifyNever(() => repo.updateMyProfile(
            nombreArtistico: any(named: 'nombreArtistico'),
            disciplina: any(named: 'disciplina'),
            biografia: any(named: 'biografia'),
            foto: any(named: 'foto'),
            artistId: any(named: 'artistId'),
            ciudad: any(named: 'ciudad'),
            tipoPerfil: any(named: 'tipoPerfil'),
            servicios: any(named: 'servicios'),
            colaboradores: any(named: 'colaboradores'),
            cambiosCuenta: any(named: 'cambiosCuenta'),
          ));
    });

    testWidgets('V-0035: el artista también ve y valida su apellido, aparte del nombre artístico', (tester) async {
      await abrir(tester, perfil: _perfil(cuenta: const ContactoCuenta()));
      expect(campo('Nombre artístico'), findsOneWidget);
      expect(campo('Apellido'), findsOneWidget);
      await guardar(tester);
      expect(find.text('Escribe tu apellido para guardar los cambios'), findsOneWidget);
    });

    testWidgets('una disciplina libre se conserva como opción extra',
        (tester) async {
      await abrir(tester, perfil: _perfil(disciplina: 'Danza folclórica'));

      expect(find.text('Danza folclórica'), findsWidgets);
    });

    testWidgets('sin disciplina ni foto muestra la inicial del nombre',
        (tester) async {
      await abrir(tester, perfil: _perfil(disciplina: ''));

      expect(find.text('A'), findsOneWidget);
    });

    testWidgets('al borrar el nombre la vista previa vuelve a "Tu nombre"',
        (tester) async {
      await abrir(tester);

      await tester.enterText(campo('Nombre artístico'), '');
      await tester.pump();

      expect(find.text('Tu nombre'), findsOneWidget);
      expect(find.text('?'), findsOneWidget);
    });
  });

  testWidgets('con foto de perfil la muestra en la cabecera', (tester) async {
    await abrir(tester,
        perfil: _perfil(foto: 'http://x/foto.png'), settle: false);

    final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
    expect(avatar.backgroundImage, isA<CachedNetworkImageProvider>());
    expect(tester.takeException(), isNull);
  });

  testWidgets('tocar la disciplina libre no cambia la selección',
      (tester) async {
    await abrir(tester, perfil: _perfil(disciplina: 'Danza folclórica'));

    await tester.tap(find.text('Danza folclórica').last);
    await tester.pumpAndSettle();
    await guardar(tester);

    verify(() => repo.updateMyProfile(
          nombreArtistico: any(named: 'nombreArtistico'),
          disciplina: 'Danza folclórica',
          biografia: any(named: 'biografia'),
          foto: any(named: 'foto'),
          artistId: any(named: 'artistId'),
          ciudad: any(named: 'ciudad'),
          tipoPerfil: any(named: 'tipoPerfil'),
          servicios: any(named: 'servicios'),
          colaboradores: any(named: 'colaboradores'),
          cambiosCuenta: any(named: 'cambiosCuenta'),
        )).called(1);
  });

  group('validaciones', () {
    testWidgets('el nombre es obligatorio', (tester) async {
      await abrir(tester);

      await tester.enterText(campo('Nombre artístico'), '   ');
      await guardar(tester);

      expect(find.text('Escribe cómo quieres que te vean'), findsOneWidget);
      verifyNever(() => repo.updateMyProfile(
            nombreArtistico: any(named: 'nombreArtistico'),
            disciplina: any(named: 'disciplina'),
            biografia: any(named: 'biografia'),
            foto: any(named: 'foto'),
            artistId: any(named: 'artistId'),
            ciudad: any(named: 'ciudad'),
            tipoPerfil: any(named: 'tipoPerfil'),
            servicios: any(named: 'servicios'),
            colaboradores: any(named: 'colaboradores'),
            cambiosCuenta: any(named: 'cambiosCuenta'),
          ));
    });

    testWidgets('un artista debe elegir disciplina', (tester) async {
      await abrir(tester, perfil: _perfil(disciplina: ''));

      await guardar(tester);

      expect(find.text('Elige tu disciplina'), findsOneWidget);
    });

    testWidgets('elegir una disciplina quita el aviso', (tester) async {
      await abrir(tester, perfil: _perfil(disciplina: ''));
      await guardar(tester);

      await tester.tap(find.text('Escultura'));
      await tester.pumpAndSettle();

      expect(find.text('Elige tu disciplina'), findsNothing);
    });

    testWidgets('un enlace con espacios se rechaza', (tester) async {
      await abrir(tester);

      await tester.enterText(campo('Sitio web'), 'mi sitio malo');
      await guardar(tester);

      expect(find.text('Revisa el enlace'), findsOneWidget);
    });
  });

  group('guardar', () {
    testWidgets(
        'MO-EXP-02: una biografía anterior más larga que el límite no se recorta al editarla',
        (tester) async {
      final larga = 'Ñ' * (Limites.biografia + 200);
      await abrir(tester, perfil: _perfil(bio: larga));
      // Corregir el final: se borra un carácter y el resto sigue ahí
      final recortada = larga.substring(0, larga.length - 1);
      await tester.enterText(campo('Biografía (opcional)'), recortada);
      expect(
          tester.widget<TextFormField>(campo('Biografía (opcional)')).controller!.text,
          recortada);
      await guardar(tester);
      verify(() => repo.updateMyProfile(
            nombreArtistico: any(named: 'nombreArtistico'),
            disciplina: any(named: 'disciplina'),
            biografia: recortada,
            foto: any(named: 'foto'),
            artistId: any(named: 'artistId'),
            ciudad: any(named: 'ciudad'),
            tipoPerfil: any(named: 'tipoPerfil'),
            servicios: any(named: 'servicios'),
            colaboradores: any(named: 'colaboradores'),
            cambiosCuenta: any(named: 'cambiosCuenta'),
          )).called(1);
    });

    testWidgets('envía los datos normalizados, avisa y vuelve atrás',
        (tester) async {
      await abrir(tester);

      await tester.enterText(campo('Nombre artístico'), '  Ana Nueva ');
      await tester.enterText(campo('Municipio (opcional)'), ' Ipiales ');
      await tester.enterText(campo('Biografía (opcional)'), ' Otra bio ');
      // V-0035: los enlaces del artista son los de la cuenta, en «Contacto y redes»
      await tester.ensureVisible(campo('Instagram'));
      await tester.enterText(campo('Instagram'), '@ana.art');
      await tester.enterText(campo('Sitio web'), 'ana.co');
      await guardar(tester);

      final cuenta = verify(() => repo.updateMyProfile(
            nombreArtistico: 'Ana Nueva',
            disciplina: 'Pintura',
            biografia: 'Otra bio',
            foto: null,
            artistId: 'ana',
            ciudad: 'Ipiales',
            tipoPerfil: any(named: 'tipoPerfil'),
            servicios: any(named: 'servicios'),
            colaboradores: any(named: 'colaboradores'),
            cambiosCuenta: captureAny(named: 'cambiosCuenta'),
          )).captured.single as Map<String, dynamic>;
      expect(cuenta['website_url'], 'https://ana.co');
      expect(cuenta['instagram_url'], 'https://instagram.com/ana.art');
      expect(find.text('Tu perfil quedó actualizado'), findsOneWidget);
      expect(find.text('INICIO'), findsOneWidget);
    });

    testWidgets('cambiar la disciplina se envía con su valor canónico',
        (tester) async {
      await abrir(tester);

      await tester.tap(find.text('Escultura'));
      await tester.pumpAndSettle();
      await guardar(tester);

      verify(() => repo.updateMyProfile(
            nombreArtistico: any(named: 'nombreArtistico'),
            disciplina: 'Escultor',
            biografia: any(named: 'biografia'),
            foto: any(named: 'foto'),
            artistId: any(named: 'artistId'),
            ciudad: any(named: 'ciudad'),
            tipoPerfil: any(named: 'tipoPerfil'),
            servicios: any(named: 'servicios'),
            colaboradores: any(named: 'colaboradores'),
            cambiosCuenta: any(named: 'cambiosCuenta'),
          )).called(1);
    });

    testWidgets('un comprador guarda sin disciplina', (tester) async {
      await abrir(tester, rol: 'comprador', perfil: _perfil(disciplina: '', cuenta: const ContactoCuenta(apellido: 'Díaz')));

      await guardar(tester);

      verify(() => repo.updateMyProfile(
            nombreArtistico: 'Ana Díaz',
            disciplina: '',
            biografia: any(named: 'biografia'),
            foto: any(named: 'foto'),
            artistId: any(named: 'artistId'),
            ciudad: any(named: 'ciudad'),
            tipoPerfil: any(named: 'tipoPerfil'),
            servicios: any(named: 'servicios'),
            colaboradores: any(named: 'colaboradores'),
            cambiosCuenta: any(named: 'cambiosCuenta'),
          )).called(1);
      expect(find.text('INICIO'), findsOneWidget);
    });

    testWidgets('si el servidor rechaza muestra el error y se queda',
        (tester) async {
      when(() => repo.updateMyProfile(
            nombreArtistico: any(named: 'nombreArtistico'),
            disciplina: any(named: 'disciplina'),
            biografia: any(named: 'biografia'),
            foto: any(named: 'foto'),
            artistId: any(named: 'artistId'),
            ciudad: any(named: 'ciudad'),
            tipoPerfil: any(named: 'tipoPerfil'),
            servicios: any(named: 'servicios'),
            colaboradores: any(named: 'colaboradores'),
            cambiosCuenta: any(named: 'cambiosCuenta'),
          )).thenThrow('El nombre ya existe.');
      await abrir(tester);

      await guardar(tester);

      expect(find.text('El nombre ya existe.'), findsOneWidget);
      expect(find.text('Editar perfil'), findsOneWidget);
      expect(find.text('INICIO'), findsNothing);
    });
  });

  group('salir sin guardar', () {
    testWidgets('sin cambios se cierra directamente', (tester) async {
      await abrir(tester);

      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();

      expect(find.text('INICIO'), findsOneWidget);
    });

    testWidgets('con cambios pregunta y "Seguir editando" se queda',
        (tester) async {
      await abrir(tester);
      await tester.enterText(campo('Nombre artístico'), 'Otro nombre');
      await tester.pump();

      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();
      expect(find.text('¿Salir sin guardar?'), findsOneWidget);
      await tester.tap(find.text('Seguir editando'));
      await tester.pumpAndSettle();

      expect(find.text('Editar perfil'), findsOneWidget);
      expect(find.text('INICIO'), findsNothing);
    });

    testWidgets('con cambios y "Salir" descarta y vuelve', (tester) async {
      await abrir(tester);
      await tester.enterText(campo('Biografía (opcional)'), 'cambio');
      await tester.pump();

      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Salir'));
      await tester.pumpAndSettle();

      expect(find.text('INICIO'), findsOneWidget);
      verifyNever(() => repo.updateMyProfile(
            nombreArtistico: any(named: 'nombreArtistico'),
            disciplina: any(named: 'disciplina'),
            biografia: any(named: 'biografia'),
            foto: any(named: 'foto'),
            artistId: any(named: 'artistId'),
            ciudad: any(named: 'ciudad'),
            tipoPerfil: any(named: 'tipoPerfil'),
            servicios: any(named: 'servicios'),
            colaboradores: any(named: 'colaboradores'),
            cambiosCuenta: any(named: 'cambiosCuenta'),
          ));
    });
  });

  group('foto', () {
    testWidgets('elegir de la galería usa la imagen y marca cambios',
        (tester) async {
      final llamadas = installProfileFakeImagePicker(imagePath: pngPath);
      await abrir(tester);

      await tester.tap(find.byIcon(Icons.photo_camera_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Elegir de la galería'));
      await tester.pumpAndSettle();

      expect(llamadas.single.method, 'pickImage');
      expect(llamadas.single.arguments['source'], 1); // galería
      expect(llamadas.single.arguments['imageQuality'], 85);
      final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
      expect(avatar.backgroundImage, isA<FileImage>());

      await guardar(tester);
      final capturado = verify(() => repo.updateMyProfile(
            nombreArtistico: any(named: 'nombreArtistico'),
            disciplina: any(named: 'disciplina'),
            biografia: any(named: 'biografia'),
            foto: captureAny(named: 'foto'),
            artistId: any(named: 'artistId'),
            ciudad: any(named: 'ciudad'),
            tipoPerfil: any(named: 'tipoPerfil'),
            servicios: any(named: 'servicios'),
            colaboradores: any(named: 'colaboradores'),
            cambiosCuenta: any(named: 'cambiosCuenta'),
          )).captured.single as File;
      expect(capturado.path, pngPath);
    });

    Future<void> cambiarFotoYGuardar(WidgetTester tester) async {
      await tester.tap(find.byIcon(Icons.photo_camera_rounded));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      await tester.tap(find.text('Elegir de la galería'));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      await tester.tap(find.text('Guardar cambios'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
    }

    testWidgets('al cambiar la foto limpia la caché de la anterior',
        (tester) async {
      installProfileFakeImagePicker(imagePath: pngPath);
      final limpiadas = <String>[];
      await abrir(tester,
          perfil: _perfil(foto: 'http://x/vieja.png'),
          settle: false,
          limpiarCacheFoto: (url) async => limpiadas.add(url));

      await cambiarFotoYGuardar(tester);

      expect(limpiadas, ['http://x/vieja.png']);
      expect(find.text('Tu perfil quedó actualizado'), findsOneWidget);
    });

    testWidgets(
        'si falla limpiar la caché de la foto anterior igual termina de '
        'guardar y vuelve atrás', (tester) async {
      installProfileFakeImagePicker(imagePath: pngPath);
      await abrir(tester,
          perfil: _perfil(foto: 'http://x/vieja.png'),
          settle: false,
          limpiarCacheFoto: (_) async => throw Exception('sin caché'));

      await cambiarFotoYGuardar(tester);

      expect(find.text('Tu perfil quedó actualizado'), findsOneWidget);
      expect(find.text('INICIO'), findsOneWidget);
    });

    testWidgets('tomar una foto usa la cámara', (tester) async {
      final llamadas = installProfileFakeImagePicker(imagePath: pngPath);
      await abrir(tester);

      await tester.tap(find.byIcon(Icons.photo_camera_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tomar una foto'));
      await tester.pumpAndSettle();

      expect(llamadas.single.arguments['source'], 0); // cámara
    });

    testWidgets('un formato que el servidor no acepta se rechaza', (tester) async {
      installProfileFakeImagePicker(imagePath: '${tmp.path}/animacion.gif');
      await abrir(tester);

      await tester.tap(find.byIcon(Icons.photo_camera_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Elegir de la galería'));
      await tester.pumpAndSettle();

      expect(find.text('La imagen debe ser JPEG, PNG, WebP o HEIC.'), findsOneWidget);
      final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
      expect(avatar.backgroundImage, isNull);
    });

    // Revisar la foto toma un momento: si la persona sale de la pantalla mientras tanto, no pasa nada
    testWidgets('si sale de la pantalla mientras se revisa la foto, no se usa', (tester) async {
      installProfileFakeImagePicker(imagePath: pngPath);
      final lectura = Completer<Uint8List>();
      final router = await abrir(tester, leerBytes: (_) => lectura.future);

      await tester.tap(find.byIcon(Icons.photo_camera_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Elegir de la galería'));
      await tester.pump();
      router.pop();
      await tester.pumpAndSettle();
      expect(find.byType(EditProfileScreen), findsNothing);

      lectura.complete(archivoCon(firmaGif));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('una foto de más de 10 MB se rechaza antes de subir', (tester) async {
      installProfileFakeImagePicker(imagePath: pngPath);
      await abrir(tester, largoFoto: 10 * 1024 * 1024 + 1);

      await tester.tap(find.byIcon(Icons.photo_camera_rounded));
      await tester.pumpAndSettle();
      expect(find.text('JPEG, PNG, WebP o HEIC, de hasta 10 MB.'), findsOneWidget);
      await tester.tap(find.text('Elegir de la galería'));
      await tester.pumpAndSettle();

      expect(find.text('La imagen no puede pesar más de 10 MB.'), findsOneWidget);
      final avatar = tester.widget<CircleAvatar>(find.byType(CircleAvatar));
      expect(avatar.backgroundImage, isNull);
    });

    testWidgets('cancelar el selector no cambia nada', (tester) async {
      installProfileFakeImagePicker(imagePath: null);
      await abrir(tester);

      await tester.tap(find.byIcon(Icons.photo_camera_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Elegir de la galería'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Usa una imagen'), findsNothing);
      await tester.tap(find.byTooltip('Cerrar'));
      await tester.pumpAndSettle();
      // Sin cambios: cierra sin preguntar.
      expect(find.text('INICIO'), findsOneWidget);
    });

    testWidgets('cerrar la hoja sin elegir origen no hace nada',
        (tester) async {
      final llamadas = installProfileFakeImagePicker(imagePath: pngPath);
      await abrir(tester);

      await tester.tap(find.byIcon(Icons.photo_camera_rounded));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      expect(llamadas, isEmpty);
    });
  });

  group('salir de la pantalla mientras se espera', () {
    testWidgets('al guardar el perfil', (tester) async {
      final gate = Completer<void>();
      when(() => repo.updateMyProfile(
            nombreArtistico: any(named: 'nombreArtistico'),
            disciplina: any(named: 'disciplina'),
            biografia: any(named: 'biografia'),
            foto: any(named: 'foto'),
            artistId: any(named: 'artistId'),
            ciudad: any(named: 'ciudad'),
            tipoPerfil: any(named: 'tipoPerfil'),
            servicios: any(named: 'servicios'),
            colaboradores: any(named: 'colaboradores'),
            cambiosCuenta: any(named: 'cambiosCuenta'),
          )).thenAnswer((_) async {
        await gate.future;
        return _perfil();
      });
      final router = await abrir(tester);
      await tester.tap(find.text('Guardar cambios'));
      await tester.pump();

      router.pop();
      await tester.pumpAndSettle();
      gate.complete();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Tu perfil quedó actualizado'), findsNothing);
    });

    testWidgets('al guardar el perfil musical', (tester) async {
      final gate = Completer<void>();
      when(() => musicians.saveMyProfile(
            artisticName: any(named: 'artisticName'),
            aggregationType: any(named: 'aggregationType'),
            genreIds: any(named: 'genreIds'),
            existingSlug: any(named: 'existingSlug'),
            enlacesYContacto: any(named: 'enlacesYContacto'),
          )).thenAnswer((_) async {
        await gate.future;
        return _musico();
      });
      final router = await abrir(tester, perfil: _perfil(disciplina: 'Música'));
      await tester.tap(find.text('Guardar cambios'));
      await tester.pump();
      await tester.pump();

      router.pop();
      await tester.pumpAndSettle();
      gate.complete();
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Tu perfil quedó actualizado'), findsNothing);
    });
  });

  group('perfil musical', () {
    testWidgets('elegir "Música" cuando ya se cargaron los géneros no los '
        'vuelve a pedir', (tester) async {
      await abrir(tester, perfil: _perfil(disciplina: 'Música'));
      verify(() => musicians.getGenres()).called(1);
      clearInteractions(musicians);

      await tester.tap(find.widgetWithText(EditProfileChip, 'Música'));
      await tester.pumpAndSettle();

      verifyNever(() => musicians.getGenres());
    });

    testWidgets('elegir "Música" mientras aún cargan los géneros no los pide '
        'otra vez', (tester) async {
      final gate = Completer<List<MusicGenreModel>>();
      when(() => musicians.getGenres()).thenAnswer((_) => gate.future);
      await abrir(tester,
          perfil: _perfil(disciplina: 'Música'), settle: false);
      await tester.pump(const Duration(milliseconds: 100));
      clearInteractions(musicians);

      await tester.tap(find.widgetWithText(EditProfileChip, 'Música'));
      await tester.pump();

      verifyNever(() => musicians.getGenres());
      gate.complete(_generos);
      await tester.pumpAndSettle();
      expect(find.text('Andina'), findsOneWidget);
    });

    testWidgets('cargar géneros y datos existentes al entrar siendo músico',
        (tester) async {
      when(() => musicians.getMyProfile()).thenAnswer((_) async => _musico());
      await abrir(tester, perfil: _perfil(disciplina: 'Música'));

      expect(find.text('Perfil musical'), findsOneWidget);
      expect(find.text('Andina'), findsOneWidget);
      expect(find.text('Cumbia'), findsOneWidget);
      expect(find.text('Rock'), findsOneWidget);
      // El músico ya tiene Cumbia: solo ese género sale marcado.
      Finder marca(String genero) => find.descendant(
          of: find.ancestor(
              of: find.text(genero), matching: find.byType(EditProfileChip)),
          matching: find.byIcon(Icons.check_rounded));
      expect(marca('Cumbia'), findsOneWidget);
      expect(marca('Andina'), findsNothing);
    });

    testWidgets('guarda agrupación, géneros y plataformas de música (#512, V-0035)', (tester) async {
      when(() => musicians.getMyProfile()).thenAnswer((_) async =>
          _musico(contacto: {'spotify_url': 'https://open.spotify.com/a'}));
      await abrir(tester, perfil: _perfil(disciplina: 'Música'));

      expect(find.text('Plataformas de música'), findsOneWidget);
      expect(find.text('Contacto para presentaciones'), findsNothing);
      final spotify = find.byKey(const ValueKey('musica-spotify_url'));
      expect(tester.widget<TextFormField>(spotify).controller!.text, 'https://open.spotify.com/a');
      expect(largoDelCampo(tester, 'Apple Music'), Limites.enlace);

      await tester.tap(find.text('Banda'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Andina'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cumbia'));
      await tester.pumpAndSettle();
      final sc = find.byKey(const ValueKey('musica-soundcloud_url'));
      await tester.ensureVisible(sc);
      await tester.enterText(sc, 'soundcloud.com/duo');
      await guardar(tester);

      verify(() => musicians.saveMyProfile(
            artisticName: 'Ana Díaz',
            aggregationType: 'BANDA',
            genreIds: [1],
            existingSlug: 'ana-musica',
            enlacesYContacto: {
              ..._sinContactoMusical,
              'spotify_url': 'https://open.spotify.com/a',
              'soundcloud_url': 'https://soundcloud.com/duo',
            },
          )).called(1);
      expect(find.text('Tu perfil quedó actualizado'), findsOneWidget);
    });

    testWidgets('elegir "Música" desde otra disciplina carga los géneros',
        (tester) async {
      await abrir(tester);
      verifyNever(() => musicians.getGenres());

      await tester.tap(find.text('Música').first);
      await tester.pumpAndSettle();

      verify(() => musicians.getGenres()).called(1);
      expect(find.text('Perfil musical'), findsOneWidget);
    });

    testWidgets('sin perfil musical previo crea uno nuevo al guardar',
        (tester) async {
      await abrir(tester, perfil: _perfil(disciplina: 'Música'));

      await tester.tap(find.text('Solista'));
      await tester.pumpAndSettle();
      await guardar(tester);

      verify(() => musicians.saveMyProfile(
            artisticName: 'Ana Díaz',
            aggregationType: 'SOLISTA',
            genreIds: <int>[],
            existingSlug: null,
            enlacesYContacto: _sinContactoMusical,
          )).called(1);
    });

    testWidgets('si falla lo musical avisa que el perfil sí se guardó',
        (tester) async {
      when(() => musicians.saveMyProfile(
            artisticName: any(named: 'artisticName'),
            aggregationType: any(named: 'aggregationType'),
            genreIds: any(named: 'genreIds'),
            existingSlug: any(named: 'existingSlug'),
            enlacesYContacto: any(named: 'enlacesYContacto'),
          )).thenThrow('Falló');
      await abrir(tester, perfil: _perfil(disciplina: 'Música'));

      await guardar(tester);

      expect(find.textContaining('Guardamos tu perfil, pero no tu información'),
          findsOneWidget);
      expect(find.text('INICIO'), findsOneWidget);
    });

    testWidgets('mientras cargan los géneros muestra un indicador',
        (tester) async {
      when(() => musicians.getGenres()).thenAnswer((_) async {
        await Future<void>.delayed(const Duration(seconds: 1));
        return _generos;
      });
      await abrir(tester,
          perfil: _perfil(disciplina: 'Música'), settle: false);
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);

      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text('Andina'), findsOneWidget);
    });

    testWidgets('si fallan los géneros ofrece reintentar', (tester) async {
      var intentos = 0;
      when(() => musicians.getGenres()).thenAnswer((_) async {
        intentos++;
        if (intentos == 1) throw 'Sin red';
        return _generos;
      });
      await abrir(tester, perfil: _perfil(disciplina: 'Música'));

      expect(find.text('No pudimos cargar los géneros.'), findsOneWidget);
      await tester.tap(find.text('Reintentar'));
      await tester.pumpAndSettle();

      expect(find.text('Andina'), findsOneWidget);
    });

    testWidgets('un comprador con disciplina musical no ve el bloque musical',
        (tester) async {
      await abrir(tester,
          rol: 'comprador', perfil: _perfil(disciplina: 'Música'));

      expect(find.text('Perfil musical'), findsNothing);
    });
  });

  group('taller, contacto y oficios (RF41 y RF42)', () {
    List<ColaboradorTaller>? colaboradoresGuardados() => verify(() => repo.updateMyProfile(
          nombreArtistico: any(named: 'nombreArtistico'),
          disciplina: any(named: 'disciplina'),
          biografia: any(named: 'biografia'),
          foto: any(named: 'foto'),
          artistId: any(named: 'artistId'),
          ciudad: any(named: 'ciudad'),
          tipoPerfil: any(named: 'tipoPerfil'),
          servicios: any(named: 'servicios'),
          colaboradores: captureAny(named: 'colaboradores'),
          cambiosCuenta: any(named: 'cambiosCuenta'),
        )).captured.single as List<ColaboradorTaller>?;

    Map<String, Object?> guardado() {
      final c = verify(() => repo.updateMyProfile(
            nombreArtistico: any(named: 'nombreArtistico'),
            disciplina: any(named: 'disciplina'),
            biografia: any(named: 'biografia'),
            foto: any(named: 'foto'),
            artistId: any(named: 'artistId'),
            ciudad: any(named: 'ciudad'),
            tipoPerfil: captureAny(named: 'tipoPerfil'),
            servicios: captureAny(named: 'servicios'),
            colaboradores: any(named: 'colaboradores'),
            cambiosCuenta: any(named: 'cambiosCuenta'),
          )).captured;
      return {'tipo': c[0], 'servicios': c[1]};
    }

    Future<void> tocar(WidgetTester tester, Finder f) async {
      await tester.ensureVisible(f);
      await tester.pumpAndSettle();
      await tester.tap(f);
      await tester.pumpAndSettle();
    }

    testWidgets('arranca con lo guardado y lo vuelve a mandar', (tester) async {
      await abrir(tester,
          perfil: _perfil(
              servicios: const ['Barniz de Pasto']));
      // V-0035: el correo y el teléfono de contacto ya no se piden en el perfil artístico
      expect(campo('Correo de contacto'), findsNothing);
      expect(campo('Teléfono de contacto'), findsNothing);
      expect(find.text('Barniz de Pasto'), findsOneWidget);
      expect(find.text('Colaboradores del taller'), findsNothing);

      await guardar(tester);
      expect(guardado(), {
        'tipo': 'INDIVIDUAL',
        'servicios': ['Barniz de Pasto'],
      });
    });

    testWidgets('un individual no manda colaboradores', (tester) async {
      await abrir(tester);
      await guardar(tester);
      expect(colaboradoresGuardados(), isNull);
    });

    testWidgets('los oficios se agregan sin repetir, se quitan desde su etiqueta y llegan hasta 10',
        (tester) async {
      await abrir(tester, perfil: _perfil(servicios: const ['Talla']));
      final campoOficio = find.widgetWithText(TextField, 'Oficio o servicio');
      await tester.ensureVisible(campoOficio);
      await tester.enterText(campoOficio, '  ');
      await tocar(tester, find.text('Agregar'));
      await tester.enterText(campoOficio, 'TALLA');
      await tocar(tester, find.text('Agregar'));
      expect(find.text('Talla'), findsOneWidget);
      expect(find.text('TALLA'), findsNothing);

      await tocar(tester, find.byTooltip('Quitar Talla'));
      expect(find.text('Talla'), findsNothing);

      for (var i = 1; i <= 10; i++) {
        await tester.enterText(campoOficio, 'Oficio $i');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
      }
      expect(find.text('Oficio 10'), findsOneWidget);
      final agregar = tester.widget<TextButton>(find.widgetWithText(TextButton, 'Agregar'));
      expect(agregar.onPressed, isNull);
    });

    testWidgets('un taller: los colaboradores incompletos no se guardan; los completos sí, con el enlace como slug',
        (tester) async {
      await abrir(tester);
      await tocar(tester, find.text('Taller o agrupación'));
      expect(find.text('Colaboradores del taller'), findsOneWidget);

      await tocar(tester, find.text('Agregar colaborador'));
      await tocar(tester, find.text('Agregar colaborador'));
      await tester.enterText(find.widgetWithText(TextFormField, 'Nombre').first, ' Rosa ');
      await tester.enterText(find.widgetWithText(TextFormField, 'Oficio').first, 'Tejedora');
      await tester.enterText(find.widgetWithText(TextFormField, 'Enlace de su perfil (opcional)').first,
          'https://narinocultura.co/artistas/rosa-tejidos/');

      // El segundo está vacío: no se guarda y se avisa
      await guardar(tester);
      expect(find.text('Cada colaborador necesita nombre y oficio.'), findsOneWidget);
      verifyNever(() => repo.updateMyProfile(
            nombreArtistico: any(named: 'nombreArtistico'),
            disciplina: any(named: 'disciplina'),
            biografia: any(named: 'biografia'),
            foto: any(named: 'foto'),
            artistId: any(named: 'artistId'),
            ciudad: any(named: 'ciudad'),
            tipoPerfil: any(named: 'tipoPerfil'),
            servicios: any(named: 'servicios'),
            colaboradores: any(named: 'colaboradores'),
            cambiosCuenta: any(named: 'cambiosCuenta'),
          ));

      await tocar(tester, find.byTooltip('Quitar colaborador 2'));
      await guardar(tester);
      final c = colaboradoresGuardados()!;
      expect(c.single.nombre, 'Rosa');
      expect(c.single.oficio, 'Tejedora');
      expect(c.single.artistaSlug, 'rosa-tejidos');
    });

    testWidgets('un taller guardado arranca con sus colaboradores; sin enlace se manda sin slug',
        (tester) async {
      await abrir(tester,
          perfil: _perfil(tipo: 'TALLER', colaboradores: const [
            ColaboradorTaller(nombre: 'Luis', oficio: 'Carpintero'),
          ]));
      expect(find.widgetWithText(TextFormField, 'Luis'), findsOneWidget);
      await guardar(tester);
      expect(colaboradoresGuardados()!.single.artistaSlug, isNull);
    });

    testWidgets('un tipo de perfil desconocido se trata como creador individual', (tester) async {
      await abrir(tester, perfil: _perfil(tipo: 'COLECTIVO'));
      final selector = tester.widget<SegmentedButton<String>>(find.byType(SegmentedButton<String>));
      expect(selector.selected, {'INDIVIDUAL'});
      expect(find.text('Colaboradores del taller'), findsNothing);
    });
  });

  group('#512: contacto y redes de la cuenta', () {
    Map<String, dynamic> cuentaEnviada() => verify(() => repo.updateMyProfile(
          nombreArtistico: any(named: 'nombreArtistico'),
          disciplina: any(named: 'disciplina'),
          biografia: any(named: 'biografia'),
          foto: any(named: 'foto'),
          artistId: any(named: 'artistId'),
          ciudad: any(named: 'ciudad'),
          tipoPerfil: any(named: 'tipoPerfil'),
          servicios: any(named: 'servicios'),
          colaboradores: any(named: 'colaboradores'),
          cambiosCuenta: captureAny(named: 'cambiosCuenta'),
        )).captured.single as Map<String, dynamic>;

    Future<void> escribir(WidgetTester tester, String etiqueta, String texto) async {
      await tester.ensureVisible(campo(etiqueta));
      await tester.enterText(campo(etiqueta), texto);
    }

    testWidgets('#518 comprador: apellido y teléfono en «Sobre ti», sin enlaces ni interruptor', (tester) async {
      await abrir(tester,
          rol: 'comprador',
          perfil: _perfil(disciplina: '', cuenta: const ContactoCuenta(apellido: 'Díaz', telefono: '3001234567')));

      expect(tester.widget<TextFormField>(campo('Apellido')).controller!.text, 'Díaz');
      expect(find.text(TextosPerfil.contactoYRedes), findsNothing);
      expect(campo('Instagram'), findsNothing);
      expect(find.byType(Switch), findsNothing);
      // El teléfono queda en «Sobre ti», con el nombre y el apellido
      expect(find.descendant(of: find.byType(EditProfileAboutSection), matching: campo('Teléfono (opcional)')),
          findsOneWidget);
      expect(largoDelCampo(tester, 'Apellido'), Limites.apellidos);

      await escribir(tester, 'Apellido', ' Paz ');
      await escribir(tester, 'Teléfono (opcional)', ' 312 000 0000 ');
      await guardar(tester);

      // Ni enlaces ni interruptor: el backend los rechaza para este rol
      expect(cuentaEnviada(), {'last_name': 'Paz', 'phone': '312 000 0000'});
    });

    testWidgets('administrador: sin interruptor; un teléfono viejo sin cambiar no se valida ni se manda',
        (tester) async {
      await abrir(tester,
          rol: 'admin', perfil: _perfil(disciplina: '', cuenta: const ContactoCuenta(apellido: 'Díaz', telefono: '123')));
      expect(find.byType(Switch), findsNothing);
      expect(find.text(TextosPerfil.contactoYRedes), findsNothing);

      await guardar(tester);
      expect(cuentaEnviada().containsKey('phone'), isFalse);
    });

    testWidgets('administrador: un teléfono nuevo fuera de la regla se marca y no se guarda', (tester) async {
      await abrir(tester,
          rol: 'admin', perfil: _perfil(disciplina: '', cuenta: const ContactoCuenta(apellido: 'Díaz', telefono: '123')));
      await escribir(tester, 'Teléfono (opcional)', '45');
      await guardar(tester);
      expect(find.text(mensajeTelefono), findsOneWidget);
      verifyNever(() => repo.updateMyProfile(
            nombreArtistico: any(named: 'nombreArtistico'),
            disciplina: any(named: 'disciplina'),
            biografia: any(named: 'biografia'),
            foto: any(named: 'foto'),
            artistId: any(named: 'artistId'),
            ciudad: any(named: 'ciudad'),
            tipoPerfil: any(named: 'tipoPerfil'),
            servicios: any(named: 'servicios'),
            colaboradores: any(named: 'colaboradores'),
            cambiosCuenta: any(named: 'cambiosCuenta'),
          ));
    });

    testWidgets('gestor: arranca con lo guardado y publica con el interruptor', (tester) async {
      await abrir(tester,
          rol: 'gestor',
          perfil: _perfil(
            disciplina: '',
            cuenta: const ContactoCuenta(apellido: 'Díaz', enlaces: {'instagram': 'https://instagram.com/gestora'}),
          ));

      expect(tester.widget<TextFormField>(campo('Instagram')).controller!.text, 'https://instagram.com/gestora');
      final interruptor = find.widgetWithText(SwitchListTile, TextosPerfil.mostrarContactoPublico);
      expect(tester.widget<SwitchListTile>(interruptor).value, isFalse);
      expect(find.text(TextosPerfil.ayudaContactoPublico), findsOneWidget);

      await tester.ensureVisible(interruptor);
      await tester.tap(interruptor);
      await tester.pumpAndSettle();
      expect(tester.widget<SwitchListTile>(interruptor).value, isTrue);
      await guardar(tester);

      final cuenta = cuentaEnviada();
      expect(cuenta['show_public_contact'], isTrue);
      expect(cuenta['instagram_url'], 'https://instagram.com/gestora');
    });

    testWidgets('gestor con el interruptor encendido lo ve encendido', (tester) async {
      await abrir(tester, rol: 'gestor', perfil: _perfil(disciplina: '', cuenta: const ContactoCuenta(apellido: 'Díaz', publico: true)));
      expect(tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value, isTrue);
    });

    testWidgets('V-0035: el artista escribe su teléfono y sus enlaces solo en «Contacto y redes»', (tester) async {
      await abrir(tester,
          perfil: _perfil(cuenta: const ContactoCuenta(apellido: 'Díaz', enlaces: {'instagram': 'https://www.instagram.com/ana'})));

      expect(find.text('Contacto y redes'), findsOneWidget);
      expect(find.text('Tus redes'), findsNothing);
      // Cada campo una sola vez: ya no hay otro Instagram en el perfil artístico
      expect(campo('Instagram'), findsOneWidget);
      expect(campo('YouTube'), findsOneWidget);
      expect(tester.widget<TextFormField>(campo('Instagram')).controller!.text, 'https://www.instagram.com/ana');
      await escribir(tester, 'Teléfono (opcional)', '3001234567');
      await guardar(tester);

      expect(cuentaEnviada(), {
        // V-0035: el artista también guarda su apellido
        'last_name': 'Díaz',
        'phone': '3001234567',
        'website_url': '',
        'instagram_url': 'https://www.instagram.com/ana',
        'facebook_url': '',
        'tiktok_url': '',
        'youtube_url': '',
        'show_public_contact': false,
      });
    });

    testWidgets('músico: una plataforma mal escrita se marca y no se guarda; el contacto ya no está aquí (V-0035)',
        (tester) async {
      await abrir(tester, perfil: _perfil(disciplina: 'Música'));

      Future<void> poner(String campoMusica, String texto) async {
        final f = find.byKey(ValueKey('musica-$campoMusica'));
        await tester.ensureVisible(f);
        await tester.enterText(f, texto);
      }

      for (final viejo in ['booking_email', 'contact_email', 'phone', 'website_url', 'instagram_handle']) {
        expect(find.byKey(ValueKey('musica-$viejo')), findsNothing);
      }
      await poner('spotify_url', 'no es enlace');
      await guardar(tester);

      expect(find.text(TextosPerfil.revisaElEnlace), findsOneWidget);
      verifyNever(() => musicians.saveMyProfile(
            artisticName: any(named: 'artisticName'),
            aggregationType: any(named: 'aggregationType'),
            genreIds: any(named: 'genreIds'),
            existingSlug: any(named: 'existingSlug'),
            enlacesYContacto: any(named: 'enlacesYContacto'),
          ));
    });
  });
}
