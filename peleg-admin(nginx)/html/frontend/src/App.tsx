import { useEffect, useState } from 'react'
import { Navigate, Route, Routes, useLocation, useNavigate } from 'react-router-dom'
import { apiGet, apiPost } from './api/http'
import { Layout } from './components'
import { hasPermission, PermissionsContext } from './contexts/PermissionsContext'
import { AdminsPage } from './pages/AdminsPage'
import { DashboardPage } from './pages/DashboardPage'
import { LoginPage } from './pages/LoginPage'
import { LogsPage } from './pages/LogsPage'
import { PlayerProfilePage } from './pages/PlayerProfilePage'
import { PlayersPage } from './pages/PlayersPage'
import { SettingsPage } from './pages/SettingsPage'
import { StatsPage } from './pages/StatsPage'

type MeResponse = { ok: boolean; user?: { id: number; username: string; must_change_password?: boolean }; permissions?: Record<string, boolean> }

export function App() {
  const [me, setMe] = useState<MeResponse | null>(null)
  const location = useLocation()
  const navigate = useNavigate()

  useEffect(() => {
    apiGet<MeResponse>('v1/auth/me')
      .then((d) => setMe(d))
      .catch(() => setMe({ ok: false }))
  }, [])

  const isAuthed = me?.ok === true

  const handleLogout = async () => {
    try { await apiPost('v1/auth/logout', {}) } catch {}
    setMe({ ok: false })
    navigate('/login')
  }

  if (me === null) return null
  if (!isAuthed && location.pathname !== '/login') return <Navigate to="/login" replace />
  if (me.user?.must_change_password && !location.pathname.startsWith('/settings')) {
    return <Navigate to="/settings" replace />
  }

  if (location.pathname === '/login') {
    return (
      <div className="min-h-screen bg-bg flex items-center justify-center p-6">
        {isAuthed ? <Navigate to="/" replace /> : <LoginPage />}
      </div>
    )
  }

  const breadcrumbs: { label: string; path?: string }[] = [{ label: 'Home', path: '/' }]
  const path = location.pathname
  if (path.startsWith('/players/')) breadcrumbs.push({ label: 'Players', path: '/players' }, { label: 'Profile' })
  else if (path === '/players') breadcrumbs.push({ label: 'Players' })
  else if (path === '/stats') breadcrumbs.push({ label: 'Analytics' })
  else if (path === '/logs') breadcrumbs.push({ label: 'Logs' })
  else if (path === '/admins') breadcrumbs.push({ label: 'Admins' })
  else if (path === '/settings') breadcrumbs.push({ label: 'Settings' })
  else breadcrumbs.push({ label: 'Overview' })

  const grants = me.permissions ?? {}
  const canViewProfile = hasPermission(grants, 'players.view')
  const denied = <p role="alert">Your account does not have access to this page.</p>

  return (
    <PermissionsContext.Provider value={grants}>
    <Layout isAuthed={isAuthed} onLogout={handleLogout} breadcrumbs={breadcrumbs}>
      <Routes>
        <Route path="/" element={<DashboardPage />} />
        <Route path="/players" element={<PlayersPage />} />
        <Route path="/players/:license" element={canViewProfile ? <PlayerProfilePage /> : denied} />
        <Route path="/stats" element={canViewProfile ? <StatsPage /> : denied} />
        <Route path="/logs" element={<LogsPage />} />
        <Route path="/admins" element={<AdminsPage />} />
        <Route path="/settings/*" element={<SettingsPage />} />
        <Route path="*" element={<Navigate to="/" replace />} />
      </Routes>
    </Layout>
    </PermissionsContext.Provider>
  )
}
