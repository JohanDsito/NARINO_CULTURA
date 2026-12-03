import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'
import { runInNewContext } from 'node:vm'

import { describe, expect, it } from 'vitest'

import { TAREAS, paraLaHoja, sesionNueva } from '@/pilot/sesion'

// El script de Google (docs/piloto/apps-script/Logica.gs) no usa módulos: se carga en un contexto propio.
const codigo = readFileSync(resolve(__dirname, '../../../../docs/piloto/apps-script/Logica.gs'), 'utf-8')
const gs: Record<string, any> = {} // eslint-disable-line @typescript-eslint/no-explicit-any
runInNewContext(`${codigo}\nObject.assign(salida, { TAREAS_PILOTO, ITEMS_SUS, PREGUNTAS, CONSENTIMIENTO, tituloSus, leerEncuesta, calcularSus, interpretarSus, horaColombia, fechaColombia, varianteT5, filaRegistro, filaComparativa, filasIncidentes, faltaParaElFormato })`, { salida: gs })

function encuestaDe(sus: number[]) {
  const namedValues: Record<string, string[]> = {
    [gs.PREGUNTAS.codigo]: [' p01 '],
    [gs.PREGUNTAS.correo]: ['p01@test.com'],
    [gs.PREGUNTAS.municipio]: ['Pasto'],
    [gs.PREGUNTAS.usoApps]: ['Medio'],
    [gs.PREGUNTAS.minObra]: ['30'],
    [gs.PREGUNTAS.minVenta]: ['1,5'],
    [gs.PREGUNTAS.util]: ['Sí'],
    [gs.PREGUNTAS.usaria]: ['Tal vez'],
    [gs.PREGUNTAS.fotos]: ['No autorizo fotos'],
  }
  sus.forEach((r, i) => (namedValues[gs.tituloSus(i + 1)] = [String(r)]))
  return gs.leerEncuesta(namedValues)
}

describe('script de Google del piloto (Logica.gs)', () => {
  it('tiene las mismas tareas y tiempos máximos que la consola', () => {
    expect(gs.TAREAS_PILOTO.map((t: { id: string; maximo: number }) => [t.id, t.maximo])).toEqual(TAREAS.map((t) => [t.id, t.maximo]))
    expect(gs.ITEMS_SUS).toHaveLength(10)
    expect(gs.CONSENTIMIENTO).toContain('Ley 1581 de 2012')
    // Con la prueba guiada, la plataforma mide cada tarea: el consentimiento lo dice
    expect(gs.CONSENTIMIENTO).toContain('la plataforma registra, con mi código y la cuenta de prueba, el tiempo, las ayudas y los errores de cada tarea')
  })

  it('lee la encuesta por el título de cada pregunta', () => {
    const enc = encuestaDe([4, 2, 4, 2, 4, 2, 4, 2, 4, 2])
    expect(enc).toMatchObject({ codigo: 'P01', correo: 'p01@test.com', municipio: 'Pasto', util: 'Sí', nombre: '' })
    expect(enc.sus).toEqual([4, 2, 4, 2, 4, 2, 4, 2, 4, 2])
    expect(gs.leerEncuesta({ [gs.tituloSus(1)]: ['9'] }).sus[0]).toBeNull()
  })

  it('calcula el SUS como la hoja Calculo y lo interpreta (Bangor)', () => {
    expect(gs.calcularSus([4, 2, 4, 2, 4, 2, 4, 2, 4, 2])).toBe(75)
    expect(gs.calcularSus([5, 1, 5, 1, 5, 1, 5, 1, 5, 1])).toBe(100)
    expect(gs.calcularSus([3, 3, 3, 3, 3, 3, 3, 3, 3, null])).toBeNull()
    expect(gs.calcularSus(null)).toBeNull()
    expect([gs.interpretarSus(null), gs.interpretarSus(40), gs.interpretarSus(60), gs.interpretarSus(70)]).toEqual(['', 'No aceptable', 'Marginal', 'Aceptable'])
  })

  it('arma las filas del Excel desde la consola y la encuesta, sin nombre', () => {
    const s = sesionNueva('Comprador')
    Object.assign(s, { codigo: 'P01', correo: 'p01@test.com', inicio: '2026-12-02T14:05:00.000Z', cliente: 'Web' })
    s.tareas.T1 = { ...s.tareas.T1, resultado: 'S', inicio: 0, fin: 120_000, errores: 1 }
    s.tareas.T5 = { ...s.tareas.T5, resultado: 'N' }
    s.incidentes = [{ tarea: 'T5', modulo: 'Compra y pago', quepaso: 'no cargó Wompi', severidad: 3 }]
    const mon = paraLaHoja(s, { T5: { ok: false, detail: 'Orden creada' } }, '2026-12-02T14:40:00.000Z')
    const enc = encuestaDe([4, 2, 4, 2, 4, 2, 4, 2, 4, 2])
    const fila = gs.filaRegistro(mon, enc)
    expect(fila.slice(0, 9)).toEqual(['P01', '2026-12-02', 'Comprador', 'Pasto', 'Medio', 'S', 120, 1, 0])
    expect(fila.slice(9, 13)).toEqual(['', '', '', ''])
    expect(fila.slice(21, 25)).toEqual(['N', 180, 0, 0])
    expect(fila).toHaveLength(5 + 7 * 4 + 10 + 5)
    expect(fila.slice(43)).toEqual(['Sí', 'Tal vez', '', '', ''])
    expect(gs.filaComparativa(mon, enc)).toEqual(['P01', 'Web', 30, '', '', 1.5, 'Hasta la pantalla de pago, sin pagar', '', '', 'No autorizo fotos'])
    expect(gs.filasIncidentes(mon)).toEqual([['P01', 'T5', 'Compra y pago', 'no cargó Wompi', 3]])
  })

  it('la variante de T5 y los datos de T3 y T7 salen de la verificación de la plataforma', () => {
    const s = sesionNueva('Más de uno')
    s.codigo = 'P02'
    const mon = paraLaHoja(s, {
      T3: { ok: true, detail: '«Volcán» enviada a moderación (Inactiva); usó la mejora con IA.' },
      T5: { ok: true, detail: 'Orden pagada.' },
      T7: { ok: false, detail: 'No creó ningún evento en la sesión.' },
    })
    expect(gs.varianteT5(mon)).toBe('Pago de prueba')
    expect(gs.filaComparativa(mon, encuestaDe([]))).toEqual(['P02', 'App Android', 30, '', '', 1.5, 'Pago de prueba', 'Sí', 'No', 'No autorizo fotos'])
    expect(gs.varianteT5(paraLaHoja(sesionNueva('Creador')))).toBe('')
  })

  it('las horas van en hora de Colombia', () => {
    expect(gs.horaColombia('2026-12-02T14:05:00.000Z')).toBe('09:05')
    expect(gs.fechaColombia('2026-12-02T03:00:00.000Z')).toBe('2026-12-01')
    expect([gs.horaColombia(null), gs.fechaColombia(null)]).toEqual(['', ''])
  })

  it('el formato se arma solo con el monitoreo y la encuesta, y con un correo para enviarlo', () => {
    expect(gs.faltaParaElFormato(null, null)).toEqual(['el monitoreo de la sesión', 'la encuesta del participante'])
    expect(gs.faltaParaElFormato({}, { correo: 'sin-arroba' })).toEqual(['el correo del participante'])
    expect(gs.faltaParaElFormato({}, { correo: 'a@b.co' })).toEqual([])
  })
})
