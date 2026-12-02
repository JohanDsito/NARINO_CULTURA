import { readFileSync } from 'node:fs'
import { resolve } from 'node:path'
import { createContext, runInContext } from 'node:vm'

import { beforeEach, describe, expect, it } from 'vitest'

import { paraLaHoja, sesionNueva } from '@/pilot/sesion'

/* eslint-disable @typescript-eslint/no-explicit-any */
// Flujo de Codigo.gs con imitaciones de los servicios de Google: hoja, documento, Drive, correo y propiedades.
const fuentes = ['Logica.gs', 'Codigo.gs'].map((f) => readFileSync(resolve(__dirname, '../../../../docs/piloto/apps-script', f), 'utf-8'))

function hojaFalsa() {
  const filas: any[][] = []
  const hoja: any = {
    filas,
    getLastRow: () => filas.length,
    appendRow: (f: any[]) => filas.push([...f]),
    setFrozenRows: () => hoja,
    getRange: (fila: number, col: number, n: number, ancho: number) => ({
      getValues: () => filas.slice(fila - 1, fila - 1 + n).map((f) => f.slice(col - 1, col - 1 + ancho)),
      setValues: (valores: any[][]) => {
        valores.forEach((v, i) => {
          const f = filas[fila - 1 + i] ?? (filas[fila - 1 + i] = [])
          v.forEach((x, j) => (f[col - 1 + j] = x))
        })
      },
    }),
    getDataRange: () => ({ getValues: () => filas.map((f) => [...f]) }),
    deleteRow: (n: number) => filas.splice(n - 1, 1),
  }
  return hoja
}

function entorno() {
  const hojas: Record<string, any> = {}
  const props: Record<string, string> = { CLAVE_ENVIO: 'clave', CORREO_EQUIPO: 'equipo@test.co', CARPETA_ID: 'carpeta' }
  const correos: any[] = []
  const parrafos: string[] = []
  const tablas: string[][][] = []
  const libro = { getSheetByName: (n: string) => hojas[n] ?? null, insertSheet: (n: string) => (hojas[n] = hojaFalsa()) }
  const parrafo = (t: string) => {
    parrafos.push(t)
    const p: any = { setHeading: () => p, setItalic: () => p }
    return p
  }
  const ctx: any = {
    SpreadsheetApp: { getActiveSpreadsheet: () => libro },
    PropertiesService: { getScriptProperties: () => ({ getProperty: (k: string) => props[k] ?? null, setProperty: (k: string, v: string) => (props[k] = v) }) },
    LockService: { getScriptLock: () => ({ waitLock: () => {}, releaseLock: () => {} }) },
    ContentService: { createTextOutput: (t: string) => ({ setMimeType: () => JSON.parse(t) }), MimeType: { JSON: 'json' } },
    DocumentApp: {
      ParagraphHeading: { TITLE: 't', HEADING2: 'h2' },
      create: (nombre: string) => ({
        getId: () => nombre,
        getBody: () => ({ appendParagraph: parrafo, appendTable: (t: string[][]) => tablas.push(t) }),
        saveAndClose: () => {},
      }),
    },
    DriveApp: {
      getFolderById: () => ({ createFile: () => ({ setName: (n: string) => ({ getUrl: () => `https://drive.test/${n}`, getBlob: () => n }) }) }),
      getFileById: () => ({ getAs: () => 'pdf', moveTo: () => {} }),
    },
    MimeType: { PDF: 'application/pdf' },
    MailApp: { sendEmail: (c: any) => correos.push(c) },
  }
  createContext(ctx)
  runInContext(fuentes.join('\n'), ctx)
  for (const clave of Object.keys(ctx.HOJAS)) {
    libro.insertSheet(ctx.HOJAS[clave]).appendRow(ctx.ENCABEZADOS[clave])
  }
  return { ctx, hojas, correos, parrafos, tablas, props }
}

function sesion() {
  const s = sesionNueva('Comprador')
  Object.assign(s, { codigo: 'P01', observador: 'Johan', correo: 'p01@test.com', inicio: '2026-12-02T14:05:00.000Z' })
  s.tareas.T1 = { ...s.tareas.T1, resultado: 'S', inicio: 0, fin: 120_000 }
  s.incidentes = [{ tarea: 'T1', modulo: 'Cuenta', quepaso: 'no llegó el correo', severidad: 2 }]
  return paraLaHoja(s, { T1: { ok: true, detail: 'Cuenta verificada y sesión iniciada.' } }, '2026-12-02T14:40:00.000Z')
}

