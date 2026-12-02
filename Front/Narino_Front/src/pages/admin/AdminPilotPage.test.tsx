import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { act, fireEvent, screen, waitFor, within } from '@testing-library/react'
import { toast } from 'sonner'

import { enviarALaHoja, getPilotEvidence, type EvidenciaPiloto } from '@/api/pilot.api'
import AdminPilotPage from '@/pages/admin/AdminPilotPage'
import { renderWithProviders } from '@/test/render'

vi.mock('@/api/pilot.api', () => ({ getPilotEvidence: vi.fn(), enviarALaHoja: vi.fn() }))
vi.mock('sonner', () => ({ toast: { success: vi.fn(), error: vi.fn() } }))
const mockedEvidence = vi.mocked(getPilotEvidence)
const mockedEnviar = vi.mocked(enviarALaHoja)

const tarea = (id: string) => screen.getByRole('listitem', { name: new RegExp(`^${id}:`) })
const cambiar = (etiqueta: string, value: string) => fireEvent.change(screen.getByLabelText(etiqueta), { target: { value } })

function evidencia(found = true): EvidenciaPiloto {
  const tasks = Object.fromEntries(
    ['T1', 'T2', 'T3', 'T4', 'T5', 'T6', 'T7'].map((t) => [t, { ok: t === 'T1', at: null, detail: `detalle ${t}` }]),
  ) as EvidenciaPiloto['tasks']
  return { found, tasks }
}

