import { z } from 'zod'

// Reglas de contraseña compartidas por el registro y el cambio de contraseña del perfil.
export const PASSWORD_MIN_LENGTH = 8
export const PASSWORD_MAX_LENGTH = 14
export const PASSWORD_LENGTH_MESSAGE = `La contraseña debe tener entre ${PASSWORD_MIN_LENGTH} y ${PASSWORD_MAX_LENGTH} caracteres.`
export const PASSWORD_HINT_MESSAGE = 'Entre mayúsculas, minúsculas y caracteres . , &'
export const PASSWORD_MISMATCH_MESSAGE = 'Las contraseñas no coinciden.'

export const passwordField = z
  .string()
  .min(PASSWORD_MIN_LENGTH, PASSWORD_LENGTH_MESSAGE)
  .max(PASSWORD_MAX_LENGTH, PASSWORD_LENGTH_MESSAGE)
