import { ReactNode } from 'react'
import { ArrowDownIcon, ArrowUpIcon } from './icons'

type KpiCardProps = {
  title: string
  value: string | number
  change?: number
  changeLabel?: string
  icon?: ReactNode
  variant?: 'default' | 'positive' | 'negative' | 'info' | 'warning'
  loading?: boolean
  sparkline?: number[]
}

export function KpiCard({ title, value, change, changeLabel, icon, loading, sparkline }: KpiCardProps) {
  const hasChange = change !== undefined
  const isPositive = hasChange && change >= 0

  return (
    <div className="bg-bg-elevated border border-border rounded-lg p-5">
      <div className="flex items-center justify-between mb-4">
        <span className="text-sm text-fg-muted uppercase tracking-wide">{title}</span>
        {icon && <span className="text-fg-faint">{icon}</span>}
      </div>
      {loading ? (
        <div className="h-10 w-32 bg-bg-active rounded animate-pulse" />
      ) : (
        <div className="flex items-end justify-between">
          <div>
            <div className="text-3xl font-semibold text-fg tabular-nums">{value}</div>
            {hasChange && (
              <div className={`flex items-center gap-1.5 mt-2 text-sm ${isPositive ? 'text-success' : 'text-error'}`}>
                {isPositive ? <ArrowUpIcon size={14} /> : <ArrowDownIcon size={14} />}
                <span>{isPositive ? '+' : ''}{change}%</span>
                {changeLabel && <span className="text-fg-faint">{changeLabel}</span>}
              </div>
            )}
          </div>
          {sparkline && sparkline.length > 0 && <Sparkline data={sparkline} positive={isPositive} />}
        </div>
      )}
    </div>
  )
}

function Sparkline({ data, positive }: { data: number[]; positive: boolean }) {
  const max = Math.max(...data), min = Math.min(...data), range = max - min || 1
  const w = 60, h = 28
  const pts = data.map((v, i) => `${(i / (data.length - 1)) * w},${h - ((v - min) / range) * h}`).join(' L ')
  const color = positive ? '#50e3c2' : '#ee0000'
  return (
    <svg width={w} height={h} className="opacity-60">
      <defs>
        <linearGradient id={`sp-${positive}`} x1="0" y1="0" x2="0" y2="1">
          <stop offset="0%" stopColor={color} stopOpacity="0.3" />
          <stop offset="100%" stopColor={color} stopOpacity="0" />
        </linearGradient>
      </defs>
      <path d={`M ${pts} L ${w},${h} L 0,${h} Z`} fill={`url(#sp-${positive})`} />
      <path d={`M ${pts}`} fill="none" stroke={color} strokeWidth="1.5" />
    </svg>
  )
}
