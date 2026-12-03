import { describe, expect, it } from 'vitest'

import { paraEnviar, respuestasVacias } from '@/pilot/cuestionario'
import { resumen, segundosDeTarea } from '@/pilot/guia'
import { formatoReloj } from '@/pilot/sesion'
import { makeSesionGuiada, makeTareaGuiada } from '@/test/fixtures'

describe('prueba piloto guiada', () => {
  it('resume cómo va cada sesión', () => {
    expect(resumen(makeSesionGuiada({ consented: false }))).toBe('Esperando el consentimiento')
    expect(resumen(makeSesionGuiada())).toBe('Firmó el consentimiento; aún no empieza')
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
    const terminada = makeSesionGuiada({ current: null, finished_at: '2026-12-02T15:20:00Z' })
    expect(resumen(terminada)).toBe('Terminó las tareas; falta el cuestionario')
    expect(resumen({ ...terminada, answered: true })).toBe('Terminó la prueba y el cuestionario')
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

  it('el reloj se escribe en minutos y segundos', () => {
    expect(formatoReloj(null)).toBe('–:–')
    expect(formatoReloj(65)).toBe('1:05')
  })

  it('las respuestas se mandan sin espacios de sobra y solo con los minutos de su perfil', () => {
    const r = {
      ...respuestasVacias(),
      municipio: ' Pasto ',
      usoApps: 'Mucho',
      minutos: { minMusico: ' 30 ', minObra: '10' },
      comentarios: ' Bien. ',
    }
    expect(paraEnviar(r, ['minMusico', 'minEvento'])).toEqual({
      municipio: 'Pasto',
      usoApps: 'Mucho',
      minMusico: '30',
      minEvento: '',
      sus: Array(10).fill(null),
      util: '',
      utilPorque: '',
      usaria: '',
      usariaPorque: '',
      masUtil: '',
      masDificil: '',
      comentarios: 'Bien.',
    })
  })
})
