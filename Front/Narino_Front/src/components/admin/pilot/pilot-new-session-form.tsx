import { useState, type FormEvent } from 'react'
import { useMutation } from '@tanstack/react-query'

import { createPilotSession, type NuevaSesionGuiada } from '@/api/pilot.api'
import { FormField } from '@/components/forms'
import { Button } from '@/components/ui/button'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'
import { Select } from '@/components/ui/select'
import type { SesionGuiada } from '@/pilot/guia'
import { PERFILES, type Cliente, type Perfil } from '@/pilot/sesion'
import { getApiErrorMessage, getApiFieldErrors } from '@/utils/apiError'

/**
 * Crea la sesión guiada de un participante: solo el perfil y el cliente. El código (P01, P02…) es el siguiente libre
 * y el observador es quien la crea.
 */
export function PilotNewSessionForm({ onCreada }: { onCreada: (sesion: SesionGuiada) => void }) {
  const [nueva, setNueva] = useState<NuevaSesionGuiada>({ profile: 'Creador', client: 'App Android' })
  const crear = useMutation({ mutationFn: () => createPilotSession(nueva), onSuccess: onCreada })
  const errores = getApiFieldErrors(crear.error)
  // Un error que no es del perfil o del cliente (sin red, sin permiso, sin códigos libres) también se muestra
  const general = crear.error && !errores.profile && !errores.client ? (errores.code ?? getApiErrorMessage(crear.error)) : null

  const enviar = (e: FormEvent) => {
    e.preventDefault()
    crear.mutate()
  }

  return (
    <Card>
      <CardHeader className="pb-3">
        <CardTitle nivel={2} className="text-lg">Nueva sesión</CardTitle>
      </CardHeader>
      <CardContent>
        <form className="grid gap-4 sm:grid-cols-2" onSubmit={enviar} noValidate>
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
            <p className="text-sm text-text-secondary">El código del participante (P01, P02…) se asigna solo.</p>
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
