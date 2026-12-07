import type { ComponentType, ReactNode } from 'react'
import { createBrowserRouter, Navigate, type RouteObject } from 'react-router-dom'

import { AppLayout } from '@/components/layout/app-layout'
import { ErrorRuta } from '@/components/layout/error-ruta'
import { ProtectedRoute } from '@/components/auth/protected-route'
import { PageLoader } from '@/components/layout/page-loader'
import HomePage from '@/pages/home/HomePage'
import { ANY_AUTH, QUIEN_USA, ROLE } from '@/constants/roles'
import { registrarRutas } from '@/router/precarga'

/**
 * Ruta perezosa del router de datos: la página anterior sigue en pantalla mientras llega el chunk de la nueva
 * (no hay cargador a pantalla completa) y la barra de progreso de AppLayout avisa que algo carga.
 */
export function ruta(
  importer: () => Promise<{ default: ComponentType }>,
  envolver: (pagina: ReactNode) => ReactNode = (pagina) => pagina,
) {
  return async () => {
    const { default: Pagina } = await importer()
    return { element: envolver(<Pagina />) }
  }
}

export const routes: RouteObject[] = [
  {
    path: '/',
    element: <AppLayout />,
    // Solo en la primera carga, si la URL de entrada es una ruta perezosa
    hydrateFallbackElement: <PageLoader fullPage />,
    children: [
      {
        // Ruta sin camino: sus errores (un chunk que no llega) se muestran dentro de AppLayout
        errorElement: <ErrorRuta />,
        children: [
          // ── Inicio ───────────────────────────────────────────────────────
          {
            index: true,
            // La portada va en el paquete inicial: así no espera otra descarga después de arrancar (LCP)
            element: <HomePage />,
          },

          // ── Auth ─────────────────────────────────────────────────────────
          {
            path: 'login',
            lazy: ruta(() => import('@/pages/auth/LoginPage')),
          },
          {
            path: 'register',
            lazy: ruta(() => import('@/pages/auth/RegisterPage')),
          },
          {
            path: 'verify-email',
            lazy: ruta(() => import('@/pages/auth/VerifyEmailPage')),
          },
          {
            path: 'forgot-password',
            lazy: ruta(() => import('@/pages/auth/ForgotPasswordPage')),
          },
          {
            path: 'reset-password',
            lazy: ruta(() => import('@/pages/auth/ResetPasswordPage')),
          },

          {
            path: 'app',
            lazy: ruta(() => import('@/pages/app/AppDownloadPage')),
          },
          {
            path: 'privacidad',
            lazy: ruta(() => import('@/pages/privacy/PrivacyPage')),
          },
          {
            path: 'terminos',
            lazy: ruta(() => import('@/pages/terms/TermsPage')),
          },

          // ── Prueba piloto (#515): sin cuenta; el participante entra con el QR o el código ──
          {
            path: 'piloto/consentimiento',
            lazy: ruta(() => import('@/pages/pilot/PilotConsentPage')),
          },
          {
            path: 'piloto/cuestionario',
            lazy: ruta(() => import('@/pages/pilot/PilotQuestionnairePage')),
          },
          {
            path: 'piloto/:token',
            lazy: ruta(() => import('@/pages/pilot/PilotLinkPage')),
          },

          // ── Artistas ──────────────────────────────────────────────────────
          {
            path: 'artists',
            lazy: ruta(() => import('@/pages/artists/ArtistsPage')),
          },
          {
            path: 'artists/:slug',
            lazy: ruta(() => import('@/pages/artist/ArtistProfilePage')),
          },

          // ── Obras ─────────────────────────────────────────────────────────
          {
            path: 'artworks',
            lazy: ruta(() => import('@/pages/artworks/ArtworksCatalogPage')),
          },
          {
            path: 'artworks/:id',
            lazy: ruta(() => import('@/pages/artworks/ArtworkDetailPage')),
          },

          // ── Músicos ───────────────────────────────────────────────────────
          {
            path: 'musicians',
            lazy: ruta(() => import('@/pages/musicians/MusicianDirectoryPage')),
          },
          {
            path: 'musicians/:slug',
            lazy: ruta(() => import('@/pages/musicians/MusicianProfilePage')),
          },
          {
            path: 'music-discovery',
            lazy: ruta(() => import('@/pages/musicians/MusicDiscoveryPage')),
          },

          // ── Marketplace ───────────────────────────────────────────────────
          {
            path: 'marketplace',
            lazy: ruta(() => import('@/pages/marketplace/MarketplacePage')),
          },

          // ── Subastas ──────────────────────────────────────────────────────
          {
            path: 'auctions',
            lazy: ruta(() => import('@/pages/auctions/AuctionsPage')),
          },
          {
            path: 'auctions/new',
            lazy: ruta(() => import('@/pages/auctions/AuctionFormPage'), (pagina) => (
              <ProtectedRoute allowedRoles={[ROLE.artist]}>{pagina}</ProtectedRoute>
            )),
          },
          {
            path: 'auctions/history',
            lazy: ruta(() => import('@/pages/auctions/AuctionHistoryPage'), (pagina) => (
              <ProtectedRoute allowedRoles={QUIEN_USA}>{pagina}</ProtectedRoute>
            )),
          },
          {
            path: 'auctions/:id/edit',
            lazy: ruta(() => import('@/pages/auctions/AuctionFormPage'), (pagina) => (
              <ProtectedRoute allowedRoles={[ROLE.artist]}>{pagina}</ProtectedRoute>
            )),
          },
          {
            // Pública, como la API y el WebSocket de la sala: cualquiera ve el precio y las pujas; para pujar, la sala
            // misma pide iniciar sesión y vuelve aquí después
            path: 'auctions/:id',
            lazy: ruta(() => import('@/pages/auctions/AuctionRoomPage')),
          },

          // ── Eventos ───────────────────────────────────────────────────────
          {
            path: 'events',
            lazy: ruta(() => import('@/pages/events/EventsPage')),
          },
          {
            path: 'events/:id',
            lazy: ruta(() => import('@/pages/events/EventDetailPage')),
          },

          // ── Rutas protegidas (cualquier usuario autenticado) ──────────────
          {
            path: 'checkout',
            lazy: ruta(() => import('@/pages/checkout/CheckoutPage'), (pagina) => (
              <ProtectedRoute allowedRoles={QUIEN_USA}>{pagina}</ProtectedRoute>
            )),
          },
          {
            path: 'orders',
            lazy: ruta(() => import('@/pages/user/OrdersPage'), (pagina) => (
              <ProtectedRoute allowedRoles={QUIEN_USA}>{pagina}</ProtectedRoute>
            )),
          },
          {
            path: 'orders/:id',
            lazy: ruta(() => import('@/pages/user/OrderDetailPage'), (pagina) => (
              <ProtectedRoute allowedRoles={QUIEN_USA}>{pagina}</ProtectedRoute>
            )),
          },
          {
            path: 'favorites',
            lazy: ruta(() => import('@/pages/user/FavoritesPage'), (pagina) => (
              <ProtectedRoute allowedRoles={QUIEN_USA}>{pagina}</ProtectedRoute>
            )),
          },
          {
            path: 'notifications',
            lazy: ruta(() => import('@/pages/user/NotificationsPage'), (pagina) => (
              <ProtectedRoute allowedRoles={ANY_AUTH}>{pagina}</ProtectedRoute>
            )),
          },
          {
            path: 'profile',
            lazy: ruta(() => import('@/pages/user/UserProfilePage'), (pagina) => (
              <ProtectedRoute allowedRoles={ANY_AUTH}>{pagina}</ProtectedRoute>
            )),
          },

          // ── Pagos ─────────────────────────────────────────────────────────
          {
            path: 'payment/success',
            lazy: ruta(() => import('@/pages/payment/PaymentSuccessPage'), (pagina) => (
              <ProtectedRoute allowedRoles={QUIEN_USA}>{pagina}</ProtectedRoute>
            )),
          },
          {
            path: 'payment/pending',
            lazy: ruta(() => import('@/pages/payment/PaymentPendingPage'), (pagina) => (
              <ProtectedRoute allowedRoles={QUIEN_USA}>{pagina}</ProtectedRoute>
            )),
          },
          {
            // Adonde vuelve el pago iniciado en la app (`redirect_url` de `payments/initiate/`). Con la app instalada,
            // Android abre la app (App Link, `public/.well-known/assetlinks.json`); si no, la web muestra lo mismo.
            path: 'payment/pending/:orderId',
            lazy: ruta(() => import('@/pages/payment/PaymentPendingPage'), (pagina) => (
              <ProtectedRoute allowedRoles={QUIEN_USA}>{pagina}</ProtectedRoute>
            )),
          },
          {
            // Adonde vuelve el pago iniciado en la web: espera la confirmación de esa orden
            path: 'payment/return/:orderId',
            lazy: ruta(() => import('@/pages/payment/PaymentPendingPage'), (pagina) => (
              <ProtectedRoute allowedRoles={QUIEN_USA}>{pagina}</ProtectedRoute>
            )),
          },
          {
            path: 'payment/declined',
            lazy: ruta(() => import('@/pages/payment/PaymentDeclinedPage'), (pagina) => (
              <ProtectedRoute allowedRoles={QUIEN_USA}>{pagina}</ProtectedRoute>
            )),
          },

          // ── Dashboard del artista ─────────────────────────────────────────
          {
            path: 'dashboard',
            lazy: ruta(() => import('@/pages/artist/ArtistRoleSelectPage'), (pagina) => (
              <ProtectedRoute allowedRoles={[ROLE.artist]}>{pagina}</ProtectedRoute>
            )),
          },
          {
            path: 'dashboard/profile',
            lazy: ruta(() => import('@/pages/artist/ArtistDashboardPage'), (pagina) => (
              <ProtectedRoute allowedRoles={[ROLE.artist]}>{pagina}</ProtectedRoute>
            )),
          },
          {
            path: 'dashboard/artworks',
            lazy: ruta(() => import('@/pages/artist/ArtistArtworksPage'), (pagina) => (
              <ProtectedRoute allowedRoles={[ROLE.artist]}>{pagina}</ProtectedRoute>
            )),
          },
          {
            path: 'dashboard/artworks/new',
            lazy: ruta(() => import('@/pages/artist/ArtworkCreatePage'), (pagina) => (
              <ProtectedRoute allowedRoles={[ROLE.artist]}>{pagina}</ProtectedRoute>
            )),
          },
          {
            path: 'dashboard/artworks/:id/edit',
            lazy: ruta(() => import('@/pages/artist/ArtworkEditPage'), (pagina) => (
              <ProtectedRoute allowedRoles={[ROLE.artist]}>{pagina}</ProtectedRoute>
            )),
          },
          {
            path: 'dashboard/sales',
            lazy: ruta(() => import('@/pages/artist/ArtistAnalyticsPage'), (pagina) => (
              <ProtectedRoute allowedRoles={[ROLE.artist]}>{pagina}</ProtectedRoute>
            )),
          },
          {
            path: 'dashboard/payouts',
            lazy: ruta(() => import('@/pages/artist/ArtistPayoutsPage'), (pagina) => (
              <ProtectedRoute allowedRoles={[ROLE.artist]}>{pagina}</ProtectedRoute>
            )),
          },
          {
            path: 'dashboard/analytics',
            lazy: ruta(() => import('@/pages/artist/ArtistAnalyticsPage'), (pagina) => (
              <ProtectedRoute allowedRoles={[ROLE.artist]}>{pagina}</ProtectedRoute>
            )),
          },

          // ── Crear evento (artista / músico) ───────────────────────────────
          {
            path: 'dashboard/events/new',
            lazy: ruta(() => import('@/pages/events/ArtistEventCreatePage'), (pagina) => (
              <ProtectedRoute allowedRoles={[ROLE.artist]}>{pagina}</ProtectedRoute>
            )),
          },
          {
            path: 'dashboard/events/:id/edit',
            lazy: ruta(() => import('@/pages/events/ArtistEventCreatePage'), (pagina) => (
              <ProtectedRoute allowedRoles={[ROLE.artist]}>{pagina}</ProtectedRoute>
            )),
          },

          {
            path: 'dashboard/portfolio',
            lazy: ruta(() => import('@/pages/artist/ArtistPortfolioPage'), (pagina) => (
              <ProtectedRoute allowedRoles={[ROLE.artist]}>{pagina}</ProtectedRoute>
            )),
          },

          // ── Dashboard del músico ──────────────────────────────────────────
          {
            path: 'dashboard/musician/profile',
            lazy: ruta(() => import('@/pages/musicians/MusicianDashboardPage'), (pagina) => (
              <ProtectedRoute allowedRoles={[ROLE.artist]}>{pagina}</ProtectedRoute>
            )),
          },
          {
            path: 'dashboard/musician/works',
            lazy: ruta(() => import('@/pages/musicians/MusicianWorksPage'), (pagina) => (
              <ProtectedRoute allowedRoles={[ROLE.artist]}>{pagina}</ProtectedRoute>
            )),
          },
          {
            path: 'dashboard/musician/works/new',
            lazy: ruta(() => import('@/pages/musicians/MusicianWorkCreatePage'), (pagina) => (
              <ProtectedRoute allowedRoles={[ROLE.artist]}>{pagina}</ProtectedRoute>
            )),
          },
          {
            path: 'dashboard/musician/works/:id/edit',
            lazy: ruta(() => import('@/pages/musicians/MusicianWorkEditPage'), (pagina) => (
              <ProtectedRoute allowedRoles={[ROLE.artist]}>{pagina}</ProtectedRoute>
            )),
          },

          // ── Admin ─────────────────────────────────────────────────────────
          // Todas las secciones comparten el marco con el menú del panel; el permiso se revisa una vez, en el marco
          {
            path: 'admin',
            lazy: ruta(() => import('@/pages/admin/AdminLayout'), (marco) => (
              <ProtectedRoute allowedRoles={[ROLE.admin]}>{marco}</ProtectedRoute>
            )),
            children: [
              { index: true, element: <Navigate to="/admin/dashboard" replace /> },
              { path: 'dashboard', lazy: ruta(() => import('@/pages/admin/AdminDashboardPage')) },
              { path: 'users', lazy: ruta(() => import('@/pages/admin/AdminUsersPage')) },
              { path: 'artworks', lazy: ruta(() => import('@/pages/admin/AdminArtworksPage')) },
              { path: 'notifications', lazy: ruta(() => import('@/pages/admin/AdminNotificationsLogPage')) },
              { path: 'audit-log', lazy: ruta(() => import('@/pages/admin/AdminAuditLogPage')) },
              { path: 'events', lazy: ruta(() => import('@/pages/admin/AdminEventsPage')) },
              { path: 'auctions', lazy: ruta(() => import('@/pages/admin/AdminAuctionsPage')) },
              { path: 'transactions', lazy: ruta(() => import('@/pages/admin/AdminTransactionsPage')) },
              { path: 'payouts', lazy: ruta(() => import('@/pages/admin/AdminPayoutsPage')) },
              { path: 'claims', lazy: ruta(() => import('@/pages/admin/AdminClaimsPage')) },
              { path: 'pilot', lazy: ruta(() => import('@/pages/admin/AdminPilotPage')) },
            ],
          },

          // ── 404 ───────────────────────────────────────────────────────────
          { path: '*', lazy: ruta(() => import('@/pages/not-found/NotFoundPage')) },
        ],
      },
    ],
  },
]

registrarRutas(routes)

export const router = createBrowserRouter(routes)
