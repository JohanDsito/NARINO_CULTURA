import { beforeEach, describe, expect, it, vi } from 'vitest'

import axiosInstance from './axiosInstance'
import {
  addPilotIncident,
  createPilotSession,
  createPilotTestAuction,
  getPilotOptions,
  deletePilotIncident,
  deletePilotSession,
  downloadPilotPdf,
  downloadPilotResults,
  erasePilotPersonalData,
  getPilotParticipant,
  getPilotQuestionnaire,
  getPilotSession,
  getPilotSessions,
  pilotAction,
  redeemPilotLink,
  savePilotNote,
  sendPilotAnswers,
  sendPilotConsent,
} from './pilot.api'
import { consentimientoVacio } from '@/pilot/cuestionario'

vi.mock('@/api/axiosInstance', () => ({ default: { get: vi.fn(), post: vi.fn(), put: vi.fn(), delete: vi.fn() } }))
const mockedAxios = vi.mocked(axiosInstance)
const SESIONES = '/api/v1/admin/pilot/sessions/'

describe('pilot.api', () => {
  beforeEach(() => vi.clearAllMocks())

  it('lista, abre, crea y borra las sesiones guiadas de la consola', async () => {
    mockedAxios.get.mockResolvedValue({ data: [{ code: 'P01' }] })
    expect(await getPilotSessions()).toEqual([{ code: 'P01' }])
    expect(mockedAxios.get).toHaveBeenCalledWith(SESIONES)
    mockedAxios.get.mockResolvedValue({ data: { code: 'P01', qr_data_uri: 'data:image/svg+xml,x' } })
    expect(await getPilotSession('9f1c')).toEqual({ code: 'P01', qr_data_uri: 'data:image/svg+xml,x' })
    expect(mockedAxios.get).toHaveBeenLastCalledWith(`${SESIONES}9f1c/`)

    const nueva = { profile: 'Comprador' as const, client: 'Web' as const }
    mockedAxios.post.mockResolvedValue({ data: { code: 'P02', join_code: 'ABC234' } })
    expect(await createPilotSession(nueva)).toEqual({ code: 'P02', join_code: 'ABC234' })
    expect(mockedAxios.post).toHaveBeenCalledWith(SESIONES, nueva)

    mockedAxios.delete.mockResolvedValue({ data: null })
    await deletePilotSession('9f1c')
    expect(mockedAxios.delete).toHaveBeenCalledWith(`${SESIONES}9f1c/`)
  })

  it('pide las opciones de la consola para los datos de las tareas (V-0036)', async () => {
    const opciones = { defaults: { genre: 'Salsa', city: 'Pasto', artwork: null, auction: null }, genres: [], cities: [], auctions: [], artworks: [] }
    mockedAxios.get.mockResolvedValueOnce({ data: opciones })
    expect(await getPilotOptions()).toEqual(opciones)
    expect(mockedAxios.get).toHaveBeenCalledWith('/api/v1/admin/pilot/options/')
  })

  it('las notas y los incidentes del observador van a la base', async () => {
    mockedAxios.put.mockResolvedValue({ data: {} })
    await savePilotNote('9f1c', 'T4', 'Buscó en el menú.')
    expect(mockedAxios.put).toHaveBeenCalledWith(`${SESIONES}9f1c/notes/T4/`, { note: 'Buscó en el menú.' })

    mockedAxios.post.mockResolvedValue({ data: { id: 'i1' } })
    const incidente = { task: 'T4' as const, module: 'Cuenta', what: 'No vio el botón.', severity: 2 as const }
    await addPilotIncident('9f1c', incidente)
    expect(mockedAxios.post).toHaveBeenCalledWith(`${SESIONES}9f1c/incidents/`, incidente)

    mockedAxios.delete.mockResolvedValue({ data: null })
    await deletePilotIncident('9f1c', 'i1')
    expect(mockedAxios.delete).toHaveBeenCalledWith(`${SESIONES}9f1c/incidents/i1/`)

    mockedAxios.delete.mockResolvedValue({ data: { erased: 3 } })
    expect(await erasePilotPersonalData()).toBe(3)
    expect(mockedAxios.delete).toHaveBeenLastCalledWith('/api/v1/admin/pilot/personal-data/')
  })

  it('descarga el PDF y los resultados con la sesión del administrador', async () => {
    const blob = new Blob(['x'])
    mockedAxios.get.mockResolvedValue({ data: blob })
    const crear = vi.fn(() => 'blob:1')
    const revocar = vi.fn()
    Object.assign(URL, { createObjectURL: crear, revokeObjectURL: revocar })
    const clic = vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(() => undefined)

    await downloadPilotPdf({ id: '9f1c', code: 'P03' })
    expect(mockedAxios.get).toHaveBeenCalledWith(`${SESIONES}9f1c/pdf/`, { responseType: 'blob' })
    expect((clic.mock.contexts[0] as HTMLAnchorElement).download).toBe('piloto-P03.pdf')

    await downloadPilotResults()
    expect(mockedAxios.get).toHaveBeenLastCalledWith('/api/v1/admin/pilot/results/', { responseType: 'blob' })
    expect((clic.mock.contexts[1] as HTMLAnchorElement).download).toBe('resultados-piloto.xlsx')
    expect(crear).toHaveBeenCalledWith(blob)
    expect(revocar).toHaveBeenCalledWith('blob:1')
    clic.mockRestore()
  })

  it('el participante entra con el enlace, ve su prueba y manda sus acciones con el código de ingreso', async () => {
    mockedAxios.post.mockResolvedValue({ data: { code: 'P01', join_code: 'ABC234' } })
    expect(await redeemPilotLink('tok/en')).toEqual({ code: 'P01', join_code: 'ABC234' })
    expect(mockedAxios.post).toHaveBeenCalledWith('/api/v1/pilot/link/tok%2Fen/')

    mockedAxios.get.mockResolvedValue({ data: { code: 'P01' } })
    expect(await getPilotParticipant('ABC234')).toEqual({ code: 'P01' })
    expect(mockedAxios.get).toHaveBeenCalledWith('/api/v1/pilot/ABC234/')
    mockedAxios.post.mockResolvedValue({ data: { code: 'P01', linked: true } })
    expect(await pilotAction('ABC234', 'link')).toEqual({ code: 'P01', linked: true })
    expect(mockedAxios.post).toHaveBeenCalledWith('/api/v1/pilot/ABC234/link/')
    // Un código raro no arma otra ruta
    await getPilotParticipant('A/B?')
    expect(mockedAxios.get).toHaveBeenLastCalledWith('/api/v1/pilot/A%2FB%3F/')
  })

  it('el consentimiento y el cuestionario', async () => {
    mockedAxios.get.mockResolvedValue({ data: { consent_text: 'Declaro…' } })
    expect(await getPilotQuestionnaire()).toEqual({ consent_text: 'Declaro…' })
    expect(mockedAxios.get).toHaveBeenCalledWith('/api/v1/pilot/questionnaire/')

    mockedAxios.post.mockResolvedValue({ data: { consented: true } })
    const firmado = { ...consentimientoVacio(), autorizo: true }
    expect(await sendPilotConsent('ABC234', firmado)).toEqual({ consented: true })
    expect(mockedAxios.post).toHaveBeenCalledWith('/api/v1/pilot/ABC234/consent/', firmado)

    mockedAxios.post.mockResolvedValue({ data: { answered: true } })
    expect(await sendPilotAnswers('ABC234', { municipio: 'Pasto' })).toEqual({ answered: true })
    expect(mockedAxios.post).toHaveBeenLastCalledWith('/api/v1/pilot/ABC234/answers/', { municipio: 'Pasto' })
  })

  it('abre una subasta de prueba sin repetir la obra de la T5, o con cualquiera si no hay ninguna elegida', async () => {
    mockedAxios.post.mockResolvedValue({ data: { id: 'a1', title: 'Obra libre' } })
    expect(await createPilotTestAuction('o5')).toEqual({ id: 'a1', title: 'Obra libre' })
    expect(mockedAxios.post).toHaveBeenLastCalledWith('/api/v1/admin/pilot/test-auction/', { except_artwork: 'o5' })
    await createPilotTestAuction()
    expect(mockedAxios.post).toHaveBeenLastCalledWith('/api/v1/admin/pilot/test-auction/', { except_artwork: null })
  })
})
