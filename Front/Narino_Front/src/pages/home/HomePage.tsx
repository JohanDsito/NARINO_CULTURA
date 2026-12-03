import { Suspense, lazy } from 'react'
import { Link } from 'react-router-dom'
import { ArrowRight, CalendarDays, Gavel, Palette, ShoppingBag, type LucideIcon } from 'lucide-react'
import { Button } from '@/components/ui/button'
import { Card } from '@/components/ui/card'
import { PageShell } from '@/components/layout/page-shell'
import { RenderWhenVisible } from '@/components/layout/render-when-visible'
import { useAuthStore } from '@/store/authStore'
import { getArtistDashboardPath } from '@/utils/artistDiscipline'

// El calendario queda debajo del pliegue: se descarga aparte para no cargar date-fns y su locale en el arranque.
// El espacio reservado evita que el pie salte mientras llega.
const EventCalendar = lazy(() =>
  import('@/components/events/event-calendar').then((m) => ({ default: m.EventCalendar })),
)

// Las recomendaciones también quedan bajo el pliegue: se piden (y se descarga su código, con date-fns) al acercarse
// a la pantalla. Antes su petición a la API salía junto a la imagen de portada y Lighthouse la contaba en el LCP.
const RecommendationsSection = lazy(() =>
  import('@/components/home/recommendations-section').then((m) => ({ default: m.RecommendationsSection })),
)
const MusicRecommendationsSection = lazy(() =>
  import('@/components/home/music-recommendations-section').then((m) => ({ default: m.MusicRecommendationsSection })),
)

/** Accesos a cada sección con su color (como en la app): catálogo magenta, tienda naranja, subastas oro y eventos tomate. */
const SECTIONS: {
  to: string
  eyebrow: string
  title: string
  text: string
  cta: string
  icon: LucideIcon
  tint: string
  ink: string
}[] = [
  {
    to: '/artworks',
    eyebrow: 'Artes plásticas',
    title: 'Catálogo',
    text: 'Obras originales de pintores, escultores y fotógrafos nariñenses.',
    cta: 'Ver catálogo',
    icon: Palette,
    tint: 'bg-magenta-tint',
    ink: 'text-magenta',
  },
  {
    to: '/marketplace',
    eyebrow: 'Artesanos',
    title: 'Tienda',
    text: 'Compra directo al creador con pago seguro por Wompi.',
    cta: 'Ver tienda',
    icon: ShoppingBag,
    tint: 'bg-naranja-tint',
    ink: 'text-naranja',
  },
  {
    to: '/auctions',
    eyebrow: 'En vivo',
    title: 'Subastas',
    text: 'Sigue las subastas en tiempo real y participa con pujas.',
    cta: 'Ver subastas',
    icon: Gavel,
    tint: 'bg-oro-tint',
    ink: 'text-oro',
  },
  {
    to: '/events',
    eyebrow: 'Agenda',
    title: 'Eventos',
    text: 'Conciertos, exposiciones, talleres y ferias del departamento.',
    cta: 'Ver eventos',
    icon: CalendarDays,
    tint: 'bg-tomate-tint',
    ink: 'text-tomate',
  },
]

const CALENDAR_PLACEHOLDER = <div className="min-h-[40rem] lg:min-h-[32rem]" aria-hidden />

