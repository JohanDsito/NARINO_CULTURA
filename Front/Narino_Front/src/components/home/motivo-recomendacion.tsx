import { Sparkles } from 'lucide-react'

import { recommendationReason } from '@/constants/labels'

/** El motivo de una recomendación (RF31), con la etiqueta del glosario. */
export function MotivoRecomendacion({ code }: { code: string }) {
  return (
    <p className="mt-2 inline-flex items-center gap-1 font-body text-[12px] font-semibold text-magenta">
      <Sparkles size={12} aria-hidden />
      {recommendationReason(code)}
    </p>
  )
}
