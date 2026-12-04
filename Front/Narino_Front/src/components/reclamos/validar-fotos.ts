import { IMAGEN, errorDeArchivo } from '@/utils/archivos'

/** El primer problema de las fotos elegidas: cuántas o de qué tipo; null si están bien. Los mensajes del backend. */
export function errorDeFotos(fotos: File[], maximo: number): string | null {
  if (fotos.length > maximo) return `Puedes adjuntar hasta ${maximo} fotos.`
  for (const foto of fotos) {
    const error = errorDeArchivo(foto, [IMAGEN])
    if (error) return error
  }
  return null
}
