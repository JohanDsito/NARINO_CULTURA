/// Tipo real de una foto o un video según sus primeros bytes, con las mismas reglas que `sniff_image_type` y
/// `sniff_video_type` del backend (`utils/media.py`): no se confía en la extensión del archivo. `null` si no es un
/// formato que se pueda subir.
String? tipoReal(List<int> bytes) {
  bool empieza(List<int> firma, [int desde = 0]) {
    if (bytes.length < desde + firma.length) return false;
    for (var i = 0; i < firma.length; i++) {
      if (bytes[desde + i] != firma[i]) return false;
    }
    return true;
  }

  bool texto(String ascii, int desde) => empieza(ascii.codeUnits, desde);

  if (empieza(const [0xFF, 0xD8, 0xFF])) return 'image/jpeg';
  if (empieza(_png)) return 'image/png';
  if (texto('RIFF', 0) && texto('WEBP', 8)) return 'image/webp';
  if (empieza(const [0x1A, 0x45, 0xDF, 0xA3])) return 'video/webm';
  if (texto('ftyp', 4)) {
    if (_marcasHeic.any((marca) => texto(marca, 8))) return 'image/heic';
    if (texto('qt  ', 8)) return 'video/quicktime';
    if (_marcasMp4.any((marca) => texto(marca, 8))) return 'video/mp4';
  }
  return null;
}

const _png = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];

const _marcasHeic = ['heic', 'heix', 'hevc', 'mif1', 'msf1'];

// Las de los MP4 que graban los teléfonos y las cámaras, como `_MP4_BRANDS` en el backend
const _marcasMp4 = [
  'isom', 'iso2', 'iso5', 'iso6', 'mp41', 'mp42', 'avc1', 'M4V ', 'dash',
  '3gp4', '3gp5', '3gp6', //
];
