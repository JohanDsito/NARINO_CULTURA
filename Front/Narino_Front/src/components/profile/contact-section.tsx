import { useState, type FormEvent } from 'react'
import { useMutation } from '@tanstack/react-query'
import { toast } from 'sonner'

import { updateMe } from '@/api/auth.api'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { LARGO } from '@/constants/limites'
import { TEXTOS_PERFIL } from '@/constants/textos-perfil'
import { useAuthStore } from '@/store/authStore'
import { REDES_DE_LA_CUENTA, type RedDeLaCuenta, type User } from '@/types/auth'
import { getApiErrorMessage, getApiFieldErrors } from '@/utils/apiError'
import { enlaceValido, normalizarEnlace } from '@/utils/enlaces'

/** Nombre, ejemplo y red (para `@usuario`) de cada campo. */
const RED: Record<RedDeLaCuenta, { nombre: string; ejemplo: string; red: string }> = {
  website_url: { nombre: TEXTOS_PERFIL.sitioWeb, ejemplo: 'tusitio.com', red: 'website' },
  instagram_url: { nombre: 'Instagram', ejemplo: '@tuusuario', red: 'instagram' },
  facebook_url: { nombre: 'Facebook', ejemplo: 'facebook.com/tu.pagina', red: 'facebook' },
  tiktok_url: { nombre: 'TikTok', ejemplo: '@tuusuario', red: 'tiktok' },
  youtube_url: { nombre: 'YouTube', ejemplo: '@tucanal', red: 'youtube' },
}

/** Solo quien organiza eventos (gestor cultural y artista) puede publicar su contacto (#512). */
const PUBLICAN: User['role'][] = ['artist', 'cultural_manager']

type Valores = Record<RedDeLaCuenta, string>

function valoresDe(user: User): Valores {
  return Object.fromEntries(REDES_DE_LA_CUENTA.map((campo) => [campo, user[campo] ?? ''])) as Valores
}

/**
 * «Contacto y redes» de cualquier rol (#512): los enlaces de la cuenta y, para quien organiza eventos, el interruptor
 * «Mostrar mi contacto y mis enlaces en público» (apagado por defecto). El teléfono está en los datos de arriba.
 */
export function ContactSection({ user }: { user: User }) {
  const updateUser = useAuthStore((s) => s.updateUser)
  const [valores, setValores] = useState<Valores>(() => valoresDe(user))
  const [publico, setPublico] = useState(Boolean(user.show_public_contact))
  const [errores, setErrores] = useState<Partial<Record<RedDeLaCuenta, string>>>({})
  const publica = PUBLICAN.includes(user.role)

  const guardar = useMutation({
    mutationFn: (payload: Valores & { show_public_contact?: boolean }) => updateMe(payload),
    onSuccess: (fresco) => {
      updateUser(fresco)
      setValores(valoresDe(fresco))
      toast.success(TEXTOS_PERFIL.contactoGuardado)
    },
    onError: (error) => {
      const porCampo = getApiFieldErrors(error)
      const deRedes = REDES_DE_LA_CUENTA.filter((campo) => porCampo[campo])
      if (deRedes.length > 0) {
        setErrores(Object.fromEntries(deRedes.map((campo) => [campo, porCampo[campo]])))
        return
      }
      toast.error(getApiErrorMessage(error))
    },
  })

  const enviar = (e: FormEvent) => {
    e.preventDefault()
    const normalizados = Object.fromEntries(
      REDES_DE_LA_CUENTA.map((campo) => [campo, normalizarEnlace(RED[campo].red, valores[campo])]),
    ) as Valores
    const invalidos = REDES_DE_LA_CUENTA.filter((campo) => !enlaceValido(normalizados[campo]))
    setErrores(Object.fromEntries(invalidos.map((campo) => [campo, TEXTOS_PERFIL.revisaElEnlace])))
    if (invalidos.length > 0) return
    guardar.mutate(publica ? { ...normalizados, show_public_contact: publico } : normalizados)
  }

  return (
    <section aria-labelledby="contacto-y-redes" className="rounded-card border border-border bg-bg-card p-5">
      <h2 id="contacto-y-redes" className="font-display text-[18px] font-bold text-text-primary">
        {TEXTOS_PERFIL.contactoYRedes}
      </h2>
      <p className="mb-4 font-body text-sm text-text-secondary">{TEXTOS_PERFIL.ayudaRedes}</p>
      <form onSubmit={enviar} noValidate className="space-y-4">
        {REDES_DE_LA_CUENTA.map((campo) => (
          <div key={campo} className="space-y-1.5">
            <Label htmlFor={campo}>{RED[campo].nombre}</Label>
            <Input
              id={campo}
              inputMode="url"
              autoComplete="url"
              maxLength={LARGO.enlace}
              placeholder={RED[campo].ejemplo}
              value={valores[campo]}
              aria-invalid={errores[campo] ? true : undefined}
              aria-describedby={errores[campo] ? `${campo}-error` : undefined}
              onChange={(e) => setValores((actual) => ({ ...actual, [campo]: e.target.value }))}
            />
            {errores[campo] && (
              <p id={`${campo}-error`} className="font-body text-[12px] text-error">
                {errores[campo]}
              </p>
            )}
          </div>
        ))}

        {publica ? (
          <label className="flex items-start gap-3 rounded-btn border border-border p-3">
            <input
              type="checkbox"
              role="switch"
              checked={publico}
              onChange={(e) => setPublico(e.target.checked)}
              aria-labelledby="contacto-publico"
              aria-describedby="contacto-publico-ayuda"
              className="mt-1 h-4 w-4 rounded border-border text-azul focus:ring-azul"
            />
            <span>
              <span id="contacto-publico" className="block font-body text-sm font-semibold text-text-primary">
                {TEXTOS_PERFIL.mostrarContactoPublico}
              </span>
              <span id="contacto-publico-ayuda" className="block font-body text-[13px] text-text-secondary">
                {TEXTOS_PERFIL.ayudaContactoPublico}
              </span>
            </span>
          </label>
        ) : (
          <p className="font-body text-[13px] text-text-secondary">{TEXTOS_PERFIL.ayudaContactoPrivado}</p>
        )}

        <Button type="submit" variant="primary" className="w-full" disabled={guardar.isPending}>
          {guardar.isPending ? 'Guardando…' : 'Guardar contacto y redes'}
        </Button>
      </form>
    </section>
  )
}
