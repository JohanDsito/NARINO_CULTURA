/**
 * Límites de lo que la persona escribe en los formularios. Son los mismos en la app
 * (`narino_mobile/lib/core/constants/limites.dart`; `limites.test.ts` compara las dos tablas) y ninguno pasa de lo que
 * acepta el backend. Si el modelo tiene `max_length`, el límite es **ese mismo**: así ningún dato que ya exista es más
 * largo que el campo. Si es un `TextField` sin límite, el valor es una decisión de producto; `maxLength` no recorta un
 * texto anterior más largo, solo impide que crezca.
 */

/** `DecimalField(max_digits=12, decimal_places=2)`: 10 dígitos enteros. Precio de la obra, precio base y puja. */
export const MONTO = {
  maximo: 9_999_999_999,
  mensajePrecioObraMinimo: 'Escribe un precio mayor que 0',
  mensajePrecioObraMaximo: 'El precio no puede pasar de $9.999.999.999',
  mensajePrecioBaseMaximo: 'El precio base no puede pasar de $9.999.999.999',
  mensajePujaMaxima: 'Tu puja no puede pasar de $9.999.999.999',
} as const

/** Largo máximo de cada campo de texto, en caracteres. */
export const LARGO = {
  // Obra
  tituloObra: 255,
  descripcionObra: 1500,
  tecnica: 120,
  dimensiones: 120,
  material: 120,
  // Evento
  nombreEvento: 255,
  lugarEvento: 255,
  descripcionEvento: 1500,
  enlaceEntradas: 500,
  // Obra musical
  tituloObraMusical: 255,
  descripcionObraMusical: 1500,
  // Perfil y cuenta
  nombres: 150,
  apellidos: 150,
  correo: 254,
  telefono: 30,
  nombreArtistico: 120,
  nombreMusico: 200,
  disciplina: 120,
  municipio: 120,
  ciudadMusico: 100,
  region: 100,
  biografia: 500,
  // Enlaces (URLField) y usuario de Instagram o TikTok del músico (#512)
  enlace: 200,
  usuarioRed: 100,
  // Portafolio, reseñas, servicios y taller
  tituloPortafolio: 120,
  descripcionPortafolio: 1000,
  resena: 1000,
  servicio: 60,
  nombreColaborador: 120,
  oficioColaborador: 80,
  perfilColaborador: 120,
  // Datos de pago del artista (PayoutAccount)
  titularPago: 120,
  documentoPago: 20,
  bancoPago: 80,
  cuentaPago: 20,
  celularNequi: 10,
  // Entrega de las compras (V-0037): «Mis direcciones» y «Envíos»
  destinatario: 120,
  telefonoDestinatario: 25,
  direccion: 200,
  barrio: 120,
  indicaciones: 300,
  puntoDeEntrega: 255,
  horarioDeEntrega: 255,
  numeroDeGuia: 80,
  // Reclamos (V-0037, F): los topes de OpenClaimSerializer, ReturnAddressSerializer y ResolveClaimSerializer
  descripcionReclamo: 1500,
  direccionDeDevolucion: 255,
  razonDeLaDecision: 1000,
  referenciaReembolso: 120,
} as const

/**
 * Archivos que se suben: formatos y topes. Son las reglas de `Backend/narinocultura_backend/utils/media.py`, que vuelve
 * a revisar cada archivo por sus primeros bytes; aquí sirven para avisar antes de subir. `limites.test.ts` compara esta
 * tabla con la de la app y con esas reglas.
 */
export const SUBIDA = {
  tiposImagen: 'image/jpeg,image/png,image/webp,image/heic',
  tiposVideo: 'video/mp4,video/quicktime,video/webm',
  topeImagenMb: 10,
  topeAficheMb: 5,
  topeVideoMb: 50,
  avisoImagen: 'JPEG, PNG, WebP o HEIC, de hasta 10 MB.',
  avisoAfiche: 'JPEG, PNG, WebP o HEIC, de hasta 5 MB.',
  avisoPortafolio: 'Fotos JPEG, PNG, WebP o HEIC de hasta 10 MB; videos MP4, MOV o WebM de hasta 50 MB.',
  mensajeTipoImagen: 'La imagen debe ser JPEG, PNG, WebP o HEIC.',
  mensajeTipoAfiche: 'El afiche debe ser una imagen JPEG, PNG, WebP o HEIC.',
  mensajeTipoPortafolio: 'El archivo debe ser una imagen (JPEG, PNG, WebP o HEIC) o un video (MP4, MOV o WebM).',
  mensajeTopeImagen: 'La imagen no puede pesar más de 10 MB.',
  mensajeTopeAfiche: 'El afiche no puede pesar más de 5 MB.',
  mensajeTopeVideo: 'El video no puede pesar más de 50 MB.',
} as const
