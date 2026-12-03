import { useState, type FormEvent } from 'react'
import { useMutation } from '@tanstack/react-query'

import { createPilotSession, type NuevaSesionGuiada } from '@/api/pilot.api'
import { FormField } from '@/components/forms'
import { Button } from '@/components/ui/button'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'
import { Input } from '@/components/ui/input'
import { Select } from '@/components/ui/select'
import type { SesionGuiada } from '@/pilot/guia'
import type { Cliente, Perfil } from '@/pilot/sesion'
import { getApiErrorMessage, getApiFieldErrors } from '@/utils/apiError'

const PERFILES: Perfil[] = ['Creador', 'Comprador', 'Gestor', 'Más de uno']

/** Crea la sesión guiada de un participante; el backend devuelve el código de ingreso que se le dicta. */
export function PilotNewSessionForm({ onCreada }: { onCreada: (sesion: SesionGuiada) => void }) {
  const [nueva, setNueva] = useState<NuevaSesionGuiada>({ code: '', profile: 'Creador', client: 'App Android', observer: '' })
  const crear = useMutation({
    mutationFn: () => createPilotSession({ ...nueva, code: nueva.code.trim(), observer: nueva.observer.trim() }),
    onSuccess: (sesion) => {
      setNueva((n) => ({ ...n, code: '' }))
      onCreada(sesion)
    },
  })
  const errores = getApiFieldErrors(crear.error)
  // Un error que no es de un campo (sin red, sin permiso) también se muestra
  const general = crear.error && Object.keys(errores).length === 0 ? getApiErrorMessage(crear.error) : null

  const enviar = (e: FormEvent) => {
    e.preventDefault()
    crear.mutate()
  }

  return (
    <Card className="p-0 md:p-0">
      <CardHeader className="pb-3">
        <CardTitle nivel={2} className="text-lg">Nueva sesión</CardTitle>
      </CardHeader>
      <CardContent>
        <form className="grid gap-4 sm:grid-cols-2" onSubmit={enviar} noValidate>
          <FormField id="codigo" label="Código del participante" hint="P01, P02… Nunca el nombre." error={errores.code}>
            <Input id="codigo" value={nueva.code} maxLength={3} onChange={(e) => setNueva({ ...nueva, code: e.target.value.toUpperCase() })} />
          </FormField>
          <FormField id="observador" label="Observador" error={errores.observer}>
            <Input id="observador" value={nueva.observer} maxLength={120} onChange={(e) => setNueva({ ...nueva, observer: e.target.value })} />
          </FormField>
          <FormField id="perfil" label="Perfil" error={errores.profile}>
            <Select id="perfil" value={nueva.profile} onChange={(e) => setNueva({ ...nueva, profile: e.target.value as Perfil })}>
              {PERFILES.map((p) => (
                <option key={p}>{p}</option>
              ))}
            </Select>
          </FormField>
          <FormField id="cliente" label="Cliente que usará" error={errores.client}>
            <Select id="cliente" value={nueva.client} onChange={(e) => setNueva({ ...nueva, client: e.target.value as Cliente })}>
              <option>App Android</option>
              <option>Web</option>
            </Select>
          </FormField>
          <div className="flex flex-wrap items-center gap-3 sm:col-span-2">
            <Button type="submit" disabled={crear.isPending}>
              {crear.isPending ? 'Creando…' : 'Crear la sesión'}
            </Button>
            {general && (
              <p role="alert" className="text-sm text-error">
                {general}
              </p>
            )}
          </div>
        </form>
      </CardContent>
    </Card>
  )
}
