import type { ReactNode } from 'react'
import type { LucideIcon } from 'lucide-react'

import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'

/** Tarjeta de acción de los paneles de artista y de músico: ícono y título, una descripción y sus botones. */
export function DashboardActionCard({
  icon: Icon,
  title,
  description,
  children,
}: {
  icon: LucideIcon
  title: string
  description: ReactNode
  /** Botones o enlaces de la tarjeta. */
  children: ReactNode
}) {
  return (
    <Card className="flex flex-col">
      <CardHeader>
        <CardTitle className="flex items-center gap-2 text-lg">
          <Icon size={18} />
          {title}
        </CardTitle>
      </CardHeader>
      <CardContent className="flex flex-1 flex-col justify-between gap-4">
        <p className="text-sm text-text-secondary">{description}</p>
        {children}
      </CardContent>
    </Card>
  )
}
