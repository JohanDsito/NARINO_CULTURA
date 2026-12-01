// MO-CONN-02 (evidencia V-0017, no se sube al repo): la app en una red tipo 2G (GPRS). El tráfico del teléfono al
// backend local pasa por evidencias/v14/mo_conn_02/proxy_lento.py (~50 kbps y ~500 ms de latencia por ráfaga).

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:narino_cultura/bootstrap.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen/artwork_card.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen/artwork_favorite_button.dart';
import 'package:narino_cultura/features/artworks/presentation/screens/catalog_screen/catalog_skeleton_card.dart';
import 'package:narino_cultura/features/home/presentation/screens/home_screen.dart';

import 'support/api_de_prueba.dart';
import 'support/app_de_prueba.dart';
import 'support/entorno_pruebas.dart';
import 'support/espera.dart';

const _email = String.fromEnvironment('TEST_EMAIL');
const _password = String.fromEnvironment('TEST_PASSWORD');
const _tope = Duration(seconds: 60);

void main() {
  EntornoPruebas.exigirEntornoSeguro();
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await prepararArranque();
    await ApiDePrueba.iniciarSesion(_email, _password);
    await ApiDePrueba.limpiarCarritoYFavoritos();
  });

  testWidgets('MO-CONN-02: catálogo y favorito en red 2G', (tester) async {
    await AppDePrueba.abrir(tester, find.byType(HomeScreen));

    final catalogo = find.byType(CatalogScreen);
    final reloj = Stopwatch()..start();
    await AppDePrueba.irA(tester, 'Catálogo', catalogo);
    var vioEsqueleto = false;
    await Espera.hastaQue(
      tester,
      () {
        vioEsqueleto |= find.byType(CatalogSkeletonCard).evaluate().isNotEmpty;
        return find.byType(CatalogArtworkCard).evaluate().isNotEmpty;
      },
      descripcion: () => 'llegue la primera obra del catálogo',
      tope: _tope,
    );
    final msCatalogo = reloj.elapsedMilliseconds;
    debugPrint('MO-CONN-02 catálogo: primera obra a los $msCatalogo ms; esqueletos visibles mientras cargaba: $vioEsqueleto');
    expect(vioEsqueleto, isTrue, reason: 'Mientras carga debe verse el esqueleto');
    expect(msCatalogo, lessThanOrEqualTo(30000));

    final corazon = find.descendant(
      of: find.byType(ArtworkFavoriteButton).first,
      matching: find.byIcon(Icons.favorite_border_rounded),
    );
    await Espera.hasta(tester, corazon, tope: _tope);
    final relojFavorito = Stopwatch()..start();
    await AppDePrueba.tocar(tester, corazon);
    await Espera.hasta(
      tester,
      find.descendant(
        of: find.byType(ArtworkFavoriteButton).first,
        matching: find.byIcon(Icons.favorite_rounded),
      ),
      tope: _tope,
    );
    debugPrint('MO-CONN-02 favorito: se marcó en pantalla a los ${relojFavorito.elapsedMilliseconds} ms');
    // Que el backend también lo guardó, a pesar de la red lenta
    final obraId = await ApiDePrueba.idDeObra('Santuario de Las Lajas E2E');
    var guardado = false;
    while (!guardado && relojFavorito.elapsed < _tope) {
      guardado = await ApiDePrueba.esFavorita(obraId);
      await tester.pump(const Duration(milliseconds: 200));
    }
    debugPrint('MO-CONN-02 favorito: guardado en el backend: $guardado a los ${relojFavorito.elapsedMilliseconds} ms');
    expect(guardado, isTrue);
    await ApiDePrueba.limpiarCarritoYFavoritos();
  });
}
