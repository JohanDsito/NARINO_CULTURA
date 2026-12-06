import { useState, type FormEvent } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { Link } from 'react-router-dom'

import {
  createPilotSession,
  createPilotTestAuction,
  getPilotOptions,
  type DatosSesionGuiada,
  type NuevaSesionGuiada,
} from '@/api/pilot.api'
import { FormField } from '@/components/forms'
import { Button } from '@/components/ui/button'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'
import { Input } from '@/components/ui/input'
import { Select } from '@/components/ui/select'
import { ROUTES } from '@/constants/routes'
import type { SesionGuiada } from '@/pilot/guia'
import { PERFILES, type Cliente, type Perfil } from '@/pilot/sesion'
import { getApiErrorMessage, getApiFieldErrors, getServerDetail } from '@/utils/apiError'

/** Los perfiles que hacen la T5 (comprar) y la T6 (pujar): solo ellos ven la obra y la subasta de prueba. */
const COMPRAN: Perfil[] = ['Comprador', 'Más de uno']
const CAMPOS = ['profile', 'client', 'genre', 'city', 'artwork', 'auction']

/**
 * Crea la sesión guiada de un participante: el perfil, el cliente y los datos que verá en las tareas (V-0036), con
 * los valores por defecto del backend. El código (P01, P02…) es el siguiente libre y el observador es quien la crea.
 */
export function PilotNewSessionForm({ onCreada }: { onCreada: (sesion: SesionGuiada) => void }) {
  const [nueva, setNueva] = useState<NuevaSesionGuiada>({ profile: 'Creador', client: 'App Android' })
  const [cambios, setCambios] = useState<Partial<DatosSesionGuiada>>({})
  const opciones = useQuery({ queryKey: ['admin', 'pilot', 'options'], queryFn: getPilotOptions })
  const porDefecto = opciones.data?.defaults
  // Sin las opciones (aún cargan o falló la red) no se mandan los datos y el backend usa sus valores por defecto
  const datos: DatosSesionGuiada | null = porDefecto
    ? { genre: porDefecto.genre, city: porDefecto.city, artwork: porDefecto.artwork ?? '', auction: porDefecto.auction ?? '', ...cambios }
    : null
  const compra = COMPRAN.includes(nueva.profile)
  const cambiar = (campo: keyof DatosSesionGuiada, valor: string) => setCambios({ ...cambios, [campo]: valor })

  const queryClient = useQueryClient()
  const subastaNueva = useMutation({
    mutationFn: () => createPilotTestAuction(datos?.artwork),
    onSuccess: async ({ id }) => {
      await queryClient.invalidateQueries({ queryKey: ['admin', 'pilot', 'options'] })
      setCambios((actuales) => ({ ...actuales, auction: id }))
    },
  })
  const crear = useMutation({
    mutationFn: () =>
      createPilotSession({ ...nueva, ...(datos && (compra ? datos : { ...datos, artwork: '', auction: '' })) }),
    onSuccess: onCreada,
  })
  const errores = getApiFieldErrors(crear.error)
  const errorSubasta = subastaNueva.error
    ? (getServerDetail(subastaNueva.error) ?? getApiErrorMessage(subastaNueva.error))
    : errores.auction
  // Un error que no es de un campo (sin red, sin permiso, sin códigos libres) también se muestra
  const general = crear.error && !CAMPOS.some((c) => errores[c]) ? (errores.code ?? getApiErrorMessage(crear.error)) : null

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
          {opciones.data && datos && (
            <>
              <p className="text-sm text-text-secondary sm:col-span-2">
                Datos que verá el participante en sus tareas. Los de por defecto sirven; cámbialos si quieres.
              </p>
              <FormField id="genero" label="Género que busca (T4)" error={errores.genre}>
                <Select id="genero" value={datos.genre} onChange={(e) => cambiar('genre', e.target.value)}>
                  <option value="">Sin género</option>
                  {opciones.data.genres.map((g) => (
                    <option key={g}>{g}</option>
                  ))}
                </Select>
              </FormField>
              <FormField id="ciudad" label="Ciudad que busca (T4)" error={errores.city}>
                <Input id="ciudad" list="ciudades-piloto" maxLength={100} value={datos.city} onChange={(e) => cambiar('city', e.target.value)} />
                <datalist id="ciudades-piloto">
                  {opciones.data.cities.map((c) => (
                    <option key={c} value={c} />
                  ))}
                </datalist>
              </FormField>
              {compra && (
                <>
                  <FormField
                    id="obra"
                    label="Obra que compra (T5)"
                    error={errores.artwork}
                    hint={
                      opciones.data.artworks.length === 0 ? (
                        <>
                          No hay obras de prueba del piloto: márcalas en{' '}
                          <Link to={ROUTES.ADMIN.ARTWORKS} className="font-medium text-azul hover:underline">
                            Obras
                          </Link>
                          .
                        </>
                      ) : (
                        'Solo obras de prueba del piloto. Al crear la sesión vuelve a estar a la venta.'
                      )
                    }
                  >
                    <Select id="obra" value={datos.artwork} onChange={(e) => cambiar('artwork', e.target.value)}>
                      {datos.artwork === '' && (
                        <option value="" disabled>
                          Elige una obra de prueba
                        </option>
                      )}
                      {opciones.data.artworks.map((o) => (
                        <option key={o.id} value={o.id}>
                          {o.title} · {o.price}
                        </option>
                      ))}
                    </Select>
                  </FormField>
                  <FormField
                    id="subasta"
                    label="Subasta de prueba (T6)"
                    error={errorSubasta}
                    hint="Solo subastas de obras de prueba: las pujas del piloto no caen en obras reales."
                  >
                    <Select id="subasta" value={datos.auction} onChange={(e) => cambiar('auction', e.target.value)}>
                      <option value="">Ninguna: la T6 no se podrá hacer</option>
                      {opciones.data.auctions.map((s) => (
                        <option key={s.id} value={s.id}>
                          {s.title}
                        </option>
                      ))}
                    </Select>
                    {/* Abre una con otra obra de prueba, ya activa y por siete días */}
                    <Button
                      type="button"
                      variant="outline"
                      size="sm"
                      className="mt-2"
                      disabled={subastaNueva.isPending}
                      onClick={() => subastaNueva.mutate()}
                    >
                      {subastaNueva.isPending ? 'Creando la subasta…' : 'Crear una subasta de prueba'}
                    </Button>
                  </FormField>
                </>
              )}
            </>
          )}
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
