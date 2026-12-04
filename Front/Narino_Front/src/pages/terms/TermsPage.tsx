import { useQuery } from '@tanstack/react-query'

import { getLegalInfo } from '@/api/legal.api'
import { PageShell } from '@/components/layout/page-shell'
import { conCorreo } from '@/components/legal/con-correo'
import { PRIVACY_EMAIL } from '@/pages/privacy/privacy-policy-content'

import { COMISION, TERMS } from './terms-content'

export const SIN_COMISION = 'No pudimos consultar la comisión de hoy. Recarga la página para verla.'

/** "2.5" → "2,5": el porcentaje como se escribe en español. */
function porcentaje(valor: string) {
  return valor.replace('.', ',')
}

export default function TermsPage() {
  const legal = useQuery({ queryKey: ['legal'], queryFn: getLegalInfo, staleTime: 5 * 60 * 1000 })
  const comision = legal.data ? porcentaje(legal.data.commission_percent) : '…'

  const texto = (t: string) => conCorreo(t.replaceAll(COMISION, comision), PRIVACY_EMAIL)

  return (
    <PageShell
      eyebrow="Comprar y vender"
      accent="azul"
      title="Términos y condiciones"
      subtitle={`Nariño Cultura · Versión ${TERMS.version} · ${TERMS.date} · Universidad Cooperativa de Colombia`}
    >
      <div className="max-w-3xl space-y-4">
        <p className="font-body text-sm text-text-secondary">{TERMS.intro}</p>
        {legal.isError ? (
          <p role="alert" className="font-body text-sm text-error">
            {SIN_COMISION}
          </p>
        ) : null}

        {TERMS.sections.map((section, index) => (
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
                {block.paragraph ? <p className="font-body text-sm text-text-secondary">{texto(block.paragraph)}</p> : null}
                {block.bullets ? (
                  <ul className="list-disc space-y-1 pl-5 font-body text-sm text-text-secondary">
                    {block.bullets.map((bullet) => (
                      <li key={bullet}>{texto(bullet)}</li>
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
