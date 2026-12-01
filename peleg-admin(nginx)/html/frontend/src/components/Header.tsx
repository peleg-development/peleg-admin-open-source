import { ChevronRightIcon, SearchIcon } from './icons'

type HeaderProps = {
  breadcrumbs?: { label: string; path?: string }[]
  title?: string
  subtitle?: string
  actions?: React.ReactNode
}

export function Header({ breadcrumbs = [], title, subtitle, actions }: HeaderProps) {
  return (
    <header className="sticky top-0 z-30 h-16 flex items-center justify-between px-7 bg-bg/80 backdrop-blur-md border-b border-border">
      <div className="flex items-center gap-4">
        <nav className="flex items-center text-base">
          {breadcrumbs.map((item, i) => (
            <span key={i} className="flex items-center">
              {i > 0 && <ChevronRightIcon size={16} className="mx-2 text-fg-faint" />}
              {item.path && i < breadcrumbs.length - 1 ? (
                <a href={item.path} className="text-fg-muted hover:text-fg transition-colors">{item.label}</a>
              ) : (
                <span className="text-fg">{item.label}</span>
              )}
            </span>
          ))}
        </nav>
        {title && (
          <div className="hidden sm:block pl-4 ml-4 border-l border-border">
            <h1 className="text-base font-medium text-fg">{title}</h1>
            {subtitle && <p className="text-xs text-fg-faint">{subtitle}</p>}
          </div>
        )}
      </div>
      <div className="flex items-center gap-4">
        <div className="relative hidden md:block">
          <SearchIcon size={16} className="absolute left-4 top-1/2 -translate-y-1/2 text-fg-faint" />
          <input
            type="text"
            placeholder="Search..."
            className="w-56 h-10 pl-11 pr-4 rounded-lg bg-bg-elevated border border-border text-base text-fg placeholder:text-fg-faint outline-none focus:border-border-focus transition-colors"
          />
        </div>
        {actions}
      </div>
    </header>
  )
}
