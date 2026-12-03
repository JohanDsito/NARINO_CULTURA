import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'

import {
  borrarAnotaciones,
  faltaParaEnviar,
  filaDeLaGuia,
  guardarAnotaciones,
  leerAnotaciones,
  resumen,
  segundosDeTarea,
} from '@/pilot/guia'
import { makeSesionGuiada, makeTareaGuiada } from '@/test/fixtures'

describe('prueba piloto guiada', () => {
  beforeEach(() => localStorage.clear())
  afterEach(() => vi.restoreAllMocks())

  it('resume cómo va cada sesión', () => {
    expect(resumen(makeSesionGuiada())).toBe('Esperando al participante')
    expect(resumen(makeSesionGuiada({ linked: true }))).toBe('Entró con su cuenta; aún no empieza')
    const enT1 = makeSesionGuiada({ tasks: [makeTareaGuiada({ status: 'en_curso', started_at: '2026-12-02T14:58:00Z' })] })
    expect(resumen(enT1)).toBe('Haciendo T1')
    const entreTareas = makeSesionGuiada({
      current: 'T4',
      tasks: [
        makeTareaGuiada({ status: 'terminada', started_at: '2026-12-02T14:58:00Z', finished_at: '2026-12-02T14:59:00Z' }),
        makeTareaGuiada({ id: 'T4' }),
      ],
    })
    expect(resumen(entreTareas)).toBe('Va a empezar T4')
    expect(resumen(makeSesionGuiada({ current: null, finished_at: '2026-12-02T15:20:00Z' }))).toBe('Terminó la prueba')
  })

  it('el tiempo en curso se mide con la hora del servidor, no con el reloj del equipo', () => {
    // El servidor respondió a las 15:00:00 cuando la tarea llevaba 2 minutos; este equipo la recibió en su instante 1000
    const sesion = makeSesionGuiada({ now: '2026-12-02T15:00:00Z' })
    const enCurso = makeTareaGuiada({ status: 'en_curso', started_at: '2026-12-02T14:58:00Z' })
    expect(segundosDeTarea(enCurso, sesion, 1000, 1000)).toBe(120)
    expect(segundosDeTarea(enCurso, sesion, 1000, 31_000)).toBe(150)
    // Un reloj del servidor que va detrás del inicio no da tiempos negativos
    expect(segundosDeTarea({ ...enCurso, started_at: '2026-12-02T15:00:05Z' }, sesion, 0, 0)).toBe(0)
    // Las demás tareas muestran lo que dijo el backend
    expect(segundosDeTarea(makeTareaGuiada({ status: 'terminada', seconds: 95 }), sesion, 0, 99_999)).toBe(95)
    expect(segundosDeTarea(makeTareaGuiada(), sesion, 0, 0)).toBeNull()
  })

  it('solo se envía cuando el participante terminó todas sus tareas', () => {
    expect(faltaParaEnviar(makeSesionGuiada())).toEqual(['El participante aún no termina: T1, T4, T7.'])
    const lista = makeSesionGuiada({
      tasks: [makeTareaGuiada({ result: 'S' }), makeTareaGuiada({ id: 'T4', result: 'N' }), makeTareaGuiada({ id: 'T7', result: 'A' })],
    })
    expect(faltaParaEnviar(lista)).toEqual([])
  })

  it('las notas e incidentes se guardan por sesión en el navegador', () => {
    expect(leerAnotaciones('ses-1')).toEqual({ notas: {}, incidentes: [] })
    const anotaciones = { notas: { T1: 'dudó' }, incidentes: [{ tarea: 'T1' as const, modulo: 'Cuenta' as const, quepaso: 'no llegó', severidad: 2 as const }] }
    guardarAnotaciones('ses-1', anotaciones)
    expect(leerAnotaciones('ses-1')).toEqual(anotaciones)
    expect(leerAnotaciones('ses-2')).toEqual({ notas: {}, incidentes: [] })
    borrarAnotaciones('ses-1')
    expect(leerAnotaciones('ses-1')).toEqual({ notas: {}, incidentes: [] })
    // Algo dañado o a medias empieza sin notas, sin tumbar la consola
    localStorage.setItem('piloto.anotaciones.ses-3', '{dañado')
    expect(leerAnotaciones('ses-3')).toEqual({ notas: {}, incidentes: [] })
    localStorage.setItem('piloto.anotaciones.ses-4', JSON.stringify({ notas: { T4: 'x' } }))
    expect(leerAnotaciones('ses-4')).toEqual({ notas: { T4: 'x' }, incidentes: [] })
  })

  it('sin almacenamiento en el navegador las notas siguen en la pantalla', () => {
    vi.spyOn(Storage.prototype, 'setItem').mockImplementation(() => {
      throw new Error('cuota')
    })
    vi.spyOn(Storage.prototype, 'removeItem').mockImplementation(() => {
      throw new Error('bloqueado')
    })
    expect(() => guardarAnotaciones('ses-1', { notas: {}, incidentes: [] })).not.toThrow()
    expect(() => borrarAnotaciones('ses-1')).not.toThrow()
  })

  it('arma la fila de la hoja con el formato de siempre: lo medido por la plataforma y lo que anotó el observador', () => {
    const sesion = makeSesionGuiada({
      participant_email: 'p01@test.com',
      started_at: '2026-12-02T14:55:00Z',
      finished_at: '2026-12-02T15:20:00Z',
      current: null,
      tasks: [
        makeTareaGuiada({ status: 'terminada', seconds: 95, result: 'A', helps: 1, errors: 2, detail: 'Cuenta verificada y sesión iniciada.' }),
        makeTareaGuiada({ id: 'T4', status: 'no_pudo', seconds: 180, result: 'N', helps: 3, detail: '' }),
        makeTareaGuiada({ id: 'T7', status: 'terminada', seconds: 61, result: 'S', detail: 'Evento creado.' }),
      ],
    })
    const fila = filaDeLaGuia(sesion, {
      notas: { T1: ' buscó el botón ' },
      incidentes: [{ tarea: 'T4', modulo: 'Búsqueda y música', quepaso: ' no encontró ', severidad: 2 }],
    })
    expect(fila).toMatchObject({
      codigo: 'P01',
      observador: 'Johan',
      correo: 'p01@test.com',
      perfil: 'Gestor',
      cliente: 'App Android',
      inicio: '2026-12-02T14:55:00Z',
      fin: '2026-12-02T15:20:00Z',
      incidentes: [{ tarea: 'T4', modulo: 'Búsqueda y música', quepaso: 'no encontró', severidad: 2 }],
    })
    expect(fila.tareas.map((t) => t.id)).toEqual(['T1', 'T2', 'T3', 'T4', 'T5', 'T6', 'T7'])
    expect(fila.tareas[0]).toEqual({
      id: 'T1', aplica: true, resultado: 'A', segundos: 95, errores: 2, ayudas: 1, nota: 'buscó el botón', verificado: true,
      evidencia: 'Cuenta verificada y sesión iniciada.',
    })
    // Una N anota el máximo, como en el formato
    expect(fila.tareas[3]).toMatchObject({ id: 'T4', aplica: true, resultado: 'N', segundos: 180, ayudas: 3, verificado: false })
    expect(fila.tareas[1]).toEqual({
      id: 'T2', aplica: false, resultado: '', segundos: null, errores: null, ayudas: null, nota: '', verificado: null, evidencia: '',
    })
    // Sin cuenta enlazada ni tiempos todavía
    const nueva = filaDeLaGuia(makeSesionGuiada(), { notas: {}, incidentes: [] })
    expect(nueva.correo).toBe('')
    expect(nueva.tareas[0]).toMatchObject({ segundos: null, verificado: false })
  })
})
