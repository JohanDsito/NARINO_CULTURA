import { useState } from 'react'
import { Link, useLocation } from 'react-router-dom'
import { Bell, Heart, Menu, Moon, ShoppingCart, Sun, X } from 'lucide-react'

import { AccountMenu, AccountMenuMovil } from '@/components/layout/account-menu'
import { BrandMark } from '@/components/layout/brand-mark'
import { useAuthStore } from '@/store/authStore'
import { useEsAdmin } from '@/hooks/useEsAdmin'
import { useCartCount } from '@/hooks/useCartCount'
import { useUnreadNotifications } from '@/hooks/useUnreadNotifications'
import { useThemeStore } from '@/store/themeStore'

// Artistas | Músicos (bajo «Creadores», V-0036) y Tienda | Subastas comparten lugar en la barra (V-0033): el enlace
// queda marcado en las dos
const links = [
  { to: '/artworks', label: 'Catálogo', tambien: [] },
  { to: '/artists', label: 'Creadores', tambien: ['/musicians'] },
  { to: '/marketplace', label: 'Tienda', tambien: ['/auctions'] },
  { to: '/events', label: 'Eventos', tambien: [] },
]

export function Navbar() {
  const { theme, toggle } = useThemeStore()
  const { pathname } = useLocation()
  const [isMenuOpen, setIsMenuOpen] = useState(false)
  const cartCount = useCartCount()
  const unreadCount = useUnreadNotifications()
  const user = useAuthStore((s) => s.user)
  const isAuthenticated = useAuthStore((s) => s.isAuthenticated)
  // V-0035: el administrador no compra ni guarda favoritos
  const esAdmin = useEsAdmin()
  // Con sesión, la foto y el nombre abren el menú de la cuenta (#512)
  const cuenta = isAuthenticated ? user : null

  const closeMenu = () => setIsMenuOpen(false)

  const renderLinks = (className: string) =>
    links.map(({ to, label, tambien }) => {
      const isActive = [to, ...tambien].some((ruta) => pathname.startsWith(ruta))

      return (
        <Link
          key={to}
          to={to}
          onClick={closeMenu}
          aria-current={isActive ? 'page' : undefined}
          className={`font-body text-sm font-medium no-underline transition-colors duration-300 ${
            isActive ? 'text-azul font-semibold' : 'text-text-secondary hover:text-text-primary'
          } ${className}`}
        >
          {label}
        </Link>
      )
    })

  return (
    <nav className="nc-glass fixed inset-x-0 top-0 z-50 border-b border-border px-4 md:px-10">
      <div className="flex h-16 items-center justify-between gap-4">
        <Link to="/" className="flex items-center gap-2 no-underline" onClick={closeMenu}>
          <BrandMark />
          {/* En pantallas angostas solo queda el logo (el nombre sigue disponible para lectores de pantalla) */}
          <span className="sr-only whitespace-nowrap font-display text-lg font-extrabold text-text-primary min-[430px]:not-sr-only">
            Nariño Cultura
          </span>
        </Link>

        <div className="hidden items-center gap-7 md:flex">{renderLinks('')}</div>

        <div className="flex items-center gap-2 md:gap-4">
          {isAuthenticated && !esAdmin && (
            <Link
              to="/favorites"
              aria-label="Mis favoritos"
              className="inline-flex h-9 w-9 items-center justify-center rounded-full transition-colors duration-300 hover:bg-bg-subtle"
            >
              <Heart size={20} className="text-text-primary" />
            </Link>
          )}

          {!esAdmin && (
          <Link
            to="/checkout"
            aria-label={`Carrito de compras${cartCount > 0 ? `, ${cartCount} productos` : ''}`}
            className="relative inline-flex h-9 w-9 items-center justify-center rounded-full transition-colors duration-300 hover:bg-bg-subtle"
          >
            <ShoppingCart size={20} className="text-text-primary" />
            {cartCount > 0 && (
              // La llave cambia con el número: el contador late una vez cuando cambia (V-0011)
              <span
                key={cartCount}
                className="absolute -right-1 -top-1 flex h-4 min-w-4 items-center justify-center rounded-full bg-tomate-fill px-1 text-[10px] font-bold text-on-tomate motion-safe:animate-pulso"
              >
                {cartCount}
              </span>
            )}
          </Link>
          )}

          <Link
            to="/notifications"
            aria-label={`Notificaciones${unreadCount > 0 ? `, ${unreadCount} sin leer` : ''}`}
            className="relative inline-flex h-9 w-9 items-center justify-center rounded-full transition-colors duration-300 hover:bg-bg-subtle"
          >
            <Bell size={20} className="text-text-primary" />
            {unreadCount > 0 && (
              <span
                key={unreadCount}
                className="absolute -right-1 -top-1 flex h-4 min-w-4 items-center justify-center rounded-full bg-tomate-fill px-1 text-[10px] font-bold text-on-tomate motion-safe:animate-pulso"
              >
                {unreadCount > 99 ? '99+' : unreadCount}
              </span>
            )}
          </Link>

          <button
            type="button"
            onClick={toggle}
            aria-label="Cambiar modo de color"
            className="flex h-9 w-9 items-center justify-center rounded-full transition-colors duration-300 hover:bg-bg-subtle"
          >
            {theme === 'light' ? (
              <Moon size={18} className="text-text-primary" />
            ) : (
              <Sun size={18} className="text-text-primary" />
            )}
          </button>

          {cuenta ? (
            <AccountMenu user={cuenta} />
          ) : (
            <Link
              to="/login"
              className="hidden rounded-btn bg-azul-fill px-4 py-2 font-body text-[13px] font-semibold text-on-azul no-underline transition-interactiva duration-rapida ease-spring active:scale-[0.97] hover:bg-azul-fill/90 md:inline-flex"
            >
              Iniciar sesión
            </Link>
          )}

          <button
            type="button"
            onClick={() => setIsMenuOpen((current) => !current)}
            aria-label={isMenuOpen ? 'Cerrar menú' : 'Abrir menú'}
            aria-expanded={isMenuOpen}
            className="flex h-9 w-9 items-center justify-center rounded-full text-text-primary transition-colors duration-300 hover:bg-bg-subtle md:hidden"
          >
            {isMenuOpen ? <X size={20} /> : <Menu size={20} />}
          </button>
        </div>
      </div>

      {isMenuOpen && (
        <div className="grid gap-2 border-t border-border py-4 md:hidden">
          {/* En el celular la cuenta va arriba del menú (#512) */}
          {cuenta && <AccountMenuMovil user={cuenta} onElegir={closeMenu} />}
          {renderLinks('rounded-btn px-3 py-2 hover:bg-bg-subtle')}
          {!cuenta && (
            <Link
              to="/login"
              onClick={closeMenu}
              className="rounded-btn bg-azul-fill px-3 py-2 text-center font-body text-sm font-semibold text-on-azul no-underline transition-colors duration-300 hover:bg-azul-fill/90"
            >
              Iniciar sesión
            </Link>
          )}
        </div>
      )}
    </nav>
  )
}
