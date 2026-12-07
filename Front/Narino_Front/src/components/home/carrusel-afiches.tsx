import { useEffect, useMemo, useState } from 'react'
import { Link } from 'react-router-dom'
import { useQuery } from '@tanstack/react-query'
import { ChevronLeft, ChevronRight } from 'lucide-react'

import { eventsApi, normalizeEventsResponse } from '@/api/events.api'
import { DIAS_ATRAS, FECHA, INTERVALO_MS, afichesVigentes, haceDias } from '@/components/home/afiches'
import { FotoCompleta } from '@/components/ui/foto-completa'
import { ROUTES } from '@/constants/routes'
import { cn } from '@/utils'
import { optimizeImage } from '@/utils/cloudinary'

function prefiereMenosMovimiento(): boolean {
  return window.matchMedia('(prefers-reduced-motion: reduce)').matches
}

/** La imagen de siempre de la portada: se ve mientras llegan los afiches o si no hay ninguno vigente. */
function PortadaCarnaval() {
  return (
    <img
      src="/carnaval-hero.webp"
      alt="Carnaval de Negros y Blancos: máscara y colores tradicionales"
      width={431}
      height={575}
      // Es la imagen principal de la portada: se pide de inmediato y con prioridad (LCP)
      loading="eager"
      fetchPriority="high"
      decoding="async"
      className="h-[460px] w-full object-cover"
    />
  )
}

/**
 * Carrusel de la portada con los afiches de los eventos vigentes. Cada afiche se ve completo y lleva a su evento;
 * pasa solo cada 6 s, se detiene con el puntero o el foco encima y no se mueve solo si la persona pidió menos
 * movimiento.
 */
export function CarruselAfiches() {
  const [ahora] = useState(() => new Date())
  const desde = haceDias(DIAS_ATRAS, ahora)
  const { data: eventos = [] } = useQuery({
    queryKey: ['events', 'cartelera', desde],
    queryFn: () => eventsApi.getUpcomingEvents(desde).then((res) => normalizeEventsResponse(res.data)),
    staleTime: 5 * 60 * 1000,
  })
  const afiches = useMemo(() => afichesVigentes(eventos, ahora), [eventos, ahora])
  const [actual, setActual] = useState(0)
  const [pausado, setPausado] = useState(false)
  const total = afiches.length

  useEffect(() => {
    if (total < 2 || pausado || prefiereMenosMovimiento()) return
    const id = window.setInterval(() => setActual((i) => (i + 1) % total), INTERVALO_MS)
    return () => window.clearInterval(id)
  }, [total, pausado])

  if (total === 0) return <PortadaCarnaval />

  const indice = actual % total
  const ir = (i: number) => setActual((i + total) % total)

  return (
    <section
      aria-roledescription="carrusel"
      aria-label="Afiches de los próximos eventos"
      className="relative h-[460px]"
      onMouseEnter={() => setPausado(true)}
      onMouseLeave={() => setPausado(false)}
      onFocus={() => setPausado(true)}
      onBlur={() => setPausado(false)}
    >
      {/* Todos los afiches quedan montados, uno encima del otro: se descargan de una vez y el cambio es inmediato;
          solo el actual se ve y se puede usar */}
      {afiches.map((evento, i) => {
        const visible = i === indice
        return (
          <Link
            key={evento.id}
            to={ROUTES.EVENT_DETAIL(evento.id)}
            aria-roledescription="diapositiva"
            aria-label={`${evento.title} (${i + 1} de ${total})`}
            aria-hidden={visible ? undefined : true}
            tabIndex={visible ? undefined : -1}
            className={cn(
              'absolute inset-0 block no-underline transition-opacity duration-500',
              visible ? 'opacity-100' : 'pointer-events-none opacity-0',
            )}
          >
            <FotoCompleta
              src={optimizeImage(evento.image_url as string, 900)}
              fondoSrc={optimizeImage(evento.image_url as string, 64)}
              alt=""
              loading={i === 0 ? 'eager' : 'lazy'}
              // El afiche entero queda encima del título, sin que este lo tape
              fotoClassName="px-3 pt-3 pb-28"
            />
            <span className="absolute inset-x-0 bottom-0 bg-gradient-to-t from-black/80 to-transparent px-5 pb-10 pt-12 text-left">
              <span className="block font-display text-lg font-bold leading-tight text-white line-clamp-2">
                {evento.title}
              </span>
              <span className="mt-1 block font-body text-sm text-white/90">
                {FECHA.format(new Date(evento.start_date))}
              </span>
            </span>
          </Link>
        )
      })}
      {total > 1 && (
        <>
          <button
            type="button"
            aria-label="Afiche anterior"
            onClick={() => ir(indice - 1)}
            className="absolute left-3 top-1/2 -translate-y-1/2 rounded-full bg-black/55 p-2 text-white hover:bg-black/75 focus-visible:outline-2 focus-visible:outline-white"
          >
            <ChevronLeft size={20} aria-hidden />
          </button>
          <button
            type="button"
            aria-label="Afiche siguiente"
            onClick={() => ir(indice + 1)}
            className="absolute right-3 top-1/2 -translate-y-1/2 rounded-full bg-black/55 p-2 text-white hover:bg-black/75 focus-visible:outline-2 focus-visible:outline-white"
          >
            <ChevronRight size={20} aria-hidden />
          </button>
          <div className="absolute inset-x-0 bottom-3 flex justify-center gap-1">
            {afiches.map((a, i) => (
              <button
                key={a.id}
                type="button"
                aria-label={`Ver afiche ${i + 1} de ${total}: ${a.title}`}
                aria-current={i === indice ? 'true' : undefined}
                onClick={() => ir(i)}
                // 24 × 24 de área táctil (WCAG 2.5.8), con el punto visible más chico
                className="flex h-6 w-6 items-center justify-center rounded-full focus-visible:outline-2 focus-visible:outline-white"
              >
                <span
                  aria-hidden
                  className={cn('block h-2 rounded-full transition-all', i === indice ? 'w-5 bg-white' : 'w-2 bg-white/60')}
                />
              </button>
            ))}
          </div>
        </>
      )}
    </section>
  )
}
