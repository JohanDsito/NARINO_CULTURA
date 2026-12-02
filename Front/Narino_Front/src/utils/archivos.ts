import { z } from 'zod'

import { SUBIDA } from '@/constants/limites'

const MB = 1024 * 1024

/** Lo que admite un campo de subida: los tipos que se ofrecen al elegir, el tope y los mensajes del backend. */
export interface ReglaDeArchivo {
  /** Valor del atributo `accept` del selector de archivos. */
  accept: string
  topeMb: number
  mensajeTipo: string
  mensajeTope: string
}

export const IMAGEN: ReglaDeArchivo = {
  accept: SUBIDA.tiposImagen,
  topeMb: SUBIDA.topeImagenMb,
  mensajeTipo: SUBIDA.mensajeTipoImagen,
  mensajeTope: SUBIDA.mensajeTopeImagen,
}

export const AFICHE: ReglaDeArchivo = {
  accept: SUBIDA.tiposImagen,
  topeMb: SUBIDA.topeAficheMb,
  mensajeTipo: SUBIDA.mensajeTipoAfiche,
  mensajeTope: SUBIDA.mensajeTopeAfiche,
}

export const VIDEO: ReglaDeArchivo = {
  accept: SUBIDA.tiposVideo,
  topeMb: SUBIDA.topeVideoMb,
  mensajeTipo: SUBIDA.mensajeTipoPortafolio,
  mensajeTope: SUBIDA.mensajeTopeVideo,
}

/**
 * Error del archivo elegido, con el mismo texto que daría el backend, o `null` si se puede subir. Como en el backend,
 * con una sola regla el peso se revisa primero; con varias (el portafolio) primero se reconoce el tipo y se aplica su
 * tope, y `mensajeTipo` dice qué se admite. El tipo se toma del navegador: el backend lo confirma por los bytes.
 */
export function errorDeArchivo(
  file: File,
  reglas: readonly [ReglaDeArchivo, ...ReglaDeArchivo[]],
  mensajeTipo = reglas[0].mensajeTipo,
): string | null {
  if (reglas.length === 1 && file.size > reglas[0].topeMb * MB) return reglas[0].mensajeTope
  const regla = reglas.find((r) => r.accept.split(',').includes(file.type))
  if (!regla) return mensajeTipo
  return file.size > regla.topeMb * MB ? regla.mensajeTope : null
}

/**
 * Campo de formulario (react-hook-form + zod) con una imagen opcional: si se eligió un archivo, debe cumplir
 * la regla `IMAGEN`; el error lleva el mismo texto que daría el backend.
 */
export const imagenOpcional = z
  .custom<FileList>()
  .optional()
  .superRefine((files, ctx) => {
    const error = files?.[0] ? errorDeArchivo(files[0], [IMAGEN]) : null
    if (error) ctx.addIssue({ code: 'custom', message: error })
  })
