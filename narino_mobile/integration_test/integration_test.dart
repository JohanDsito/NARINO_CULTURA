// PRUEBAS DE INTEGRACIÓN MO-IN-01 a MO-IN-16
// Backend: SOLO local (nunca producción), con `seed_demo`. Ver integration_test/README.md.
//
//   flutter test integration_test/integration_test.dart -d <dispositivo> \
//     --dart-define=API_BASE_URL=http://127.0.0.1:8000 \
//     --dart-define=TEST_EMAIL=comprador@demo.test \
//     --dart-define=TEST_PASSWORD=Demo1234!
//
// API_BASE_URL es obligatoria: sin ella, o si apunta a producción, la suite aborta.
// Las credenciales llegan por --dart-define; nunca se escriben aquí.

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:narino_cultura/bootstrap.dart';
import 'package:narino_cultura/core/utils/storage_utils.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/artwork_detail_screen.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen/artwork_card.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen/artwork_favorite_button.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen/catalog_search_field.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen/category_chip.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen/category_chips.dart';
import 'package:narino_cultura/features/auctions/presentation/screens/auctions_screen.dart';
import 'package:narino_cultura/features/auth/presentation/screens/login_screen.dart';
import 'package:narino_cultura/features/auth/presentation/screens/register_screen.dart';
import 'package:narino_cultura/features/legal/presentation/widgets/casilla_legal.dart';
import 'package:narino_cultura/features/auth/presentation/screens/verify_email_pending_screen.dart';
import 'package:narino_cultura/features/events/presentation/screens/event_detail_screen.dart';
import 'package:narino_cultura/features/events/presentation/screens/events_screen.dart';
import 'package:narino_cultura/features/events/presentation/widgets/eventos_ui.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen.dart';
import 'package:narino_cultura/features/marketplace/presentation/screens/cart_screen.dart';
import 'package:narino_cultura/features/marketplace/presentation/screens/marketplace_screen.dart';
import 'package:narino_cultura/features/notifications/presentation/screens/notifications_screen.dart';
import 'package:narino_cultura/features/profile/presentation/screens/my_profile_screen.dart';
import 'package:narino_cultura/features/profile/presentation/screens/my_profile_screen/profile_logout_footer.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';

import 'support/api_de_prueba.dart';
import 'support/app_de_prueba.dart';
import 'support/datos_demo.dart';
import 'support/entorno_pruebas.dart';
import 'support/espera.dart';

const _email = String.fromEnvironment('TEST_EMAIL', defaultValue: '');
const _password = String.fromEnvironment('TEST_PASSWORD', defaultValue: '');

final _login = find.byType(LoginScreen);
final _inicio = find.byType(HomeScreen);
final _catalogo = find.byType(CatalogScreen);

/// El campo de texto con la etiqueta [etiqueta] dentro de [pantalla]. Durante
/// la transición entre login y registro las dos pantallas están en el árbol y
/// las dos tienen «Correo electrónico».
Finder _campo(Finder pantalla, String etiqueta) => find.descendant(
      of: pantalla,
      matching: find.widgetWithText(TextFormField, etiqueta),
    );

/// La tarjeta del catálogo que muestra la obra [titulo].
Finder _tarjeta(String titulo) => find.ancestor(
      of: find.text(titulo),
      matching: find.byType(CatalogArtworkCard),
    );

/// El corazón de la tarjeta de [titulo], con el ícono [icono].
Finder _corazon(String titulo, IconData icono) => find.descendant(
      of: find.descendant(
        of: _tarjeta(titulo),
        matching: find.byType(ArtworkFavoriteButton),
      ),
      matching: find.byIcon(icono),
    );

/// Abre el catálogo ya con sesión y espera sus primeras obras. El contador, el
/// buscador y los chips están arriba: se usan antes de desplazarse.
Future<void> _abrirCatalogo(WidgetTester tester) async {
  await AppDePrueba.abrir(tester, _inicio);
  await AppDePrueba.irA(tester, 'Catálogo', _catalogo);
  await Espera.hasta(tester, find.byType(CatalogArtworkCard));
}

/// Baja hasta la obra de demostración: es la más antigua y queda al final de
/// la grilla, fuera de lo que se construye al abrir.
Future<void> _irALaObra(WidgetTester tester) => AppDePrueba.desplazarHasta(
    tester, find.text(DatosDemo.obraVolcan), _catalogo);

/// Abre el detalle de la obra de demostración desde el catálogo.
Future<void> _abrirDetalleDeLaObra(WidgetTester tester) async {
  await _abrirCatalogo(tester);
  await _irALaObra(tester);
  await AppDePrueba.tocar(tester, _tarjeta(DatosDemo.obraVolcan));
  await Espera.hasta(tester, find.byType(ArtworkDetailScreen));
}

