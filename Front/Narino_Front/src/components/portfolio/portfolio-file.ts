/** Formatos y tamaños que acepta el backend para «Fotos y videos» (#70); el servidor vuelve a validar el archivo. */
import { SUBIDA } from '@/constants/limites'
import { errorDeArchivo, IMAGEN, VIDEO } from '@/utils/archivos'

export const PORTFOLIO_ACCEPT = `${IMAGEN.accept},${VIDEO.accept}`

/** Error del archivo elegido, con el mismo texto del backend, o `null` si se puede subir. */
export function portfolioFileError(file: File): string | null {
  return errorDeArchivo(file, [IMAGEN, VIDEO], SUBIDA.mensajeTipoPortafolio)
}
