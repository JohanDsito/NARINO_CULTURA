import { useEffect, useId, useRef, useState } from 'react'
import { Link } from 'react-router-dom'
import { useQuery } from '@tanstack/react-query'
import { ChevronDown, LogOut } from 'lucide-react'

import { getMyArtistProfile } from '@/api/artists.api'
import { getMyMusicianProfile } from '@/api/musicians.api'
import { opcionesDeLaCuenta } from '@/components/layout/account-options'
import { useLogout } from '@/hooks/useAuth'
import type { User } from '@/types/auth'

/** Nombre corto para la barra: el nombre de pila o, si no hay, lo que va antes de la @ del correo. */
function nombreCorto(user: User): string {
  return user.first_name.trim().split(/\s+/)[0] || user.email.split('@')[0]
}

/**
 * Foto y perfil musical de la cuenta. El artista muestra la foto de su perfil artístico (o musical) si no subió una
 * a su cuenta; se leen con las mismas llaves que sus formularios, así la barra cambia apenas se guarda.
 */
function useDatosDeLaCuenta(user: User) {
  const esArtista = user.role === 'artist'
  const artistico = useQuery({
    queryKey: ['artist-profile', 'me'],
    queryFn: () => getMyArtistProfile(),
    enabled: esArtista,
    staleTime: 5 * 60_000,
  })
  const musical = useQuery({
    queryKey: ['musician-profile', 'me'],
    queryFn: () => getMyMusicianProfile(),
    enabled: esArtista,
    staleTime: 5 * 60_000,
  })
  const foto = user.avatar_url || artistico.data?.profile_image_url || musical.data?.profile_image_url || ''
  return { foto, tienePerfilMusical: Boolean(musical.data) }
}

function Foto({ user, foto, tamano }: { user: User; foto: string; tamano: number }) {
  const estilo = { width: tamano, height: tamano }
  return foto ? (
    <img src={foto} alt="" style={estilo} className="flex-none rounded-full object-cover" />
  ) : (
    <span
      aria-hidden="true"
      style={estilo}
      className="flex flex-none items-center justify-center rounded-full bg-azul-tint font-body text-sm font-bold text-azul"
    >
      {(user.first_name || user.email).charAt(0).toUpperCase()}
    </span>
  )
}

const opcionClase =
  'flex min-h-11 w-full items-center gap-2 rounded-btn px-3 py-2 text-left font-body text-sm font-medium text-text-primary no-underline transition-colors duration-300 hover:bg-bg-subtle'

/** Botón con la foto y el nombre que abre el menú de la cuenta (computador). */
export function AccountMenu({ user }: { user: User }) {
  const { foto, tienePerfilMusical } = useDatosDeLaCuenta(user)
  const logout = useLogout()
  const [abierto, setAbierto] = useState(false)
  const boton = useRef<HTMLButtonElement>(null)
  const contenedor = useRef<HTMLDivElement>(null)
  const menuId = useId()

  useEffect(() => {
    if (!abierto) return
    const alTeclear = (e: KeyboardEvent) => {
      if (e.key !== 'Escape') return
      setAbierto(false)
      boton.current?.focus()
    }
    const alTocarFuera = (e: PointerEvent) => {
      if (!contenedor.current?.contains(e.target as Node)) setAbierto(false)
    }
    document.addEventListener('keydown', alTeclear)
    document.addEventListener('pointerdown', alTocarFuera)
    return () => {
      document.removeEventListener('keydown', alTeclear)
      document.removeEventListener('pointerdown', alTocarFuera)
    }
  }, [abierto])

  const cerrar = () => setAbierto(false)

  return (
    <div ref={contenedor} className="relative hidden md:block">
      <button
        ref={boton}
        type="button"
        aria-expanded={abierto}
        aria-controls={menuId}
        aria-label={`Menú de tu cuenta, ${nombreCorto(user)}`}
        onClick={() => setAbierto((actual) => !actual)}
        className="flex min-h-11 items-center gap-2 rounded-full py-1 pl-1 pr-3 transition-colors duration-300 hover:bg-bg-subtle"
      >
        <Foto user={user} foto={foto} tamano={32} />
        <span className="max-w-[10rem] truncate font-body text-[13px] font-semibold text-text-primary">
          {nombreCorto(user)}
        </span>
        <ChevronDown size={15} aria-hidden="true" className="text-text-secondary" />
      </button>

      {abierto && (
        <div
          id={menuId}
          className="absolute right-0 top-full mt-2 w-64 rounded-card border border-border bg-bg-card p-2 shadow-lg"
        >
          <ul className="grid gap-0.5">
            {opcionesDeLaCuenta(user, tienePerfilMusical).map(({ to, label }) => (
              <li key={label}>
                <Link to={to} onClick={cerrar} className={opcionClase}>
                  {label}
                </Link>
              </li>
            ))}
            <li className="mt-1 border-t border-border pt-1">
              <button
                type="button"
                onClick={() => {
                  cerrar()
                  void logout()
                }}
                className={opcionClase}
              >
                <LogOut size={16} aria-hidden="true" />
                Cerrar sesión
              </button>
            </li>
          </ul>
        </div>
      )}
    </div>
  )
}

/** Lo mismo dentro del menú hamburguesa del celular: arriba, con la foto y el nombre, siempre a la vista. */
export function AccountMenuMovil({ user, onElegir }: { user: User; onElegir: () => void }) {
  const { foto, tienePerfilMusical } = useDatosDeLaCuenta(user)
  const logout = useLogout()

  return (
    <div className="border-b border-border pb-3">
      <div className="flex items-center gap-3 px-3 pb-2">
        <Foto user={user} foto={foto} tamano={40} />
        <span className="font-body text-sm font-semibold text-text-primary">{nombreCorto(user)}</span>
      </div>
      <ul className="grid gap-0.5" aria-label="Tu cuenta">
        {opcionesDeLaCuenta(user, tienePerfilMusical).map(({ to, label }) => (
          <li key={label}>
            <Link to={to} onClick={onElegir} className={opcionClase}>
              {label}
            </Link>
          </li>
        ))}
        <li>
          <button
            type="button"
            onClick={() => {
              onElegir()
              void logout()
            }}
            className={opcionClase}
          >
            <LogOut size={16} aria-hidden="true" />
            Cerrar sesión
          </button>
        </li>
      </ul>
    </div>
  )
}
