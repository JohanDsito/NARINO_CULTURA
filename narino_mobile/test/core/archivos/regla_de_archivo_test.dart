import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/archivos/regla_de_archivo.dart';
import 'package:narino_cultura/core/constants/limites.dart';

import '../../support/firmas_archivo.dart';

void main() {
  const mb = 1024 * 1024;
  const imagen = [ReglaDeArchivo.imagen];

  test('una foto válida de cada formato pasa, hasta su tope justo', () {
    for (final firma in [firmaJpeg, firmaPng, firmaWebp, firmaHeic]) {
      expect(ReglaDeArchivo.errorDe(archivoCon(firma, 10 * mb), imagen), isNull);
    }
  });

  test('con una sola regla, lo que pasa el tope se rechaza por el peso, sea lo que sea', () {
    expect(ReglaDeArchivo.errorDe(archivoCon(firmaPng, 10 * mb + 1), imagen), 'La imagen no puede pesar más de 10 MB.');
    expect(ReglaDeArchivo.errorDe(archivoCon(firmaGif, 5 * mb + 1), const [ReglaDeArchivo.afiche]),
        'El afiche no puede pesar más de 5 MB.');
  });

  test('otro formato se rechaza con el mensaje de la regla', () {
    expect(ReglaDeArchivo.errorDe(archivoCon(firmaGif), imagen), 'La imagen debe ser JPEG, PNG, WebP o HEIC.');
    expect(ReglaDeArchivo.errorDe(archivoCon(firmaMp4), const [ReglaDeArchivo.afiche]),
        'El afiche debe ser una imagen JPEG, PNG, WebP o HEIC.');
  });

  test('con varias reglas, primero el tipo y luego su tope; mensajeTipo dice qué se admite', () {
    const reglas = [ReglaDeArchivo.imagen, ReglaDeArchivo.video];
    expect(ReglaDeArchivo.errorDe(archivoCon(firmaMp4, 20 * mb), reglas), isNull);
    expect(ReglaDeArchivo.errorDe(archivoCon(firmaJpeg, 20 * mb), reglas), 'La imagen no puede pesar más de 10 MB.');
    expect(ReglaDeArchivo.errorDe(archivoCon(firmaGif, 60 * mb), reglas,
            mensajeTipo: Limites.subidaMensajeTipoPortafolio),
        Limites.subidaMensajeTipoPortafolio);
    // Sin mensajeTipo, el de la primera regla
    expect(ReglaDeArchivo.errorDe(archivoCon(firmaGif), reglas), Limites.subidaMensajeTipoImagen);
  });

  test('las reglas toman sus topes y textos de Limites (la misma tabla de la web)', () {
    expect(
      [ReglaDeArchivo.imagen, ReglaDeArchivo.afiche, ReglaDeArchivo.video].map((r) => (r.tipos, r.topeMb)),
      [
        (Limites.subidaTiposImagen, Limites.subidaTopeImagenMb),
        (Limites.subidaTiposImagen, Limites.subidaTopeAficheMb),
        (Limites.subidaTiposVideo, Limites.subidaTopeVideoMb),
      ],
    );
    expect(ReglaDeArchivo.video.mensajeTope, Limites.subidaMensajeTopeVideo);
  });
}
