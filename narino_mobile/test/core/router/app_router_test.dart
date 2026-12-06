import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:narino_cultura/core/network/api_client.dart';
import 'package:narino_cultura/core/network/session_expiry.dart';
import 'package:narino_cultura/core/providers/user_role_provider.dart';
import 'package:narino_cultura/core/router/app_router.dart';
import 'package:narino_cultura/core/router/permisos_de_ruta.dart';
import 'package:narino_cultura/core/router/main_shell.dart';
import 'package:narino_cultura/core/theme/app_theme.dart';
import 'package:narino_cultura/features/auth/presentation/providers/auth_guard_provider.dart';
import 'package:narino_cultura/features/auctions/domain/auction_model.dart';
import 'package:narino_cultura/features/auth/presentation/screens/verify_email_screen.dart';
import 'package:narino_cultura/features/events/domain/event_model.dart';
import 'package:narino_cultura/features/marketplace/presentation/screens/checkout_screen.dart';
import 'package:narino_cultura/features/musicians/domain/musical_work_model.dart';
import 'package:narino_cultura/features/pilot/presentation/providers/pilot_provider.dart';
import 'package:narino_cultura/shared/widgets/design/design.dart';

import '../../support/cobd_harness.dart';
import '../../support/cobd_http_adapter.dart';
import '../../support/test_helpers.dart';

