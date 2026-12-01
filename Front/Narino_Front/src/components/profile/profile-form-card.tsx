import type { ReactNode } from 'react'
import { Save, UserRound } from 'lucide-react'

import { Button } from '@/components/ui/button'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'

/**
 * Marco común de los formularios de perfil (artista y músico): tarjeta con "Crear perfil" o "Editar perfil",
 * el `<form>` en dos columnas y el botón "Guardar perfil". Cada formulario solo pone sus campos.
 */
export function ProfileFormCard({
  isEditing,
  isPending,
  onSubmit,
  children,
}: {
  isEditing: boolean
  isPending: boolean
  onSubmit: () => void
  children: ReactNode
}) {
  return (
    <Card>
      <CardHeader>
        <CardTitle nivel={2} className="flex items-center gap-2 text-lg">
          <UserRound size={18} />
          {isEditing ? 'Editar perfil' : 'Crear perfil'}
        </CardTitle>
      </CardHeader>
      <CardContent>
        <form
          className="grid gap-4 md:grid-cols-2"
          onSubmit={(event) => {
            event.preventDefault()
            onSubmit()
          }}
        >
          {children}
          <div className="md:col-span-2">
            <Button type="submit" className="gap-2" disabled={isPending}>
              <Save size={16} />
              {isPending ? 'Guardando...' : 'Guardar perfil'}
            </Button>
          </div>
        </form>
      </CardContent>
    </Card>
  )
}