describe('AdminPilotPage («Monitoreo del piloto»)', () => {
  beforeEach(() => {
    localStorage.clear()
    vi.clearAllMocks()
    vi.useFakeTimers({ shouldAdvanceTime: true })
  })
  afterEach(() => vi.useRealTimers())

  it('cronometra una tarea, marca el resultado y cuenta errores y ayudas', async () => {
    renderWithProviders(<AdminPilotPage />)
    const t1 = tarea('T1')
    expect(within(t1).getByLabelText('Tiempo de T1')).toHaveTextContent('–:–')
    fireEvent.click(within(t1).getByRole('button', { name: /Iniciar T1/ }))
    await act(async () => {
      vi.advanceTimersByTime(65_000)
    })
    expect(within(t1).getByLabelText('Tiempo de T1')).toHaveTextContent('1:05')
    fireEvent.click(within(t1).getByRole('button', { name: /Terminar T1/ }))
    fireEvent.click(within(t1).getByRole('radio', { name: 'A' }))
    expect(within(t1).getByRole('radio', { name: 'A' })).toHaveAttribute('aria-checked', 'true')
    fireEvent.click(within(t1).getByRole('button', { name: 'Sumar errores en t1' }))
    fireEvent.click(within(t1).getByRole('button', { name: 'Sumar errores en t1' }))
    fireEvent.click(within(t1).getByRole('button', { name: 'Restar errores en t1' }))
    fireEvent.click(within(t1).getByRole('button', { name: 'Sumar ayudas en t1' }))
    expect(within(within(t1).getByRole('group', { name: 'Errores en T1' })).getByText('1')).toBeInTheDocument()
    fireEvent.change(within(t1).getByLabelText('Qué pasó en T1'), { target: { value: 'buscó el botón' } })
    // Se guarda en el navegador: sobrevive a recargar la página
    const guardada = JSON.parse(localStorage.getItem('piloto.sesion')!)
    expect(guardada.tareas.T1).toMatchObject({ resultado: 'A', errores: 1, ayudas: 1, nota: 'buscó el botón' })
    // Se puede repetir el cronómetro
    fireEvent.click(within(t1).getByRole('button', { name: /Repetir T1/ }))
    expect(within(t1).getByRole('button', { name: /Terminar T1/ })).toBeInTheDocument()
  })

  it('avisa al pasar el tiempo máximo', async () => {
    renderWithProviders(<AdminPilotPage />)
    const t4 = tarea('T4')
    fireEvent.click(within(t4).getByRole('button', { name: /Iniciar T4/ }))
    await act(async () => {
      vi.advanceTimersByTime(181_000)
    })
    expect(within(t4).getByText('Pasó el tiempo máximo: márcala N.')).toBeInTheDocument()
  })

  it('avisa con más de dos ayudas, hasta marcarla N (protocolo, sección 7)', () => {
    renderWithProviders(<AdminPilotPage />)
    const t1 = tarea('T1')
    const sumar = within(t1).getByRole('button', { name: 'Sumar ayudas en t1' })
    fireEvent.click(sumar)
    fireEvent.click(sumar)
    expect(within(t1).queryByText('Más de dos ayudas: márcala N.')).not.toBeInTheDocument()
    fireEvent.click(sumar)
    expect(within(t1).getByText('Más de dos ayudas: márcala N.')).toBeInTheDocument()
    fireEvent.click(within(t1).getByRole('radio', { name: 'N' }))
    expect(within(t1).queryByText('Más de dos ayudas: márcala N.')).not.toBeInTheDocument()
  })

  it('el perfil decide qué tareas aplican; una tarea se puede marcar a mano', () => {
    renderWithProviders(<AdminPilotPage />)
    expect(within(tarea('T5')).queryByRole('radiogroup')).not.toBeInTheDocument()
    cambiar('Perfil', 'Comprador')
    expect(within(tarea('T5')).getByRole('radiogroup')).toBeInTheDocument()
    expect(within(tarea('T2')).queryByRole('radiogroup')).not.toBeInTheDocument()
    fireEvent.click(within(tarea('T2')).getByRole('checkbox', { name: 'Aplica a su perfil' }))
    expect(within(tarea('T2')).getByRole('radiogroup')).toBeInTheDocument()
    cambiar('Cliente usado', 'Web')
    expect(JSON.parse(localStorage.getItem('piloto.sesion')!).cliente).toBe('Web')
  })

  it('inicia la sesión y anota y quita incidentes', () => {
    renderWithProviders(<AdminPilotPage />)
    fireEvent.click(screen.getByRole('button', { name: 'Iniciar la sesión' }))
    expect(screen.getByText(/Sesión iniciada a las/)).toBeInTheDocument()
    expect(screen.getByRole('button', { name: 'Anotar' })).toBeDisabled()
    cambiar('Tarea', 'T3')
    cambiar('Módulo', 'Obras')
    cambiar('Severidad', '2')
    cambiar('Qué pasó', 'No encontró subir foto')
    fireEvent.click(screen.getByRole('button', { name: 'Anotar' }))
    const lista = screen.getByRole('list', { name: 'Incidentes anotados' })
    expect(lista).toHaveTextContent('T3 · Obras · severidad 2: No encontró subir foto')
    expect(screen.getByLabelText('Qué pasó')).toHaveValue('')
    fireEvent.click(within(lista).getByRole('button', { name: 'Quitar' }))
    expect(screen.queryByRole('list', { name: 'Incidentes anotados' })).not.toBeInTheDocument()
  })

  it('verifica con la plataforma y muestra, tarea por tarea, si lo confirma', async () => {
    mockedEvidence.mockResolvedValue(evidencia())
    renderWithProviders(<AdminPilotPage />)
    expect(screen.getByRole('button', { name: 'Verificar en la plataforma' })).toBeDisabled()
    cambiar('Correo de la cuenta que usa en la sesión', 'p01@test.com')
    fireEvent.click(screen.getByRole('button', { name: 'Verificar en la plataforma' }))
    expect(await within(tarea('T1')).findByText(/La plataforma lo confirma: detalle T1/)).toBeInTheDocument()
    expect(within(tarea('T2')).getByText(/La plataforma aún no lo registra: detalle T2/)).toBeInTheDocument()
    expect(mockedEvidence).toHaveBeenCalledWith('p01@test.com', null)
  })

  it('si la cuenta no existe o falla la consulta, lo avisa', async () => {
    mockedEvidence.mockResolvedValueOnce(evidencia(false)).mockRejectedValueOnce(new Error('Sin conexión'))
    renderWithProviders(<AdminPilotPage />)
    cambiar('Correo de la cuenta que usa en la sesión', 'nadie@test.com')
    fireEvent.click(screen.getByRole('button', { name: 'Verificar en la plataforma' }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('No hay una cuenta con ese correo.'))
    expect(within(tarea('T1')).queryByText(/La plataforma/)).not.toBeInTheDocument()
    fireEvent.click(screen.getByRole('button', { name: 'Verificar en la plataforma' }))
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Sin conexión'))
  })

  it('envía a la hoja solo cuando no falta nada y la conexión está configurada', async () => {
    mockedEnviar.mockResolvedValueOnce(undefined).mockRejectedValueOnce(new Error('Clave incorrecta.')).mockRejectedValueOnce('raro')
    renderWithProviders(<AdminPilotPage />)
    const enviar = screen.getByRole('button', { name: 'Enviar a la hoja' })
    expect(enviar).toBeDisabled()
    expect(screen.getByRole('list', { name: 'Lo que falta' })).toHaveTextContent('El código del participante')
    cambiar('Perfil', 'Gestor')
    cambiar('Código (P01, P02…)', 'p05')
    cambiar('Observador', 'Johan')
    cambiar('Correo de la cuenta que usa en la sesión', 'p05@test.com')
    for (const id of ['T1', 'T4', 'T7']) fireEvent.click(within(tarea(id)).getByRole('radio', { name: 'N' }))
    expect(screen.queryByRole('list', { name: 'Lo que falta' })).not.toBeInTheDocument()
    expect(enviar).toBeDisabled()
    cambiar('URL de la aplicación web (Apps Script)', 'https://script.test/exec')
    cambiar('Clave de envío', 'secreta')
    expect(localStorage.getItem('piloto.urlHoja')).toBe('https://script.test/exec')
    fireEvent.click(enviar)
    await waitFor(() => expect(toast.success).toHaveBeenCalledWith('Enviamos la sesión P05 a la hoja.'))
    expect(mockedEnviar.mock.calls[0][0]).toBe('https://script.test/exec')
    expect(mockedEnviar.mock.calls[0][1]).toBe('secreta')
    expect(mockedEnviar.mock.calls[0][2]).toMatchObject({ codigo: 'P05', perfil: 'Gestor', observador: 'Johan' })
    expect((mockedEnviar.mock.calls[0][2] as { fin: string }).fin).toMatch(/^\d{4}-\d{2}-\d{2}T/)
    fireEvent.click(enviar)
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('Clave incorrecta.'))
    fireEvent.click(enviar)
    await waitFor(() => expect(toast.error).toHaveBeenCalledWith('No se pudo enviar.'))
  })

  it('descarga la sesión en JSON y empieza una nueva solo si se confirma', () => {
    const crear = vi.fn(() => 'blob:sesion')
    const revocar = vi.fn()
    vi.stubGlobal('URL', Object.assign(URL, { createObjectURL: crear, revokeObjectURL: revocar }))
    const clic = vi.spyOn(HTMLAnchorElement.prototype, 'click').mockImplementation(() => {})
    renderWithProviders(<AdminPilotPage />)
    fireEvent.click(screen.getByRole('button', { name: 'Descargar la sesión (JSON)' }))
    expect(clic).toHaveBeenCalled()
    expect(revocar).toHaveBeenCalledWith('blob:sesion')
    cambiar('Código (P01, P02…)', 'P07')
    fireEvent.click(screen.getByRole('button', { name: 'Descargar la sesión (JSON)' }))
    vi.spyOn(window, 'confirm').mockReturnValueOnce(false).mockReturnValueOnce(true)
    fireEvent.click(screen.getByRole('button', { name: 'Nueva sesión' }))
    expect(screen.getByLabelText('Código (P01, P02…)')).toHaveValue('P07')
    fireEvent.click(screen.getByRole('button', { name: 'Nueva sesión' }))
    expect(screen.getByLabelText('Código (P01, P02…)')).toHaveValue('')
    clic.mockRestore()
    vi.unstubAllGlobals()
  })

  it('mientras verifica o envía, los botones lo dicen y quedan deshabilitados', async () => {
    mockedEvidence.mockReturnValue(new Promise(() => {}))
    mockedEnviar.mockReturnValue(new Promise(() => {}))
    renderWithProviders(<AdminPilotPage />)
    cambiar('Perfil', 'Gestor')
    cambiar('Código (P01, P02…)', 'P06')
    cambiar('Correo de la cuenta que usa en la sesión', 'p06@test.com')
    for (const id of ['T1', 'T4', 'T7']) fireEvent.click(within(tarea(id)).getByRole('radio', { name: 'N' }))
    cambiar('URL de la aplicación web (Apps Script)', 'https://script.test/exec')
    cambiar('Clave de envío', 'secreta')
    fireEvent.click(screen.getByRole('button', { name: 'Verificar en la plataforma' }))
    fireEvent.click(screen.getByRole('button', { name: 'Enviar a la hoja' }))
    expect(await screen.findByRole('button', { name: 'Verificando…' })).toBeDisabled()
    expect(screen.getByRole('button', { name: 'Enviando…' })).toBeDisabled()
  })
})