void main() {
  late CobdHttpAdapter http;

  setUpAll(() => ApiClient.instance.init());

  setUp(() {
    http = CobdHttpAdapter(); // todo responde 404: las pantallas muestran error
    ApiClient.instance.dio.httpClientAdapter = http;
    FlutterSecureStorage.setMockInitialValues({});
  });

  void conSesion() =>
      FlutterSecureStorage.setMockInitialValues({'jwt_access_token': 'tok'});

  Future<GoRouter> abrir(
    WidgetTester tester, {
    bool verificado = true,
    // El artista abre todas las rutas que no son de moderación (V-0035)
    String? rol = 'artista',
  }) async {
    cobdPantalla(tester, ancho: 800, alto: 3000);
    late GoRouter router;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        isEmailVerifiedProvider.overrideWith((ref) async {
          return verificado;
        }),
        currentUserRoleProvider.overrideWith((ref) async => rol),
      ],
      child: Consumer(builder: (context, ref, _) {
        router = ref.watch(appRouterProvider);
        return MaterialApp.router(
            theme: AppTheme.light, routerConfig: router);
      }),
    ));
    await cobdAsentar(tester);
    return router;
  }

  String ruta(GoRouter r) => r.routerDelegate.currentConfiguration.uri.path;

  Future<String> ir(WidgetTester tester, GoRouter r, String destino) async {
    r.go(destino);
    await cobdAsentar(tester, pasos: 12);
    return ruta(r);
  }

  group('redirecciones', () {
    testWidgets('sin sesión arranca en el login', (tester) async {
      final r = await abrir(tester);
      expect(ruta(r), '/login');
    });

    testWidgets('sin sesión las rutas privadas mandan al login',
        (tester) async {
      final r = await abrir(tester);
      expect(await ir(tester, r, '/home'), '/login');
      expect(await ir(tester, r, '/events/5'), '/login');
    });

    testWidgets('sin sesión las rutas públicas se pueden abrir',
        (tester) async {
      final r = await abrir(tester);
      expect(await ir(tester, r, '/register'), '/register');
      expect(await ir(tester, r, '/forgot-password'), '/forgot-password');
      expect(await ir(tester, r, '/reset-password'), '/reset-password');
      r.go('/verify-email-pending', extra: 'ana@correo.co');
      await cobdAsentar(tester, pasos: 12);
      expect(ruta(r), '/verify-email-pending');
      expect(find.text('ana@correo.co'), findsOneWidget);
    });

    testWidgets('la política de privacidad se lee sin sesión', (tester) async {
      final r = await abrir(tester);
      expect(await ir(tester, r, '/privacy-policy'), '/privacy-policy');
      expect(find.text('Política de Privacidad'), findsOneWidget);
    });

    testWidgets('V-0037: los Términos y condiciones se leen sin sesión', (tester) async {
      final r = await abrir(tester);
      expect(await ir(tester, r, '/terminos'), '/terminos');
    });

    testWidgets('la política de privacidad se lee con sesión sin ir al inicio',
        (tester) async {
      conSesion();
      final r = await abrir(tester);
      expect(await ir(tester, r, '/privacy-policy'), '/privacy-policy');
      expect(find.text('Política de Privacidad'), findsOneWidget);
    });

    testWidgets('las pantallas de la prueba piloto se abren con o sin sesión', (tester) async {
      for (final sesion in [false, true]) {
        if (sesion) conSesion();
        final r = await abrir(tester);
        expect(await ir(tester, r, '/piloto/consentimiento'), '/piloto/consentimiento');
        expect(find.textContaining('Esta pantalla es de la prueba piloto'), findsOneWidget);
        expect(await ir(tester, r, '/piloto/cuestionario'), '/piloto/cuestionario');
        // El enlace del QR (aquí el backend responde 404: ofrece el código de respaldo)
        expect(await ir(tester, r, '/piloto/tok-1'), '/piloto/tok-1');
        expect(find.text('Vengo a la prueba piloto'), findsOneWidget);
      }
    });

    testWidgets('la franja del piloto navega con el router de la app', (tester) async {
      final r = await abrir(tester);
      ProviderScope.containerOf(tester.element(find.byType(MaterialApp))).read(pilotNavegarProvider)('/register');
      await cobdAsentar(tester, pasos: 12);
      expect(ruta(r), '/register');
    });

    testWidgets('el enlace del correo de verificación abre la app con o sin sesión', (tester) async {
      for (final sesion in [false, true]) {
        if (sesion) conSesion();
        final r = await abrir(tester);
        expect(await ir(tester, r, '/verify-email'), '/verify-email');
        expect(find.text('Al enlace le falta su código. Ábrelo de nuevo desde el correo.'), findsOneWidget);
        r.go('/verify-email?token=abc');
        await cobdAsentar(tester, pasos: 12);
        expect(ruta(r), '/verify-email');
      }
    });

    testWidgets('6-dic: con la app abierta en el inicio, el enlace que llega de Android abre la verificación', (tester) async {
      conSesion();
      final r = await abrir(tester);
      expect(ruta(r), '/home');
      // Lo que manda Android al tocar el enlace con la app en segundo plano (onNewIntent → pushRouteInformation)
      final mensaje = const JSONMethodCodec().encodeMethodCall(const MethodCall(
          'pushRouteInformation', {'location': 'https://narinocultura.uk/verify-email?token=abc', 'state': null}));
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage('flutter/navigation', mensaje, (_) {});
      await cobdAsentar(tester, pasos: 12);
      expect(ruta(r), '/verify-email');
      expect(find.byType(VerifyEmailScreen), findsOneWidget);
    });

    testWidgets('verify-email-pending sin correo usa texto vacío',
        (tester) async {
      final r = await abrir(tester);
      expect(await ir(tester, r, '/verify-email-pending'),
          '/verify-email-pending');
    });

    testWidgets('con sesión, las rutas públicas mandan al inicio',
        (tester) async {
      conSesion();
      final r = await abrir(tester);
      expect(ruta(r), '/home');
      expect(await ir(tester, r, '/login'), '/home');
      expect(await ir(tester, r, '/register'), '/home');
    });

    testWidgets('con sesión y correo verificado se abre cualquier ruta',
        (tester) async {
      conSesion();
      final r = await abrir(tester);
      expect(await ir(tester, r, '/profile'), '/profile');
      expect(await ir(tester, r, '/marketplace/cart'), '/marketplace/cart');
    });

    group('V-0035: cada ruta saca a quien no tiene el rol y se le dice por qué', () {
      Future<void> sinPermiso(WidgetTester tester, String rol, String destino) async {
        conSesion();
        final r = await abrir(tester, rol: rol);
        final avisos = avisoSinPermiso.value;
        expect(await ir(tester, r, destino), '/home');
        expect(avisoSinPermiso.value, avisos + 1);
      }

      testWidgets('el comprador no publica obras ni abre el panel de ventas', (tester) async {
        await sinPermiso(tester, 'comprador', '/artworks/publish');
      });

      testWidgets('el comprador no propone eventos', (tester) async {
        await sinPermiso(tester, 'comprador', '/events/new');
      });

      testWidgets('el administrador no abre el carrito', (tester) async {
        await sinPermiso(tester, 'admin', '/marketplace/cart');
      });

      testWidgets('el gestor no ve los pagos de artista', (tester) async {
        await sinPermiso(tester, 'gestor', '/profile/payouts');
      });

      testWidgets('el administrador sí edita una obra (modera) y crea eventos', (tester) async {
        conSesion();
        final r = await abrir(tester, rol: 'admin');
        expect(await ir(tester, r, '/events/new'), '/events/new');
        expect(await ir(tester, r, '/profile'), '/profile');
      });
    });

    testWidgets('el retorno del pago (App Link) espera la confirmación de esa orden', (tester) async {
      conSesion();
      final r = await abrir(tester);
      // Wompi agrega `?id=<transacción>` a la dirección de retorno
      expect(await ir(tester, r, '/payment/pending/7?id=01-1531231271-19365'), '/marketplace/checkout');
      expect(r.routerDelegate.currentConfiguration.uri.queryParameters, {'orderId': '7', 'esperando': '1'});
      final checkout = tester.widget<CheckoutScreen>(find.byType(CheckoutScreen));
      expect((checkout.orderId, checkout.esperandoPago), ('7', true));
    });

    testWidgets('con el correo sin verificar solo se ven las secciones '
        'públicas; lo demás cae al catálogo', (tester) async {
      conSesion();
      final r = await abrir(tester, verificado: false);
      expect(await ir(tester, r, '/events'), '/events');
      expect(await ir(tester, r, '/musicians/ana'), '/musicians/ana');
      expect(await ir(tester, r, '/artistic-profile'), '/artistic-profile');
      // Como el resto de la tienda, el retorno del pago se ve sin verificar el correo
      expect(await ir(tester, r, '/payment/pending/7'), '/marketplace/checkout');
      expect(await ir(tester, r, '/profile'), '/catalog');
      expect(await ir(tester, r, '/profile/edit'), '/catalog');
      expect(await ir(tester, r, '/notifications'), '/catalog');
    });

    testWidgets('sin sesión, el login guarda la ruta pedida para volver a ella', (tester) async {
      final r = await abrir(tester);
      expect(await ir(tester, r, '/payment/pending/7?id=01-15'), '/login');
      expect(r.routerDelegate.currentConfiguration.uri.queryParameters, {'desde': '/payment/pending/7?id=01-15'});
      // El inicio es el destino de siempre: no hace falta guardarlo
      await ir(tester, r, '/home');
      expect(r.routerDelegate.currentConfiguration.uri.toString(), '/login');
    });

    testWidgets('con sesión, el login con destino lleva a ese destino', (tester) async {
      conSesion();
      final r = await abrir(tester);
      expect(await ir(tester, r, '/login?desde=%2Fevents%2F5'), '/events/5');
      // Un destino de fuera de la app o una ruta pública no se siguen
      expect(await ir(tester, r, '/login?desde=%2F%2Fotro.com'), '/home');
      expect(await ir(tester, r, '/login?desde=%2Fregister'), '/home');
    });

    testWidgets('al expirar la sesión manda al login sin navegar',
        (tester) async {
      conSesion();
      final r = await abrir(tester);
      expect(ruta(r), '/home');

      FlutterSecureStorage.setMockInitialValues({});
      SessionExpiry.expire();
      await cobdAsentar(tester, pasos: 12);
      expect(ruta(r), '/login');
      expect(find.textContaining('Tu sesión expiró'), findsOneWidget);
    });
  });

  group('cada ruta construye su pantalla', () {
    const rutas = [
      '/artistic-profile',
      '/home',
      '/catalog',
      '/artworks/publish',
      '/profile/my-artworks',
      '/artworks/abc',
      '/artworks/abc/edit',
      '/marketplace',
      '/marketplace/cart',
      '/marketplace/entrega',
      '/marketplace/checkout?orderId=7',
      '/marketplace/payment-result?orderId=7&success=true',
      '/marketplace/payment-result?orderId=7&success=false',
      '/marketplace/payment-result?orderId=7&success=false&antes=2026-12-04T15%3A00%3A00.000Z',
      '/marketplace/purchases',
      '/marketplace/sales',
      '/marketplace/favorites',
      '/marketplace/order/7',
      '/auctions',
      '/auctions/new',
      '/auctions/history',
      '/auctions/9',
      '/events',
      '/events/new',
      '/events/3',
      '/chatbot',
      '/musicians',
      '/musicians/works/publish',
      '/musicians/ana',
      '/music-discovery',
      '/notifications',
      '/profile',
      '/profile/edit',
      '/profile/following',
      '/profile/password',
      '/profile/delete-account',
      '/profile/portfolio',
      '/profile/payouts',
      '/profile/payout-account',
      '/profile/shipping',
      '/profile/addresses',
      '/profile/addresses/form',
      '/profile/stats',
      '/profile/privacy',
      '/terminos',
      '/aceptar-terminos',
      '/artistas/5',
      '/artists',
    ];

    for (final destino in rutas) {
      testWidgets(destino, (tester) async {
        conSesion();
        final r = await abrir(tester);
        expect(await ir(tester, r, destino), Uri.parse(destino).path);
      });
    }

    testWidgets('editar una obra musical recibe la obra por extra', (tester) async {
      conSesion();
      final r = await abrir(tester);
      r.go('/musicians/works/w1/edit',
          extra: MusicalWorkModel(
              id: 'w1', title: 'Mi obra', createdAt: DateTime(2025, 1, 1)));
      await cobdAsentar(tester, pasos: 12);
      expect(ruta(r), '/musicians/works/w1/edit');
    });

    testWidgets('editar una subasta recibe la subasta por extra', (tester) async {
      conSesion();
      final r = await abrir(tester);
      r.go('/auctions/a1/edit',
          extra: AuctionModel(
            id: 'a1',
            obraId: 'o1',
            obraTitulo: 'Obra',
            artistaNombre: 'Ana',
            imagenUrl: null,
            precioBase: 1000,
            precioActual: 1000,
            totalPujas: 0,
            fechaInicio: DateTime(2030, 1, 1),
            fechaCierre: DateTime(2030, 1, 8),
            estado: 'pendiente',
            ganadorNombre: null,
            ultimasPujas: const [],
          ));
      await cobdAsentar(tester, pasos: 12);
      expect(ruta(r), '/auctions/a1/edit');
    });

    testWidgets('editar una subasta sin la subasta vuelve a Subastas',
        (tester) async {
      conSesion();
      final r = await abrir(tester);
      expect(await ir(tester, r, '/auctions/a1/edit'), '/auctions');
    });

    testWidgets('editar un evento recibe el evento por extra', (tester) async {
      conSesion();
      final r = await abrir(tester);
      r.go('/events/e1/edit',
          extra: EventModel(
            id: 'e1',
            nombre: 'Noche de Sones',
            tipo: 'concierto',
            fecha: DateTime(2030, 1, 1, 19),
            lugar: 'Teatro Imperial',
            artistasRelacionados: const [],
            esDestacado: false,
            esPasado: false,
            estaSuscrito: false,
            publicado: false,
          ));
      await cobdAsentar(tester, pasos: 12);
      expect(ruta(r), '/events/e1/edit');
    });

    testWidgets('editar un evento sin el evento vuelve a Eventos',
        (tester) async {
      conSesion();
      final r = await abrir(tester);
      expect(await ir(tester, r, '/events/e1/edit'), '/events');
    });

    testWidgets('editar una obra musical sin la obra vuelve a Músicos',
        (tester) async {
      conSesion();
      final r = await abrir(tester);
      expect(await ir(tester, r, '/musicians/works/w1/edit'), '/musicians');
    });

    testWidgets('el detalle de obra recibe la obra por extra', (tester) async {
      conSesion();
      final r = await abrir(tester);
      r.go('/artworks/test-id', extra: testArtwork(titulo: 'Mi obra'));
      await cobdAsentar(tester, pasos: 12);
      expect(ruta(r), '/artworks/test-id');
    });
  });

  group('MainShell', () {
    testWidgets('marca la pestaña según la ubicación y navega al tocar otra',
        (tester) async {
      conSesion();
      final r = await abrir(tester);
      expect(find.byType(MainShell), findsOneWidget);

      await tester.tap(find.descendant(of: find.byType(NcTabBar), matching: find.text('Eventos')));
      await cobdAsentar(tester, pasos: 12);
      expect(ruta(r), '/events');

      // Tocar la pestaña activa no navega de nuevo.
      await tester.tap(find.descendant(of: find.byType(NcTabBar), matching: find.text('Eventos')));
      await cobdAsentar(tester);
      expect(ruta(r), '/events');

      await tester.tap(find.descendant(of: find.byType(NcTabBar), matching: find.text('Perfil')));
      await cobdAsentar(tester, pasos: 12);
      expect(ruta(r), '/profile');
    });

    testWidgets('V-0033 y V-0036: la barra es Inicio · Catálogo · Creadores · Tienda · Eventos · Perfil, y cada ruta vieja abre su pestaña',
        (tester) async {
      conSesion();
      final r = await abrir(tester);
      final barra = find.byType(NcTabBar);
      expect(
        [for (final t in tester.widget<NcTabBar>(barra).items) t.label],
        ['Inicio', 'Catálogo', 'Creadores', 'Tienda', 'Eventos', 'Perfil'],
      );
      int marcada() => tester.widget<NcTabBar>(barra).currentIndex;
      for (final (ruta, pestana, interna) in [
        ('/artists', 2, 'Artistas'),
        ('/musicians', 2, 'Músicos'),
        ('/marketplace', 3, 'Tienda'),
        ('/auctions', 3, 'Subastas'),
      ]) {
        await ir(tester, r, ruta);
        expect(marcada(), pestana, reason: ruta);
        final tabs = tester.widget<TabBar>(find.byType(TabBar));
        final indice = DefaultTabController.of(tester.element(find.byType(TabBar))).index;
        expect((tabs.tabs[indice] as Tab).text, interna, reason: ruta);
      }
    });

    testWidgets('V-0033: las pestañas internas cambian de pantalla sin salir de su pestaña de la barra', (tester) async {
      conSesion();
      final r = await abrir(tester);
      await ir(tester, r, '/marketplace');
      await tester.tap(find.descendant(of: find.byType(TabBar), matching: find.text('Subastas')));
      await cobdAsentar(tester, pasos: 12);
      expect(ruta(r), '/auctions');
      expect(tester.widget<NcTabBar>(find.byType(NcTabBar)).currentIndex, 3);
      // Tocar la pestaña en la que ya está no navega
      await tester.tap(find.descendant(of: find.byType(TabBar), matching: find.text('Subastas')));
      await cobdAsentar(tester);
      expect(ruta(r), '/auctions');

      await tester.tap(find.descendant(of: find.byType(NcTabBar), matching: find.text('Creadores')));
      await cobdAsentar(tester, pasos: 12);
      await tester.tap(find.descendant(of: find.byType(TabBar), matching: find.text('Músicos')));
      await cobdAsentar(tester, pasos: 12);
      expect(ruta(r), '/musicians');
      expect(tester.widget<NcTabBar>(find.byType(NcTabBar)).currentIndex, 2);
      // «Descubre tu sonido» queda a mano en Músicos (T4 del piloto)
      expect(find.text('Descubre tu sonido'), findsOneWidget);
    });

    testWidgets('una ruta que no es pestaña conserva la selección',
        (tester) async {
      conSesion();
      final r = await abrir(tester);
      await ir(tester, r, '/notifications');
      expect(find.byType(MainShell), findsOneWidget);
    });

    testWidgets('el scroll de la pestaña funciona sin romper',
        (tester) async {
      conSesion();
      final r = await abrir(tester);
      await ir(tester, r, '/events');
      final lista = find.byType(Scrollable).first;
      await tester.drag(lista, const Offset(0, -300));
      await cobdAsentar(tester);
      expect(find.byType(MainShell), findsOneWidget);
    });
  });

  group('destinoTrasLogin', () {
    test('acepta las rutas de la app con su consulta', () {
      expect(destinoTrasLogin('/events/5'), '/events/5');
      expect(destinoTrasLogin('/payment/pending/7?id=01-15'), '/payment/pending/7?id=01-15');
    });

    test('rechaza lo que no es una ruta de la app, el inicio, y las públicas', () {
      const rechazados = [
        null, '', 'events/5', 'https://otro.com/x', '//otro.com', '/home', '/login', '/register',
        '/reset-password?token=t',
      ];
      for (final desde in rechazados) {
        expect(destinoTrasLogin(desde), isNull, reason: '$desde');
      }
    });
  });
}