void main() {
  EntornoPruebas.exigirEntornoSeguro();
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  // Una sola vez: ApiClient no admite inicializarse dos veces (llamar a main()
  // en cada prueba fallaba con LateInitializationError).
  setUpAll(prepararArranque);

  // ── Grupo 1: Autenticación (sin sesión) ─────────────────────────────────────

  group('Autenticación', () {
    setUp(StorageUtils.clearTokens);

    testWidgets('MO-IN-01: Login exitoso con credenciales válidas',
        (tester) async {
      await AppDePrueba.abrir(tester, _login);
      expect(find.text('Iniciar sesión'), findsWidgets);

      await tester.enterText(_campo(_login, 'Correo electrónico'), _email);
      await tester.enterText(_campo(_login, 'Contraseña'), _password);
      await AppDePrueba.tocar(
          tester, find.widgetWithText(NcPrimaryButton, 'Iniciar sesión'));

      // Un comprador entra al inicio, con la sesión guardada
      await Espera.hasta(tester, _inicio);
      expect(await StorageUtils.hasToken(), isTrue);
      debugPrint('✅ MO-IN-01 pasó');
    });

    testWidgets(
        'MO-IN-02: Login fallido con credenciales incorrectas muestra error',
        (tester) async {
      await AppDePrueba.abrir(tester, _login);

      await tester.enterText(
          _campo(_login, 'Correo electrónico'), 'noexiste@demo.test');
      await tester.enterText(_campo(_login, 'Contraseña'), 'NoEsLaClave123!');
      await AppDePrueba.tocar(
          tester, find.widgetWithText(NcPrimaryButton, 'Iniciar sesión'));

      await Espera.hasta(
          tester, find.textContaining('Correo o contraseña incorrectos'));
      expect(_login, findsOneWidget);
      expect(await StorageUtils.hasToken(), isFalse);
      debugPrint('✅ MO-IN-02 pasó');
    });

    testWidgets(
      'MO-IN-03: Registro de un usuario nuevo pide verificar el correo',
      (tester) async {
        await AppDePrueba.abrir(tester, _login);
        await AppDePrueba.tocar(tester, find.text('Regístrate'));
        final registro = find.byType(RegisterScreen);
        await Espera.hasta(tester, registro);
        await Espera.hastaQueNo(tester, _login);

        // Correo único para no chocar con una corrida anterior
        final correo =
            'prueba${DateTime.now().millisecondsSinceEpoch}@demo.test';
        await AppDePrueba.tocar(tester, find.text('Descubrir y comprar'));
        await tester.enterText(_campo(registro, 'Nombre'), 'Usuaria');
        await tester.enterText(_campo(registro, 'Apellido'), 'De Prueba');
        await tester.enterText(_campo(registro, 'Correo electrónico'), correo);
        await tester.enterText(
            _campo(registro, 'Contraseña'), 'Narino#2026Prueba');
        await tester.enterText(
            _campo(registro, 'Confirmar contraseña'), 'Narino#2026Prueba');
        // V-0037 (G): la privacidad y los Términos, cada uno con su casilla
        await AppDePrueba.tocar(tester, find.descendant(of: find.byType(CasillaLegal).first, matching: find.byType(Checkbox)));
        await AppDePrueba.tocar(tester, find.descendant(of: find.byType(CasillaLegal).last, matching: find.byType(Checkbox)));
        await AppDePrueba.tocar(
            tester, find.widgetWithText(NcPrimaryButton, 'Crear cuenta'));

        // La cuenta queda creada y la app pide confirmar el correo
        final verificacion = find.byType(VerifyEmailPendingScreen);
        await Espera.hasta(tester, verificacion);
        expect(
          find.descendant(of: verificacion, matching: find.text(correo)),
          findsOneWidget,
        );
        debugPrint('✅ MO-IN-03 pasó');
      },
      // Crea un usuario real: solo contra un backend local (guarda de seguridad)
      skip: !EntornoPruebas.esBackendLocal,
    );
  });

  // ── Grupo 2: Funcionalidades (con sesión de comprador) ──────────────────────

  group('Funcionalidades autenticadas', () {
    late String obraId;

    setUpAll(() async {
      await ApiDePrueba.iniciarSesion(_email, _password);
      obraId = await ApiDePrueba.idDeObra(DatosDemo.obraVolcan);
    });

    // Cada prueba empieza con el carrito y los favoritos vacíos
    setUp(ApiDePrueba.limpiarCarritoYFavoritos);

    testWidgets('MO-IN-04: Catálogo de obras carga resultados del backend',
        (tester) async {
      await _abrirCatalogo(tester);

      expect(find.text('Catálogo de Obras'), findsOneWidget);
      // El contador viene del backend: al menos las obras públicas de seed_demo
      final contador = find.textContaining(RegExp(r'^\d+ obras$'));
      await Espera.hasta(tester, contador);
      final total =
          int.parse(tester.widget<Text>(contador).data!.split(' ').first);
      expect(total, greaterThanOrEqualTo(DatosDemo.obrasPublicas));
      await _irALaObra(tester);
      expect(find.text(DatosDemo.obraVolcan), findsOneWidget);
      debugPrint('✅ MO-IN-04 pasó');
    });

    testWidgets('MO-IN-05: Búsqueda en catálogo filtra por texto',
        (tester) async {
      await _abrirCatalogo(tester);
      expect(find.byType(CatalogArtworkCard), findsWidgets);

      await tester.enterText(
        find.descendant(
          of: find.byType(CatalogSearchField),
          matching: find.byType(TextField),
        ),
        'Galeras',
      );

      // Solo queda la obra que coincide: una tarjeta, la del volcán
      await Espera.hasta(tester, find.text('1 obra'));
      await Espera.hastaQue(
        tester,
        () => find.byType(CatalogArtworkCard).evaluate().length == 1,
        descripcion: () => 'quede una sola tarjeta',
      );
      expect(_tarjeta(DatosDemo.obraVolcan), findsOneWidget);
      expect(find.text(DatosDemo.obraLaguna), findsNothing);
      debugPrint('✅ MO-IN-05 pasó');
    });

    testWidgets('MO-IN-06: Filtro por categoría actualiza el listado',
        (tester) async {
      await _abrirCatalogo(tester);
      // Las migraciones crean varias categorías: la de las obras de demostración
      // puede quedar a la derecha de la fila de chips, fuera de la vista
      final chip = find.widgetWithText(CategoryChip, DatosDemo.categoria);
      await Espera.hasta(tester, find.byType(CategoryChip));
      await AppDePrueba.desplazarHasta(
        tester,
        chip,
        find.byType(CategoryChips),
        eje: AxisDirection.right,
      );
      expect(tester.widget<CategoryChip>(chip).selected, isFalse);

      await AppDePrueba.tocar(tester, chip);

      // El chip queda marcado y el listado se vuelve a pedir con la categoría
      await Espera.hastaQue(
        tester,
        () => tester.widget<CategoryChip>(chip).selected,
        descripcion: () => 'quede marcada la categoría',
      );
      await Espera.hasta(tester, find.byType(CatalogArtworkCard));
      await _irALaObra(tester);
      debugPrint('✅ MO-IN-06 pasó');
    });

    testWidgets('MO-IN-07: Detalle de obra es accesible desde el catálogo',
        (tester) async {
      await _abrirDetalleDeLaObra(tester);

      expect(find.text(DatosDemo.obraVolcan), findsWidgets);
      await Espera.hasta(
          tester, find.widgetWithText(NcPrimaryButton, 'Agregar al carrito'));
      debugPrint('✅ MO-IN-07 pasó');
    });

    testWidgets('MO-IN-08: Marcar y desmarcar favorito en una obra',
        (tester) async {
      await _abrirCatalogo(tester);
      await _irALaObra(tester);
      final vacio =
          _corazon(DatosDemo.obraVolcan, Icons.favorite_border_rounded);
      final lleno = _corazon(DatosDemo.obraVolcan, Icons.favorite_rounded);
      await Espera.hasta(tester, vacio);

      await AppDePrueba.tocar(tester, vacio);
      await Espera.hasta(tester, lleno);
      expect(await ApiDePrueba.esFavorita(obraId), isTrue);

      await AppDePrueba.tocar(tester, lleno);
      await Espera.hasta(tester, vacio);
      expect(await ApiDePrueba.esFavorita(obraId), isFalse);
      debugPrint('✅ MO-IN-08 pasó');
    });

    testWidgets('MO-IN-09: Agregar obra al carrito desde el detalle',
        (tester) async {
      await _abrirDetalleDeLaObra(tester);
      final agregar =
          find.widgetWithText(NcPrimaryButton, 'Agregar al carrito');
      await Espera.hasta(tester, agregar);

      await AppDePrueba.tocar(tester, agregar);

      await Espera.hasta(tester, find.text('¡Agregada a tu carrito!'));
      await Espera.hasta(tester, find.text('Ya está en tu carrito · Ver'));
      expect(await ApiDePrueba.estaEnElCarrito(obraId), isTrue);
      debugPrint('✅ MO-IN-09 pasó');
    });

    testWidgets('MO-IN-10: Carrito de compras es accesible desde la Tienda',
        (tester) async {
      await ApiDePrueba.agregarAlCarrito(obraId);
      await AppDePrueba.abrir(tester, _inicio);
      await AppDePrueba.irA(tester, 'Tienda', find.byType(MarketplaceScreen));

      await AppDePrueba.tocar(
        tester,
        find.descendant(
          of: find.byType(MarketplaceScreen),
          matching: find.byTooltip('Carrito'),
        ),
      );
      await Espera.hasta(tester, find.byType(CartScreen));
      await Espera.hasta(tester, find.text(DatosDemo.obraVolcan));
      expect(find.text('Continuar al pago'), findsOneWidget);

      // Quitar la obra deja el carrito vacío, también en el backend
      await AppDePrueba.tocar(tester, find.byTooltip('Quitar del carrito'));
      await Espera.hasta(tester, find.text('Tu carrito está vacío'));
      expect(await ApiDePrueba.estaEnElCarrito(obraId), isFalse);
      debugPrint('✅ MO-IN-10 pasó');
    });

    testWidgets(
        'MO-IN-11: Listado de eventos culturales carga desde el backend',
        (tester) async {
      await AppDePrueba.abrir(tester, _inicio);
      await AppDePrueba.irA(tester, 'Eventos', find.byType(EventsScreen));

      await AppDePrueba.tocar(tester, find.byTooltip('Ver como lista'));
      await Espera.hasta(tester, find.text(DatosDemo.evento));
      debugPrint('✅ MO-IN-11 pasó');
    });

    testWidgets('MO-IN-12: Detalle de evento es accesible desde la agenda',
        (tester) async {
      await AppDePrueba.abrir(tester, _inicio);
      await AppDePrueba.irA(tester, 'Eventos', find.byType(EventsScreen));
      await AppDePrueba.tocar(tester, find.byTooltip('Ver como lista'));
      final tarjeta = find.ancestor(
        of: find.text(DatosDemo.evento),
        matching: find.byType(EventoCard),
      );
      await Espera.hasta(tester, tarjeta);

      await AppDePrueba.tocar(tester, tarjeta);

      await Espera.hasta(tester, find.byType(EventDetailScreen));
      await Espera.hasta(tester, find.textContaining(DatosDemo.lugarEvento));
      debugPrint('✅ MO-IN-12 pasó');
    });

    testWidgets('MO-IN-13: Listado de subastas activas carga desde el backend',
        (tester) async {
      await AppDePrueba.abrir(tester, _inicio);
      await AppDePrueba.irA(tester, 'Subastas', find.byType(AuctionsScreen));

      await Espera.hasta(tester, find.text(DatosDemo.obraSubasta));
      expect(find.text('No hay subastas en este momento'), findsNothing);
      debugPrint('✅ MO-IN-13 pasó');
    });

    testWidgets('MO-IN-14: Perfil propio muestra el rol y la actividad',
        (tester) async {
      await AppDePrueba.abrir(tester, _inicio);
      await AppDePrueba.irA(tester, 'Perfil', find.byType(MyProfileScreen));

      await Espera.hasta(tester, find.text('Comprador'));
      await Espera.hasta(tester, find.text('Mis compras'));
      debugPrint('✅ MO-IN-14 pasó');
    });

    testWidgets('MO-IN-15: Centro de notificaciones es accesible',
        (tester) async {
      await AppDePrueba.abrir(tester, _inicio);

      await AppDePrueba.tocar(tester, find.byTooltip('Notificaciones'));

      await Espera.hasta(tester, find.byType(NotificationsScreen));
      debugPrint('✅ MO-IN-15 pasó');
    });

    // Va al final: cierra la sesión que usan las demás
    testWidgets('MO-IN-16: Cierre de sesión regresa a la pantalla de login',
        (tester) async {
      await AppDePrueba.abrir(tester, _inicio);
      final perfil = find.byType(MyProfileScreen);
      await AppDePrueba.irA(tester, 'Perfil', perfil);
      final cerrar = find.descendant(
        of: find.byType(ProfileLogoutFooter),
        matching: find.text('Cerrar sesión'),
      );
      await Espera.hasta(tester, find.text('Mis compras'));
      await AppDePrueba.desplazarHasta(tester, cerrar, perfil);

      await AppDePrueba.tocar(tester, cerrar);
      await Espera.hasta(tester, find.text('¿Cerrar sesión?'));
      await AppDePrueba.tocar(
        tester,
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text('Cerrar sesión'),
        ),
      );

      await Espera.hasta(tester, _login);
      expect(await StorageUtils.hasToken(), isFalse);
      debugPrint('✅ MO-IN-16 pasó');
    });
  });
}
