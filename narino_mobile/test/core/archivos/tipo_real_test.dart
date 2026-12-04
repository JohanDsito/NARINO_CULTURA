import 'package:flutter_test/flutter_test.dart';
import 'package:narino_cultura/core/archivos/tipo_real.dart';

import '../../support/firmas_archivo.dart';

void main() {
  test('reconoce cada foto y cada video por sus primeros bytes, como el backend', () {
    final tipos = {
      for (final (nombre, firma) in [
        ('jpeg', firmaJpeg),
        ('png', firmaPng),
        ('webp', firmaWebp),
        ('heic', firmaHeic),
        ('mp4', firmaMp4),
        ('mov', firmaMov),
        ('webm', firmaWebm),
      ])
        nombre: tipoReal(archivoCon(firma)),
    };
    expect(tipos, {
      'jpeg': 'image/jpeg',
      'png': 'image/png',
      'webp': 'image/webp',
      'heic': 'image/heic',
      'mp4': 'video/mp4',
      'mov': 'video/quicktime',
      'webm': 'video/webm',
    });
  });

  test('las otras marcas de HEIC y de MP4 también cuentan', () {
    List<int> ftyp(String marca) => [0, 0, 0, 0x18, ...'ftyp$marca'.codeUnits];
    for (final marca in ['heix', 'hevc', 'mif1', 'msf1']) {
      expect(tipoReal(ftyp(marca)), 'image/heic', reason: marca);
    }
    for (final marca in ['isom', 'iso2', 'iso5', 'iso6', 'mp41', 'avc1', 'M4V ', 'dash', '3gp4', '3gp5', '3gp6']) {
      expect(tipoReal(ftyp(marca)), 'video/mp4', reason: marca);
    }
  });

  test('lo demás no es un formato que se pueda subir', () {
    final otros = {
      'GIF': archivoCon(firmaGif),
      'PDF': '%PDF-1.7'.codeUnits,
      'WAV (RIFF sin WEBP)': [...'RIFF'.codeUnits, 0, 0, 0, 0, ...'WAVE'.codeUnits],
      'audio M4A (ftyp de otra marca)': [0, 0, 0, 0x20, ...'ftypM4A '.codeUnits],
      'archivo vacío': <int>[],
      'más corto que la firma': const [0xFF, 0xD8],
      'ceros': archivoCon(const []),
    };
    for (final MapEntry(key: caso, value: bytes) in otros.entries) {
      expect(tipoReal(bytes), isNull, reason: caso);
    }
  });
}
