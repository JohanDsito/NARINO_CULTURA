import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'

import { describe, expect, it } from 'vitest'

import { LARGO, MONTO, SUBIDA } from '@/constants/limites'

// La app tiene la misma tabla en Dart: si alguien cambia un límite en un solo lado, esta prueba falla.
const dart = readFileSync(resolve(__dirname, '../../../../narino_mobile/lib/core/constants/limites.dart'), 'utf-8')
// Y el backend valida los archivos con sus propias reglas: los topes y los textos tienen que coincidir
const media = readFileSync(resolve(__dirname, '../../../../Backend/narinocultura_backend/utils/media.py'), 'utf-8')

// `dart format` puede partir la línea después del `=`. Los textos van entre comillas simples, crudos (`r'…'`) si
// llevan `$`; los números, sin comillas.
const valorDart = (valor: string) =>
  valor.startsWith("r'") ? valor.slice(2, -1) : valor.startsWith("'") ? valor.slice(1, -1) : Number(valor)
const constantes = new Map(
  [...dart.matchAll(/static const (\w+) =\s*(r?'[^']*'|\d+);/g)].map(([, nombre, valor]) => [nombre, valorDart(valor)] as const),
)

describe('límites de los campos, iguales en la web y la app', () => {
  it('lee todas las constantes de la tabla de la app', () => {
    expect(constantes.size).toBe(dart.match(/static const /g)!.length)
  })

  it('cada largo de la web está en la app con el mismo valor, y la app no tiene otros', () => {
    const largosApp = [...constantes].filter(([nombre]) => !/^(monto|mensaje|subida)/.test(nombre))
    expect(Object.fromEntries(largosApp)).toEqual(LARGO)
  })

  it('el monto máximo y sus mensajes son los mismos', () => {
    expect(constantes.get('montoMaximo')).toBe(MONTO.maximo)
    expect(constantes.get('mensajePrecioObraMaximo')).toBe(MONTO.mensajePrecioObraMaximo)
    expect(constantes.get('mensajePrecioBaseMaximo')).toBe(MONTO.mensajePrecioBaseMaximo)
    expect(constantes.get('mensajePujaMaxima')).toBe(MONTO.mensajePujaMaxima)
  })

  it('el monto máximo es el que cabe en DecimalField(max_digits=12, decimal_places=2)', () => {
    expect(MONTO.maximo).toBe(10 ** 10 - 1)
    expect(MONTO.mensajePrecioObraMaximo).toContain('$9.999.999.999')
  })

  it('los mensajes de monto van todos sin punto final, como el del mínimo', () => {
    const mensajes = Object.entries(MONTO).filter(([clave]) => clave.startsWith('mensaje'))
    expect(mensajes).toHaveLength(4)
    for (const [clave, mensaje] of mensajes) expect(mensaje, clave).not.toMatch(/\.$/)
  })

  it('los formatos, topes y textos de los archivos son los mismos en la app', () => {
    const subidaApp = [...constantes].filter(([nombre]) => nombre.startsWith('subida'))
    const subidaWeb = Object.entries(SUBIDA).map(([clave, valor]) => [`subida${clave[0].toUpperCase()}${clave.slice(1)}`, valor])
    expect(Object.fromEntries(subidaApp)).toEqual(Object.fromEntries(subidaWeb))
  })

  it('los topes y los mensajes de los archivos son los del backend (utils/media.py)', () => {
    expect(media).toContain('IMAGE = MediaKind(sniff_image_type, "JPEG, PNG, WebP o HEIC")')
    expect(media).toContain('VIDEO = MediaKind(sniff_video_type, "MP4, MOV o WebM")')
    expect(media).toContain(`IMAGE_UPLOAD = UploadRule(IMAGE, ${SUBIDA.topeImagenMb}, "La imagen")`)
    expect(media).toContain(`FLYER_UPLOAD = UploadRule(IMAGE, ${SUBIDA.topeAficheMb}, "El afiche",`)
    expect(media).toContain(`VIDEO_UPLOAD = UploadRule(VIDEO, ${SUBIDA.topeVideoMb}, "El video")`)
    // Los mensajes del backend se arman con la misma forma: «<sujeto> no puede pesar más de N MB.»
    expect(SUBIDA.mensajeTopeImagen).toBe(`La imagen no puede pesar más de ${SUBIDA.topeImagenMb} MB.`)
    expect(SUBIDA.mensajeTopeAfiche).toBe(`El afiche no puede pesar más de ${SUBIDA.topeAficheMb} MB.`)
    expect(SUBIDA.mensajeTopeVideo).toBe(`El video no puede pesar más de ${SUBIDA.topeVideoMb} MB.`)
    expect(SUBIDA.mensajeTipoImagen).toBe('La imagen debe ser JPEG, PNG, WebP o HEIC.')
    expect(SUBIDA.mensajeTipoAfiche).toBe('El afiche debe ser una imagen JPEG, PNG, WebP o HEIC.')
    expect(SUBIDA.mensajeTipoPortafolio).toBe(
      'El archivo debe ser una imagen (JPEG, PNG, WebP o HEIC) o un video (MP4, MOV o WebM).',
    )
    expect(SUBIDA.avisoImagen).toContain(`de hasta ${SUBIDA.topeImagenMb} MB`)
    expect(SUBIDA.avisoAfiche).toContain(`de hasta ${SUBIDA.topeAficheMb} MB`)
  })
})
