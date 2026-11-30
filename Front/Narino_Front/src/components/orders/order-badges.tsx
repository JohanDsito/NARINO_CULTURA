import { ORDER_STATUS_LABELS, ORDER_TYPE_LABELS } from '@/constants/labels'
import type { Order } from '@/types'

/** Estado y tipo de una orden; un estado que esta versión no conoce se muestra tal cual. */
export function OrderBadges({ order, className = '' }: { order: Pick<Order, 'status' | 'order_type'>; className?: string }) {
  const statusInfo = ORDER_STATUS_LABELS[order.status] ?? {
    label: order.status,
    color: 'bg-bg-subtle text-text-muted',
  }
  return (
    <div className={`flex gap-2 ${className}`}>
      <span className={`rounded-tag px-2.5 py-0.5 font-body text-[11px] font-medium ${statusInfo.color}`}>
        {statusInfo.label}
      </span>
      <span className="rounded-tag bg-bg-card border border-border px-2.5 py-0.5 font-body text-[11px] text-text-muted">
        {ORDER_TYPE_LABELS[order.order_type] ?? order.order_type}
      </span>
    </div>
  )
}
