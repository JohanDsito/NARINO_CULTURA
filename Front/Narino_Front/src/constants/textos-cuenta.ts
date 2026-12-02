/**
 * Textos de restablecer la contraseña y de verificar el correo. Son los de `docs/GLOSARIO.md` («Textos de la
 * cuenta»), con una prueba que los compara. Ninguno dice «token»: para la persona es un enlace o un código.
 */
export const TEXTOS_CUENTA = {
  /** Título de la página cuando se llega con el enlace del correo. */
  tituloConEnlace: 'Define tu nueva contraseña',
  /** Título y descripción cuando se escribe el código a mano. */
  tituloSinEnlace: 'Restablecer contraseña',
  descripcionSinEnlace: 'Escribe el código que te llegó al correo y define tu nueva contraseña.',
  campoCodigo: 'Código del correo',
  codigoObligatorio: 'Escribe el código que te llegó al correo.',
  verificandoCorreo: 'Verificando tu correo…',
  sinEnlaceDeVerificacion: 'No se encontró el enlace de verificación.',
  /** Lo responde el backend (`INVALID_RESET_TOKEN_MESSAGE`); la web muestra el mensaje que llega. */
  enlaceInvalido: 'El enlace o el código no es válido o ya venció. Pide uno nuevo.',
} as const
