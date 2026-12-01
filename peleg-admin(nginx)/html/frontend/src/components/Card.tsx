import { ReactNode } from 'react'

type CardProps = {
  children: ReactNode
  className?: string
  title?: string
  subtitle?: string
  headerAction?: ReactNode
  noPadding?: boolean
}

export function Card({ children, className = '', title, subtitle, headerAction, noPadding }: CardProps) {
  return (
    <div className={`bg-bg-elevated border border-border rounded-xl overflow-hidden ${className}`}>
      {(title || headerAction) && (
        <div className="flex items-center justify-between px-5 py-4 border-b border-border">
          <div>
            <h3 className="text-base font-medium text-fg">{title}</h3>
            {subtitle && <p className="text-xs text-fg-faint mt-1">{subtitle}</p>}
          </div>
          {headerAction}
        </div>
      )}
      <div className={noPadding ? '' : 'p-5'}>{children}</div>
    </div>
  )
}

export function CardGrid({ children, cols = 4, className = '' }: { children: ReactNode; cols?: 2 | 3 | 4; className?: string }) {
  const grid = { 2: 'md:grid-cols-2', 3: 'md:grid-cols-3', 4: 'sm:grid-cols-2 lg:grid-cols-4' }
  return <div className={`grid gap-4 ${grid[cols]} ${className}`}>{children}</div>
}
