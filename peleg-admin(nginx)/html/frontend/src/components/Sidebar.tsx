import { Link, useLocation } from 'react-router-dom'
import { usePermission } from '../contexts/PermissionsContext'
import { AdminIcon, ChartIcon, DashboardIcon, LoginIcon, LogoutIcon, LogsIcon, SettingsIcon, UsersIcon } from './icons'

type SidebarProps = {
  isAuthed: boolean
  onLogout?: () => void
}

const navItems = [
  { path: '/', label: 'Overview', icon: DashboardIcon },
  { path: '/players', label: 'Players', icon: UsersIcon },
  { path: '/stats', label: 'Analytics', icon: ChartIcon },
  { path: '/logs', label: 'Logs', icon: LogsIcon },
  { path: '/admins', label: 'Admins', icon: AdminIcon },
  { path: '/settings', label: 'Settings', icon: SettingsIcon },
]

export function Sidebar({ isAuthed, onLogout }: SidebarProps) {
  const location = useLocation()
  const canViewAnalytics = usePermission('players.view')
  const isActive = (path: string) => path === '/' ? location.pathname === '/' : location.pathname.startsWith(path)

  return (
    <aside className="fixed inset-y-0 left-0 w-[240px] flex flex-col bg-bg-sidebar border-r border-border">
      <div className="h-16 flex items-center px-5 border-b border-border">
        <Link to="/" className="flex items-center gap-2">
          <span className="text-base font-semibold text-fg">Peleg Admin</span>
        </Link>
      </div>

      <nav className="flex-1 py-5 px-3 overflow-y-auto">
        {navItems.filter(item => item.path !== '/stats' || canViewAnalytics).map(({ path, label, icon: Icon }) => (
          <Link
            key={path}
            to={path}
            className={`flex items-center gap-3 px-4 py-3 rounded-lg text-base transition-colors ${
              isActive(path)
                ? 'bg-bg-hover text-fg'
                : 'text-fg-faint hover:text-fg-muted hover:bg-bg-hover'
            }`}
          >
            <Icon size={20} />
            <span>{label}</span>
          </Link>
        ))}
      </nav>

      <div className="p-3 border-t border-border">
        {isAuthed ? (
          <button
            onClick={onLogout}
            className="w-full flex items-center gap-3 px-4 py-3 rounded-lg text-base text-fg-faint hover:text-error hover:bg-bg-hover transition-colors"
          >
            <LogoutIcon size={20} />
            <span>Log out</span>
          </button>
        ) : (
          <Link
            to="/login"
            className="flex items-center gap-3 px-4 py-3 rounded-lg text-base text-fg-faint hover:text-fg-muted hover:bg-bg-hover transition-colors"
          >
            <LoginIcon size={20} />
            <span>Log in</span>
          </Link>
        )}
      </div>
    </aside>
  )
}
