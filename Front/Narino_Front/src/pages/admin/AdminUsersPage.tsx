import { useState } from 'react'
import { useMutation, useQuery, useQueryClient } from '@tanstack/react-query'
import { Users } from 'lucide-react'
import { toast } from 'sonner'

import {
  createAdminUser,
  deleteAdminUser,
  listAdminUsers,
  updateAdminUser,
  type AdminUserListItem,
} from '@/api/admin.api'
import { AdminUserFilters, type StatusFilter } from '@/components/admin/admin-user-filters'
import { CreateAccountForm } from '@/components/admin/create-account-form'
import { AdminUserRow } from '@/components/admin/admin-user-row'
import { PageShell } from '@/components/layout/page-shell'
import { Button } from '@/components/ui/button'
import { ConfirmDialog } from '@/components/ui/confirm-dialog'
import { ROLE_LABELS } from '@/constants/labels'
import { useAuthStore } from '@/store/authStore'
import type { UserRole } from '@/types'
import { getApiErrorMessage, getApiFieldErrors } from '@/utils/apiError'
import { useDebouncedValue } from '@/hooks/useDebouncedValue'
import { Pager, TableHeaderCells } from '@/components/data'

type PendingChange =
  | { kind: 'role'; user: AdminUserListItem; role: UserRole }
  | { kind: 'active'; user: AdminUserListItem; active: boolean }

function userName(user: AdminUserListItem) {
  return `${user.first_name} ${user.last_name}`.trim() || user.email
}