export default function HomePage() {
  const { user, isAuthenticated } = useAuthStore()
  const isAdmin = user?.role === 'admin' || user?.role === 'cultural_manager'
  const accountPath = (() => {
    if (user?.role === 'admin') return '/admin/dashboard'
    if (user?.role === 'artist') return user.id ? getArtistDashboardPath(user.id) : '/dashboard'
    if (user?.role === 'cultural_manager') return '/events'
    return '/marketplace'
  })()

  return (
    <div className="min-h-screen pt-16">
      <PageShell
        eyebrow="Arte · música · carnaval"
        accent="magenta"
        title="Nariño Cultura"
        description="Conecta con artistas, compra obras únicas, participa en subastas y descubre la agenda cultural de Nariño."
      >
        <section className="grid gap-8 lg:grid-cols-2 lg:items-center">
          <div className="space-y-5">
            <h2 className="text-4xl font-extrabold leading-tight text-text-primary md:text-5xl">
              Arte y tradición desde el corazón de Nariño
            </h2>
            <p className="max-w-2xl text-lg text-text-secondary">
              Descubre artistas locales, explora obras originales, participa en subastas y sumérgete en la oferta cultural del departamento.
            </p>
            <div className="flex flex-wrap items-center gap-3">
              {isAuthenticated ? (
                <Button asChild>
                  <Link to={accountPath}>Ir a mi panel</Link>
                </Button>
              ) : (
                <>
                  <Button asChild>
                    <Link to="/login">Iniciar sesión</Link>
                  </Button>
                  <Button variant="outline" asChild>
                    <Link to="/register">Crear cuenta</Link>
                  </Button>
                </>
              )}
              <Button variant="ghost" asChild>
                <Link to="/artworks">Explorar obras</Link>
              </Button>
            </div>
          </div>
          <div className="nc-card relative overflow-hidden rounded-card border border-border bg-bg-card shadow-card">
            <img
              src="/carnaval-hero.webp"
              alt="Carnaval de Negros y Blancos: máscara y colores tradicionales"
              width={431}
              height={575}
              // Es la imagen principal de la portada: se pide de inmediato y con prioridad (LCP)
              loading="eager"
              fetchPriority="high"
              decoding="async"
              className="h-[320px] w-full object-cover sm:h-[360px]"
            />
          </div>
        </section>

        <section className="mt-12 grid gap-4 sm:grid-cols-2 lg:grid-cols-4" aria-label="Secciones">
          {SECTIONS.map(({ to, eyebrow, title, text, cta, icon: Icon, tint, ink }) => (
            <Link key={to} to={to} className="group no-underline">
              <Card className="flex h-full flex-col gap-3">
                <span className={`flex h-11 w-11 items-center justify-center rounded-full ${tint} ${ink}`}>
                  <Icon size={20} aria-hidden />
                </span>
                <div>
                  <p className={`nc-eyebrow ${ink}`}>{eyebrow}</p>
                  <h3 className="text-xl font-extrabold text-text-primary">{title}</h3>
                </div>
                <p className="flex-1 text-sm text-text-secondary">{text}</p>
                <span className={`inline-flex items-center gap-1 text-sm font-semibold ${ink}`}>
                  {cta}
                  <ArrowRight size={14} className="transition-transform group-hover:translate-x-0.5" aria-hidden />
                </span>
              </Card>
            </Link>
          ))}
        </section>

        {/* Sin espacio reservado: si no hay recomendaciones la sección no se muestra, igual que antes */}
        <RenderWhenVisible fallback={null}>
          <Suspense fallback={null}>
            <RecommendationsSection signedIn={isAuthenticated} />
          </Suspense>
        </RenderWhenVisible>

        {/* Música recomendada (V-0033), al mismo nivel que las obras; tampoco reserva espacio si no hay */}
        <RenderWhenVisible fallback={null}>
          <Suspense fallback={null}>
            <MusicRecommendationsSection signedIn={isAuthenticated} />
          </Suspense>
        </RenderWhenVisible>

        {/* Sección de calendario de eventos */}
        <section className="mt-16 pb-8">
          {/* El calendario está bajo el pliegue y dibujarlo es costoso: se dibuja al acercarse a la pantalla, para no
              bloquear la carga del inicio (en Lighthouse llegaba a 1,5 s de tiempo de bloqueo) */}
          <RenderWhenVisible fallback={CALENDAR_PLACEHOLDER}>
            <Suspense fallback={CALENDAR_PLACEHOLDER}>
              <EventCalendar showCreateButton={isAdmin} />
            </Suspense>
          </RenderWhenVisible>
        </section>
      </PageShell>
    </div>
  )
}
