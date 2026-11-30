/** Formatos y tamaños que acepta el backend para «Fotos y videos» (#70); el servidor vuelve a validar el archivo. */
const MB = 1024 * 1024
const IMAGE_TYPES = ['image/jpeg', 'image/png', 'image/webp', 'image/heic']
const VIDEO_TYPES = ['video/mp4', 'video/quicktime', 'video/webm']

export const PORTFOLIO_ACCEPT = [...IMAGE_TYPES, ...VIDEO_TYPES].join(',')

/** Error del archivo elegido, con el mismo texto del backend, o `null` si se puede subir. */
export function portfolioFileError(file: File): string | null {
  if (IMAGE_TYPES.includes(file.type)) {
    return file.size > 10 * MB ? 'La imagen no puede pesar más de 10 MB.' : null
  }
  if (VIDEO_TYPES.includes(file.type)) {
    return file.size > 50 * MB ? 'El video no puede pesar más de 50 MB.' : null
  }
  return 'El archivo debe ser una imagen (JPEG, PNG, WebP o HEIC) o un video (MP4, MOV o WebM).'
}
