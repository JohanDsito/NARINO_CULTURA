import { z } from 'zod'

// Regla de contraseña (NIST SP 800-63B): entre 8 y 128 caracteres, sin reglas de composición.
// El cliente solo replica el mínimo y el máximo, con el mismo texto del servidor; lo demás (claves comunes,
// solo numéricas, parecidas a los datos de la persona) lo valida el servidor y se muestra su mensaje.
export const PASSWORD_MIN_LENGTH = 8
export const PASSWORD_MAX_LENGTH = 128
export const PASSWORD_LENGTH_MESSAGE = `La contraseña debe tener entre ${PASSWORD_MIN_LENGTH} y ${PASSWORD_MAX_LENGTH} caracteres.`
export const PASSWORD_MISMATCH_MESSAGE = 'Las contraseñas no coinciden.'

export const passwordField = z
  .string()
  .min(PASSWORD_MIN_LENGTH, PASSWORD_LENGTH_MESSAGE)
  .max(PASSWORD_MAX_LENGTH, PASSWORD_LENGTH_MESSAGE)