function formulario(ctx: any, codigo = 'p01') {
  const v: Record<string, string[]> = {
    [ctx.PREGUNTAS.codigo]: [codigo],
    [ctx.PREGUNTAS.nombre]: ['Ana María Pérez'],
    [ctx.PREGUNTAS.documento]: ['1085123456'],
    [ctx.PREGUNTAS.correo]: ['ana@test.co'],
    [ctx.PREGUNTAS.util]: ['Sí'],
    [ctx.PREGUNTAS.usaria]: ['Sí'],
  }
  for (let i = 1; i <= 10; i++) v[ctx.tituloSus(i)] = [String(i % 2 ? 4 : 2)]
  return { namedValues: v }
}

const post = (ctx: any, cuerpo: object) => ctx.doPost({ postData: { contents: JSON.stringify(cuerpo) } })

describe('script de Google del piloto: el flujo completo (Codigo.gs)', () => {
  let e: ReturnType<typeof entorno>
  beforeEach(() => (e = entorno()))

  it('con el monitoreo y la encuesta del mismo código, llena las hojas y envía el formato una sola vez', () => {
    expect(post(e.ctx, { clave: 'clave', sesion: sesion() })).toEqual({ ok: true })
    expect(e.correos).toHaveLength(0) // falta la encuesta
    e.ctx.alEnviarFormulario(formulario(e.ctx))

    expect(e.correos).toHaveLength(1)
    expect(e.correos[0]).toMatchObject({ to: 'ana@test.co', cc: 'equipo@test.co', subject: 'Su formato de la prueba piloto de Nariño Cultura (P01)' })
    expect(e.correos[0].body).toContain('Hola, Ana:')
    expect(e.parrafos).toContain('Nombre: Ana María Pérez    Documento: 1085123456')
    expect(e.parrafos).toContain('Hora de inicio: 09:05    Hora de fin: 09:40')
    expect(e.parrafos).toContain('Puntaje SUS: 75 (Aceptable)')
    expect(e.tablas[0][1]).toEqual(['T1 Registrarse y verificar la cuenta', 'S', '120', '0', '0', '', 'Cuenta verificada y sesión iniciada.'])
    expect(e.tablas[0][2][1]).toBe('No aplica')

    const registro = e.hojas.Registro.filas
    expect(registro).toHaveLength(2)
    expect(registro[1].slice(0, 6)).toEqual(['P01', '2026-12-02', 'Comprador', '', '', 'S'])
    expect(registro[1]).not.toContain('Ana María Pérez')
    expect(e.hojas.Incidentes.filas[1]).toEqual(['P01', 'T1', 'Cuenta', 'no llegó el correo', 2])
    expect(e.hojas.Monitoreo.filas[1][4]).toBe('https://drive.test/Formato del participante P01.pdf')

    // Un envío repetido del monitoreo no vuelve a mandar el formato; el menú sí puede forzarlo
    e.hojas.Monitoreo.filas[1][3] = 'ya enviado'
    expect(e.ctx.intentarFormato('P01')).toBe(false)
    expect(e.ctx.intentarFormato('P01', true)).toBe(true)
    expect(e.correos).toHaveLength(2)
    expect(e.hojas.Incidentes.filas).toHaveLength(2)
  })

  it('si la encuesta llega primero, espera al monitoreo', () => {
    e.ctx.alEnviarFormulario(formulario(e.ctx))
    expect(e.correos).toHaveLength(0)
    post(e.ctx, { clave: 'clave', sesion: { ...sesion(), incidentes: [] } })
    expect(e.correos).toHaveLength(1)
    expect(e.parrafos).toContain('Ninguno.')
  })

  it('rechaza una clave equivocada, un código inválido o un cuerpo dañado', () => {
    expect(post(e.ctx, { clave: 'otra', sesion: sesion() })).toEqual({ ok: false, error: 'La clave de envío no es la de la hoja.' })
    expect(post(e.ctx, { clave: 'clave', sesion: { ...sesion(), codigo: 'X1' } })).toEqual({ ok: false, error: 'La sesión no trae un código válido.' })
    expect(e.ctx.doPost({ postData: { contents: '{dañado' } }).ok).toBe(false)
    expect(e.hojas.Monitoreo.filas).toHaveLength(1)
  })
})
