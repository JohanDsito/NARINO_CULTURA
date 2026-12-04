/// Límites de lo que la persona escribe en los formularios. Son los mismos en la web
/// (`Front/Narino_Front/src/constants/limites.ts`, que tiene una prueba que compara las dos tablas) y ninguno pasa de
/// lo que acepta el backend. Si el modelo tiene `max_length`, el límite es **ese mismo**: así ningún dato que ya exista
/// es más largo que el campo. Si es un `TextField` sin límite, el valor es una decisión de producto, y en la app el
/// campo usa `LimiteSinRecortar` para no cortar un texto anterior más largo.
abstract final class Limites {
  /// `DecimalField(max_digits=12, decimal_places=2)`: 10 dígitos enteros. Vale para el precio de la obra, el precio
  /// base de la subasta y la puja.
  static const montoMaximo = 9999999999;
  static const mensajePrecioObraMaximo =
      r'El precio no puede pasar de $9.999.999.999';
  static const mensajePrecioBaseMaximo =
      r'El precio base no puede pasar de $9.999.999.999';
  static const mensajePujaMaxima = r'Tu puja no puede pasar de $9.999.999.999';

  // Obra
  static const tituloObra = 255;
  static const descripcionObra = 1500;
  static const tecnica = 120;
  static const dimensiones = 120;
  static const material = 120;

  // Evento
  static const nombreEvento = 255;
  static const lugarEvento = 255;
  static const descripcionEvento = 1500;
  static const enlaceEntradas = 500;

  // Obra musical
  static const tituloObraMusical = 255;
  static const descripcionObraMusical = 1500;

  // Perfil y cuenta
  static const nombres = 150;
  static const apellidos = 150;
  static const correo = 254;
  static const telefono = 30;
  static const nombreArtistico = 120;
  static const nombreMusico = 200;
  static const disciplina = 120;

  static const municipio = 120;
  static const ciudadMusico = 100;
  static const region = 100;
  static const biografia = 500;

  // Enlaces (URLField) y usuario de Instagram o TikTok del músico (#512)
  static const enlace = 200;
  static const usuarioRed = 100;

  // Portafolio, reseñas, servicios y taller
  static const tituloPortafolio = 120;
  static const descripcionPortafolio = 1000;
  static const resena = 1000;
  static const servicio = 60;
  static const nombreColaborador = 120;
  static const oficioColaborador = 80;
  static const perfilColaborador = 120;

  // Archivos que se suben: formatos y topes. Son las reglas de
  // `Backend/narinocultura_backend/utils/media.py`, que vuelve a revisar cada archivo por sus primeros bytes; la app
  // avisa antes de subir (`ReglaDeArchivo`). Los tipos son los de la web, para que las dos tablas sean iguales.
  static const subidaTiposImagen = 'image/jpeg,image/png,image/webp,image/heic';
  static const subidaTiposVideo = 'video/mp4,video/quicktime,video/webm';
  static const subidaTopeImagenMb = 10;
  static const subidaTopeAficheMb = 5;
  static const subidaTopeVideoMb = 50;
  static const subidaAvisoImagen = 'JPEG, PNG, WebP o HEIC, de hasta 10 MB.';
  static const subidaAvisoAfiche = 'JPEG, PNG, WebP o HEIC, de hasta 5 MB.';
  static const subidaAvisoPortafolio =
      'Fotos JPEG, PNG, WebP o HEIC de hasta 10 MB; videos MP4, MOV o WebM de hasta 50 MB.';
  static const subidaMensajeTipoImagen =
      'La imagen debe ser JPEG, PNG, WebP o HEIC.';
  static const subidaMensajeTipoAfiche =
      'El afiche debe ser una imagen JPEG, PNG, WebP o HEIC.';
  static const subidaMensajeTipoPortafolio =
      'El archivo debe ser una imagen (JPEG, PNG, WebP o HEIC) o un video (MP4, MOV o WebM).';
  static const subidaMensajeTopeImagen =
      'La imagen no puede pesar más de 10 MB.';
  static const subidaMensajeTopeAfiche =
      'El afiche no puede pesar más de 5 MB.';
  static const subidaMensajeTopeVideo = 'El video no puede pesar más de 50 MB.';

  // Datos de pago del artista (PayoutAccount)
  static const titularPago = 120;
  static const documentoPago = 20;
  static const bancoPago = 80;
  static const cuentaPago = 20;
  static const celularNequi = 10;

  // Entrega de las compras (V-0037): «Mis direcciones» y «Envíos»
  static const destinatario = 120;
  static const telefonoDestinatario = 25;
  static const direccion = 200;
  static const barrio = 120;
  static const indicaciones = 300;
  static const puntoDeEntrega = 255;
  static const horarioDeEntrega = 255;
  static const numeroDeGuia = 80;

  // Reclamos (V-0037, F): los topes de OpenClaimSerializer,
  // ReturnAddressSerializer y ResolveClaimSerializer
  static const descripcionReclamo = 1500;
  static const direccionDeDevolucion = 255;
  static const razonDeLaDecision = 1000;
  static const referenciaReembolso = 120;
}
