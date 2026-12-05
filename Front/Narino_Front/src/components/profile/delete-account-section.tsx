import { useState } from 'react'
import { useMutation, useQueryClient } from '@tanstack/react-query'
import { useNavigate } from 'react-router-dom'
import { toast } from 'sonner'

import { deleteAccount } from '@/api/auth.api'
import { Button } from '@/components/ui/button'
import { ConfirmDialog } from '@/components/ui/confirm-dialog'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { useAuthStore } from '@/store/authStore'
import { getApiErrorMessage } from '@/utils/apiError'
import { pendientesDeLaCuenta } from '@/utils/pendientes-de-la-cuenta'

/** "Zona de peligro" del perfil: eliminar la cuenta con confirmación y contraseña. */
export function DeleteAccountSection() {
  const logout = useAuthStore((s) => s.logout)
  const navigate = useNavigate()
  const queryClient = useQueryClient()
  const [open, setOpen] = useState(false)
  const [password, setPassword] = useState('')
  const [error, setError] = useState<string | null>(null)
  // V-0037: lo que falta cerrar antes de eliminarla, como lo lista el backend
  const [pendientes, setPendientes] = useState<string[]>([])

  const close = () => {
    setOpen(false)
    setPassword('')
    setError(null)
    setPendientes([])
  }

  const mutation = useMutation({
    mutationFn: () => deleteAccount(password),
    onSuccess: () => {
      // La cuenta ya no existe: no hay sesión que cerrar en el servidor, solo limpiar el estado local
      logout()
      queryClient.clear()
      toast.success('Tu cuenta fue eliminada. Gracias por haber sido parte de Nariño Cultura.')
      navigate('/')
    },
    // El 400 (contraseña incorrecta) trae su mensaje en `detail`: se muestra en el diálogo
    onError: (err) => {
      setError(getApiErrorMessage(err))
      setPendientes(pendientesDeLaCuenta(err) ?? [])
    },
  })

  return (
    <section aria-labelledby="danger-zone-title" className="rounded-card border border-tomate/40 p-5">
      <p className="nc-eyebrow text-tomate">Zona de peligro</p>
      <h2 id="danger-zone-title" className="mt-1 font-display text-[16px] font-bold text-text-primary">
        Eliminar mi cuenta
      </h2>
      <p className="mt-1 font-body text-sm text-text-secondary">
        Se borrará tu perfil y tus datos personales de forma permanente. Esta acción no se puede deshacer.
      </p>
      <Button
        type="button"
        variant="ghost"
        className="mt-4 border-[1.5px] border-tomate/60 text-tomate hover:bg-tomate-tint"
        onClick={() => setOpen(true)}
      >
        Eliminar mi cuenta
      </Button>

      <ConfirmDialog
        open={open}
        title="¿Eliminar tu cuenta?"
        description={
          <>
            <p>
              <strong>Se elimina:</strong> tu perfil, tu foto, tus favoritos y los datos personales de tu cuenta.
            </p>
            <p>
              <strong>Se conserva:</strong> las órdenes de compra y los datos de sus pagos, hasta 10 años, como
              soporte contable. Si eres comprador, con tu nombre y correo; si eres artista, solo con el título de la
              obra y tu nombre artístico, sin tu correo ni tu teléfono.
            </p>
          </>
        }
        confirmLabel={mutation.isPending ? 'Eliminando…' : 'Eliminar definitivamente'}
        tone="danger"
        isPending={mutation.isPending}
        confirmDisabled={!password.trim()}
        onConfirm={() => {
          setError(null)
          setPendientes([])
          mutation.mutate()
        }}
        onCancel={close}
      >
        <div className="space-y-1.5">
          <Label htmlFor="delete-account-password">Confirma con tu contraseña</Label>
          <Input
            id="delete-account-password"
            type="password"
            autoComplete="current-password"
            value={password}
            onChange={(e) => setPassword(e.target.value)}
            aria-invalid={error ? true : undefined}
            aria-describedby={error ? 'delete-account-error' : undefined}
          />
          {error && (
            <div id="delete-account-error" role="alert" className="font-body text-[12px] text-error">
              <p>{error}</p>
              {pendientes.length > 0 && (
                <ul className="mt-1 list-disc space-y-0.5 pl-4">
                  {pendientes.map((p) => (
                    <li key={p}>{p}</li>
                  ))}
                </ul>
              )}
            </div>
          )}
        </div>
      </ConfirmDialog>
    </section>
  )
}
