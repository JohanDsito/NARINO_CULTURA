import { describe, expect, it } from 'vitest'

import {
  TAREAS,
  formatoReloj,
  paraLaHoja,
  segundos,
  segundosParaAnotar,
  sesionNueva,
  type Sesion,
} from '@/pilot/sesion'

const T = (id: string) => TAREAS.find((t) => t.id === id)!

describe('sesión del piloto', () => {
  it('las tareas aplican según el perfil, como en la Tabla 38', () => {
    const aplica = (s: Sesion) => TAREAS.filter((t) => s.tareas[t.id].aplica).map((t) => t.id)
    expect(aplica(sesionNueva('Creador'))).toEqual(['T1', 'T2', 'T3', 'T4', 'T7'])
    expect(aplica(sesionNueva('Comprador'))).toEqual(['T1', 'T4', 'T5', 'T6'])
    expect(aplica(sesionNueva('Gestor'))).toEqual(['T1', 'T4', 'T7'])
    expect(aplica(sesionNueva('Más de uno'))).toHaveLength(7)
    expect(aplica(sesionNueva())).toEqual(['T1', 'T2', 'T3', 'T4', 'T7'])
  })

  it('el cronómetro cuenta hasta ahora o hasta que se detuvo; una N anota el máximo', () => {
    const corriendo = { ...sesionNueva().tareas.T1, inicio: 1000 }
    expect(segundos(corriendo, 6400)).toBe(5)
    expect(segundos({ ...corriendo, fin: 3000 }, 99999)).toBe(2)
    expect(segundos(sesionNueva().tareas.T1, 5000)).toBeNull()
    expect(segundosParaAnotar(T('T2'), { ...corriendo, resultado: 'N' })).toBe(180)
    expect(segundosParaAnotar(T('T2'), corriendo)).toBeNull()
    expect(segundosParaAnotar(T('T2'), { ...corriendo, fin: 151_000, resultado: 'S' })).toBe(150)
    expect([formatoReloj(null), formatoReloj(5), formatoReloj(125)]).toEqual(['–:–', '0:05', '2:05'])
  })

  it('arma la fila para la hoja: solo el código y las tareas que aplican, con la evidencia', () => {
    const s = sesionNueva('Comprador')
    Object.assign(s, { codigo: 'P02', correo: ' p02@test.com ', inicio: '2026-12-02T14:00:00.000Z' })
    s.tareas.T1 = { ...s.tareas.T1, resultado: 'A', inicio: 0, fin: 95_000, errores: 2, ayudas: 1, nota: ' dudó ' }
    s.incidentes = [{ tarea: 'T1', modulo: 'Cuenta', quepaso: ' no llegó el correo ', severidad: 2 }]
    const fila = paraLaHoja(s, { T1: { ok: true, detail: 'Cuenta verificada y sesión iniciada.' } })
    expect(fila.correo).toBe('p02@test.com')
    expect([fila.observador, fila.fin]).toEqual(['', null])
    expect(paraLaHoja({ ...s, observador: ' Johan ' }, {}, '2026-12-02T14:40:00Z')).toMatchObject({ observador: 'Johan', fin: '2026-12-02T14:40:00Z' })
    expect(fila.tareas[0]).toEqual({
      id: 'T1',
      aplica: true,
      resultado: 'A',
      segundos: 95,
      errores: 2,
      ayudas: 1,
      nota: 'dudó',
      verificado: true,
      evidencia: 'Cuenta verificada y sesión iniciada.',
    })
    expect(fila.tareas[1]).toEqual({
      id: 'T2', aplica: false, resultado: '', segundos: null, errores: null, ayudas: null, nota: '', verificado: null, evidencia: '',
    })
    expect(fila.incidentes).toEqual([{ tarea: 'T1', modulo: 'Cuenta', quepaso: 'no llegó el correo', severidad: 2 }])
    expect(paraLaHoja(s).tareas[0].verificado).toBeNull()
  })
})
