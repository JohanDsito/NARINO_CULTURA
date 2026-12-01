import { Fragment, useLayoutEffect } from 'react'
import { useLocation } from 'react-router-dom'

import { PageShell } from '@/components/layout/page-shell'

import {
  PRIVACY_DATE,
  PRIVACY_EMAIL,
  PRIVACY_HIGHLIGHTS,
  PRIVACY_SECTIONS,
  PRIVACY_VERSION,
} from './privacy-policy-content'

/** Convierte el correo de privacidad dentro de un texto en un enlace `mailto:`. */
function withMailto(text: string) {
  const parts = text.split(PRIVACY_EMAIL)
  return parts.map((part, index) => (
    <Fragment key={index}>
      {index > 0 ? (
        <a href={`mailto:${PRIVACY_EMAIL}`} className="underline hover:text-text-primary">
          {PRIVACY_EMAIL}
        </a>
      ) : null}
      {part}
    </Fragment>
  ))
}

export default function PrivacyPage() {
  const { hash } = useLocation()

  // La página se carga de forma diferida: al terminar de montarse se baja a la sección del enlace (#eliminar-cuenta)
  // Antes de pintar (y no después, como useEffect): la página no aparece arriba para luego saltar al ancla, y quien
  // la abre (o una prueba) ya la encuentra en su lugar
  useLayoutEffect(() => {
    if (hash) document.getElementById(hash.slice(1))?.scrollIntoView()
  }, [hash])

  return (
    <PageShell
      eyebrow="Tus datos"
      accent="verde"
      title="Política de Privacidad"
      subtitle={`Nariño Cultura · Versión ${PRIVACY_VERSION} · ${PRIVACY_DATE} · Universidad Cooperativa de Colombia`}
    >
      <div className="max-w-3xl space-y-4">
        <section className="scroll-mt-20 rounded-card border border-border p-5" aria-labelledby="privacy-essentials">
          <h2 id="privacy-essentials" className="font-display text-[17px] font-bold text-text-primary">
            Lo esencial
          </h2>
          <ul className="mt-2 list-disc space-y-1 pl-5 font-body text-sm text-text-secondary">
            {PRIVACY_HIGHLIGHTS.map((text) => (
              <li key={text}>{text}</li>
            ))}
          </ul>
        </section>

        {PRIVACY_SECTIONS.map((section, index) => (
          <section
            key={section.id}
            id={section.id}
            aria-labelledby={`${section.id}-title`}
            className="scroll-mt-20 rounded-card border border-border p-5"
          >
            <h2 id={`${section.id}-title`} className="font-display text-[17px] font-bold text-text-primary">
              {index + 1}. {section.title}
            </h2>
            {section.blocks.map((block, blockIndex) => (
              <div key={blockIndex} className="mt-3 space-y-2">
                {block.subtitle ? (
                  <h3 className="font-display text-sm font-bold text-text-primary">{block.subtitle}</h3>
                ) : null}
                {block.paragraph ? (
                  <p className="font-body text-sm text-text-secondary">{withMailto(block.paragraph)}</p>
                ) : null}
                {block.bullets ? (
                  <ul className="list-disc space-y-1 pl-5 font-body text-sm text-text-secondary">
                    {block.bullets.map((bullet) => (
                      <li key={bullet}>{withMailto(bullet)}</li>
                    ))}
                  </ul>
                ) : null}
              </div>
            ))}
          </section>
        ))}
      </div>
    </PageShell>
  )
}
