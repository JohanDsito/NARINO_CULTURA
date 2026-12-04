import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
// `assetManifest` es la puerta que google_fonts deja abierta para pruebas
// (@visibleForTesting): sirve para decirle dónde están las fuentes empacadas.
import 'package:google_fonts/src/google_fonts_base.dart' as gf;

/// Familias que usa la app (google_fonts nombra cada peso por separado).
const _familias = [
  'Inter_300',
  'Inter_regular',
  'Inter_500',
  'Inter_600',
  'Inter_700',
  'Inter_800',
  'Inter_300italic',
];

/// Nombres con que google_fonts busca cada variante de Inter entre los assets.
const _archivosInter = [
  'Inter-Thin',
  'Inter-ExtraLight',
  'Inter-Light',
  'Inter-Regular',
  'Inter-Medium',
  'Inter-SemiBold',
  'Inter-Bold',
  'Inter-ExtraBold',
  'Inter-Black',
  'Inter-ThinItalic',
  'Inter-ExtraLightItalic',
  'Inter-LightItalic',
  'Inter-Italic',
  'Inter-MediumItalic',
  'Inter-SemiBoldItalic',
  'Inter-BoldItalic',
  'Inter-ExtraBoldItalic',
  'Inter-BlackItalic',
];

const _carpetaFuentes = 'fuentes_de_prueba/';

/// Carga Inter (la fuente real de la app, licencia OFL en `test/fonts`) en
/// lugar de Ahem, cuyos glifos miden 1 em de ancho y provocan desbordes que no
/// existen en el teléfono. `test/flutter_test_config.dart` lo hace para toda
/// la suite.
Future<void> cargarFuentesReales() async {
  final datos = _leerInter();
  for (final familia in _familias) {
    final cargador = FontLoader(familia)..addFont(Future.value(datos));
    await cargador.load();
  }
}

ByteData _leerInter() {
  final bytes = File('test/fonts/Inter.ttf').readAsBytesSync();
  return ByteData.view(Uint8List.fromList(bytes).buffer);
}

/// Las pruebas no tocan la red para las fuentes: google_fonts las encuentra
/// como si estuvieran empacadas en la app y se las sirve el archivo local
/// `test/fonts/Inter.ttf`.
///
/// Sin esto, la primera vez que un texto usa una variante, google_fonts intenta
/// bajarla de fonts.gstatic.com; si falla, lanza una excepción que nadie
/// atrapa y que, según el momento, tumba una prueba cualquiera (p. ej. las que
/// corren con el reloj real). Con `allowRuntimeFetching` en `false` cualquier
/// fuente que no esté en el manifiesto falla de inmediato y a la vista.
void servirFuentesSinRed() {
  GoogleFonts.config.allowRuntimeFetching = false;
  gf.assetManifest = _ManifiestoDeFuentes();

  final datos = _leerInter();
  final mensajero = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  mensajero.setMockMessageHandler('flutter/assets', (mensaje) async {
    final clave = Uri.decodeFull(utf8.decode(mensaje!.buffer
        .asUint8List(mensaje.offsetInBytes, mensaje.lengthInBytes)));
    if (clave.startsWith(_carpetaFuentes)) return datos;
    // Los demás assets (imágenes, certificados) los sirve el motor de pruebas.
    return mensajero.delegate.send('flutter/assets', mensaje);
  });
}

class _ManifiestoDeFuentes implements AssetManifest {
  @override
  List<String> listAssets() =>
      [for (final f in _archivosInter) '$_carpetaFuentes$f.ttf'];

  @override
  List<AssetMetadata> getAssetVariants(String key) => const [];
}
