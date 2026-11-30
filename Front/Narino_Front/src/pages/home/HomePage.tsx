import { Suspense, lazy } from 'react'
import { Link } from 'react-router-dom'
import { ArrowRight, CalendarDays, Gavel, Palette, ShoppingBag, type LucideIcon } from 'lucide-react'
import { Button } from '@/components/ui/button'
import { Card } from '@/components/ui/card'
import { PageShell } from '@/components/layout/page-shell'
import { RenderWhenVisible } from '@/components/layout/render-when-visible'
import { RecommendationsSection } from '@/components/home/recommendations-section'
import { useAuthStore } from '@/store/authStore'
import { getArtistDashboardPath } from '@/utils/artistDiscipline'

// El calendario queda debajo del pliegue: se descarga aparte para no cargar date-fns y su locale en el arranque.
// El espacio reservado evita que el pie salte mientras llega.
const EventCalendar = lazy(() =>
  import('@/components/events/event-calendar').then((m) => ({ default: m.EventCalendar })),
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
  fill: string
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
    fill: 'bg-magenta-fill',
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
    fill: 'bg-naranja-fill',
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
    fill: 'bg-oro-fill',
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
    fill: 'bg-tomate-fill',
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
        {/* Portada con el lenguaje del carnaval: franjas diagonales y una ilustración geométrica propia de Nariño */}
        <section className="relative overflow-hidden rounded-card border border-border bg-[#F2E9E6] shadow-card dark:bg-bg-card">
          <div aria-hidden className="pointer-events-none absolute inset-0">
            <div className="absolute -left-40 top-0 h-full w-[34rem] -skew-x-[24deg] bg-magenta-fill" />
            <div className="absolute left-[21rem] top-0 h-full w-10 -skew-x-[24deg] bg-oro-fill" />
            <div className="absolute left-[25rem] top-0 h-full w-4 -skew-x-[24deg] bg-azul-fill" />
          </div>
          <div className="relative grid gap-6 p-5 sm:p-8 lg:grid-cols-2 lg:items-center">
            <div className="space-y-5 rounded-card bg-bg-card/95 p-6 shadow-card">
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
            <img
              src="/nc-carnaval.svg"
              alt="Careta del Carnaval de Negros y Blancos sobre el Sol de los Pastos, con una guacamaya y un colibrí"
              width={1200}
              height={900}
              // Es la imagen principal de la portada: se pide de inmediato y con prioridad (LCP)
              loading="eager"
              fetchPriority="high"
              decoding="async"
              // En el celular va primero: la portada se reconoce sin bajar
              className="order-first w-full rounded-card lg:order-none"
            />
          </div>
        </section>
        <p aria-hidden className="mt-4 flex flex-wrap items-center gap-x-2 text-sm uppercase italic tracking-[0.16em] text-azul">
          <span className="not-italic text-magenta">▲</span>
          <span>Negros y Blancos</span>
          <strong className="font-extrabold">Sol de los Pastos</strong>
          <span>Nariño</span>
        </p>

        <section className="mt-12 grid gap-4 sm:grid-cols-2 lg:grid-cols-4" aria-label="Secciones">
          {SECTIONS.map(({ to, eyebrow, title, text, cta, icon: Icon, tint, ink, fill }) => (
            <Link key={to} to={to} className="group no-underline">
              <Card className="relative flex h-full flex-col gap-3 overflow-hidden">
                <span aria-hidden className={`absolute inset-x-0 top-0 h-2 ${fill}`} style={{ clipPath: 'polygon(0 0, 100% 0, 92% 100%, 0 100%)' }} />
                <span className={`flex h-11 w-11 items-center justify-center rounded-full ${tint} ${ink}`}>
                  <Icon size={20} aria-hidden />
                </span>
                <div>
                  <p className={`nc-eyebrow ${ink}`}>▲ {eyebrow}</p>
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

        <RecommendationsSection signedIn={isAuthenticated} />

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