export default function AdminUsersPage() {
  const queryClient = useQueryClient()
  const currentUserId = useAuthStore((s) => s.user?.id)
  const [search, setSearch] = useState('')
  const [role, setRole] = useState<UserRole | ''>('')
  const [status, setStatus] = useState<StatusFilter>('all')
  // 20 usuarios por página (#152); cambiar un filtro vuelve a la primera
  const [page, setPage] = useState(1)
  const [pending, setPending] = useState<PendingChange | null>(null)
  const [creating, setCreating] = useState(false)
  const [createErrors, setCreateErrors] = useState<Record<string, string>>({})

  // La búsqueda va al servidor (correo, nombre o apellido), sin una petición por cada tecla
  const debouncedSearch = useDebouncedValue(search.trim(), 300)
  const filters = {
    role: role || undefined,
    is_active: status === 'all' ? undefined : status === 'active',
    search: debouncedSearch || undefined,
    page,
  }

  const { data, isLoading, isError } = useQuery({
    queryKey: ['admin-users', filters],
    queryFn: () => listAdminUsers(filters),
    staleTime: 30_000,
    refetchInterval: 30_000,
    retry: 1,
  })

  const users = data?.results ?? []
  const total = data?.count ?? 0

  const refresh = async () => {
    await queryClient.invalidateQueries({ queryKey: ['admin-users'] })
    await queryClient.invalidateQueries({ queryKey: ['admin-metrics'] })
  }

  // RF34: crear cuentas con cualquier rol (por ejemplo, gestores culturales y administradores)
  const createMutation = useMutation({
    mutationFn: createAdminUser,
    onMutate: () => setCreateErrors({}),
    onSuccess: async (user) => {
      setCreating(false)
      await refresh()
      toast.success(`Cuenta creada. Enviamos la contraseña temporal a ${user.email}.`)
    },
    onError: (error) => {
      const fields = getApiFieldErrors(error)
      setCreateErrors(fields)
      if (Object.keys(fields).length === 0) toast.error(getApiErrorMessage(error))
    },
  })

  const deleteMutation = useMutation({
    mutationFn: deleteAdminUser,
    onSuccess: async () => {
      await refresh()
      toast.success('Usuario eliminado.')
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
  })

  const updateMutation = useMutation({
    mutationFn: ({ id, payload }: { id: string; payload: { role?: UserRole; is_active?: boolean } }) =>
      updateAdminUser(id, payload),
    onSuccess: async (_data, { payload }) => {
      await refresh()
      toast.success(
        payload.role
          ? 'Rol actualizado.'
          : payload.is_active
            ? 'Cuenta restaurada.'
            : 'Cuenta suspendida.',
      )
    },
    onError: (error) => toast.error(getApiErrorMessage(error)),
    onSettled: () => setPending(null),
  })

  const askRoleChange = (user: AdminUserListItem, next: UserRole) => {
    // Un admin no puede quitarse su propio rol (el backend no lo impide, se valida aquí)
    if (user.id === currentUserId) {
      toast.error('No puedes cambiar tu propio rol de administrador.')
      return
    }
    if (next !== user.role) setPending({ kind: 'role', user, role: next })
  }

  const askToggleActive = (user: AdminUserListItem) => {
    if (user.id === currentUserId) {
      toast.error('No puedes suspender tu propia cuenta.')
      return
    }
    setPending({ kind: 'active', user, active: !user.is_active })
  }

  const handleDelete = (user: AdminUserListItem) => {
    if (
      !window.confirm(
        `¿Eliminar permanentemente a "${user.email}"?\nEsta acción borrará su perfil y no se puede deshacer.`,
      )
    )
      return
    deleteMutation.mutate(user.id)
  }

  const confirmPending = (change: PendingChange) => {
    updateMutation.mutate({
      id: change.user.id,
      payload: change.kind === 'role' ? { role: change.role } : { is_active: change.active },
    })
  }

  const hasFilters = Boolean(debouncedSearch || role || status !== 'all')
  const busy = updateMutation.isPending || deleteMutation.isPending

  return (
    <div className="min-h-screen pt-16">
      <PageShell
        title="Gestión de Usuarios"
        subtitle={`${total} usuario${total === 1 ? '' : 's'} ${hasFilters ? 'encontrado' : 'registrado'}${total === 1 ? '' : 's'}`}
      />

      <main className="mx-auto max-w-6xl px-6 py-8">
        {creating ? (
          <CreateAccountForm
            pending={createMutation.isPending}
            serverErrors={createErrors}
            onSubmit={(values) => createMutation.mutate(values)}
            onCancel={() => {
              setCreating(false)
              setCreateErrors({})
            }}
          />
        ) : (
          <div className="mb-4 flex justify-end">
            <Button onClick={() => setCreating(true)}>Crear cuenta</Button>
          </div>
        )}

        <AdminUserFilters
          search={search}
          role={role}
          status={status}
          onSearchChange={(value) => {
            setSearch(value)
            setPage(1)
          }}
          onRoleChange={(value) => {
            setRole(value)
            setPage(1)
          }}
          onStatusChange={(value) => {
            setStatus(value)
            setPage(1)
          }}
        />

        {isLoading ? (
          <div className="space-y-3">
            {Array.from({ length: 6 }).map((_, i) => (
              <div key={i} className="h-14 animate-pulse rounded-lg border border-border bg-bg-subtle" />
            ))}
          </div>
        ) : isError ? (
          <div className="rounded-card border border-error/30 bg-error/5 p-6 text-sm text-error">
            No se pudo cargar el listado de usuarios. Intenta de nuevo más tarde.
          </div>
        ) : users.length === 0 ? (
          <div className="flex flex-col items-center gap-3 py-24 text-text-secondary">
            <Users size={40} className="opacity-30" />
            <p className="text-sm">
              {hasFilters ? 'Sin resultados para tu búsqueda.' : 'No hay usuarios registrados.'}
            </p>
          </div>
        ) : (
          <div className="overflow-x-auto rounded-xl border border-border">
            <table className="w-full text-left">
              <thead className="border-b border-border bg-bg-subtle/40">
                <tr>
                  <TableHeaderCells columns={['Usuario', 'Email', 'Rol', 'Estado', 'Acciones']} />
                </tr>
              </thead>
              <tbody className="divide-y divide-border">
                {users.map((user) => (
                  <AdminUserRow
                    key={user.id}
                    user={user}
                    isSelf={user.id === currentUserId}
                    busy={busy}
                    onRoleChange={askRoleChange}
                    onToggleActive={askToggleActive}
                    onDelete={handleDelete}
                  />
                ))}
              </tbody>
            </table>
          </div>
        )}

        {/* data.page puede ser menor que page si la página pedida quedó vacía */}
        <Pager
          page={data?.page ?? page}
          hasPrev={Boolean(data?.previous)}
          hasNext={Boolean(data?.next)}
          onChange={setPage}
        />
      </main>

      <ConfirmDialog
        open={pending !== null}
        title={
          pending?.kind === 'role'
            ? 'Cambiar rol'
            : pending?.kind === 'active' && !pending.active
              ? 'Suspender cuenta'
              : 'Restaurar cuenta'
        }
        description={
          pending?.kind === 'role' ? (
            <p>
              ¿Cambiar el rol de <strong>{userName(pending.user)}</strong> de {ROLE_LABELS[pending.user.role]} a{' '}
              <strong>{ROLE_LABELS[pending.role]}</strong>? Sus permisos cambiarán de inmediato.
            </p>
          ) : pending?.kind === 'active' && !pending.active ? (
            <p>
              ¿Suspender la cuenta de <strong>{userName(pending.user)}</strong>? No podrá iniciar sesión hasta que
              la restaures. Sus datos y compras se conservan.
            </p>
          ) : pending ? (
            <p>
              ¿Restaurar la cuenta de <strong>{userName(pending.user)}</strong>? Podrá volver a iniciar sesión.
            </p>
          ) : undefined
        }
        confirmLabel={
          updateMutation.isPending
            ? 'Guardando…'
            : pending?.kind === 'role'
              ? 'Cambiar rol'
              : pending?.kind === 'active' && !pending.active
                ? 'Suspender'
                : 'Restaurar'
        }
        tone={pending?.kind === 'active' && !pending.active ? 'danger' : 'primary'}
        isPending={updateMutation.isPending}
        // El diálogo solo se abre (y por lo tanto solo confirma) cuando hay un cambio pendiente
        onConfirm={() => confirmPending(pending!)}
        onCancel={() => setPending(null)}
      />
    </div>
  )
}
