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
} as const
