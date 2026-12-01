import { useEffect, useState } from 'react'
import { apiGet, apiPost, apiPut } from '../api/http'
import { Card } from '../components'
import { useTheme } from '../contexts/ThemeContext'

type ServerResponse = {
  ok: boolean
  server: {
    name?: string | null
    detected_framework?: string | null
    detected_inventory?: string | null
  } | null
  config?: {
    name?: string | null
  }
}

type MeResponse = {
  ok: boolean
  user?: {
    id: number
    username: string
    display_name?: string | null
  }
}

type FrameworkResponse = {
  ok: boolean
  config?: {
    name?: string | null
  }
}

type InventoryResponse = {
  ok: boolean
  config?: {
    name?: string | null
  }
}

type LoggingResponse = {
  ok: boolean
  config?: {
    show_player_ips?: boolean
  }
}

export function SettingsPage() {
  const { theme, setTheme } = useTheme()
  const [server, setServer] = useState<ServerResponse['server']>(null)
  const [serverName, setServerName] = useState('')
  const [frameworkName, setFrameworkName] = useState('vrp')
  const [inventoryName, setInventoryName] = useState('vrp')
  const [showPlayerIps, setShowPlayerIps] = useState(true)
  const [me, setMe] = useState<MeResponse | null>(null)
  const [saving, setSaving] = useState<string | null>(null)
  const [msg, setMsg] = useState<{ type: 'success' | 'error'; text: string } | null>(null)

  const [currentPassword, setCurrentPassword] = useState('')
  const [newPassword, setNewPassword] = useState('')
  const [confirmPassword, setConfirmPassword] = useState('')
  const [newUsername, setNewUsername] = useState('')

  useEffect(() => {
    const load = async () => {
      const [serverRes, meRes, frameworkRes, inventoryRes, loggingRes] = await Promise.all([
        apiGet<ServerResponse>('v1/settings/server').catch(() => null),
        apiGet<MeResponse>('v1/auth/me').catch(() => null),
        apiGet<FrameworkResponse>('v1/settings/framework').catch(() => null),
        apiGet<InventoryResponse>('v1/settings/inventory').catch(() => null),
        apiGet<LoggingResponse>('v1/settings/logging').catch(() => null),
      ])

      if (serverRes) {
        setServer(serverRes.server)
        const resolvedServerName = serverRes.server?.name ?? serverRes.config?.name ?? ''
        setServerName(typeof resolvedServerName === 'string' ? resolvedServerName : '')
      }
      if (meRes?.user) {
        setMe(meRes)
        setNewUsername(meRes.user.username)
      }
      if (typeof frameworkRes?.config?.name === 'string' && frameworkRes.config.name.trim() !== '') {
        setFrameworkName(frameworkRes.config.name)
      }
      if (typeof inventoryRes?.config?.name === 'string' && inventoryRes.config.name.trim() !== '') {
        setInventoryName(inventoryRes.config.name)
      }
      if (typeof loggingRes?.config?.show_player_ips === 'boolean') {
        setShowPlayerIps(loggingRes.config.show_player_ips)
      }
    }

    load()
  }, [])

  const save = async (key: string, endpoint: string, data: Record<string, unknown>) => {
    setSaving(key)
    setMsg(null)
    try {
      await apiPut(endpoint, data)
      setMsg({ type: 'success', text: 'Saved' })
    } catch (e) {
      setMsg({ type: 'error', text: e instanceof Error ? e.message : 'Failed' })
    } finally {
      setSaving(null)
    }
  }

  const changePassword = async () => {
    if (newPassword !== confirmPassword) {
      setMsg({ type: 'error', text: 'Passwords do not match' })
      return
    }
    if (newPassword.length < 6) {
      setMsg({ type: 'error', text: 'Password must be at least 6 characters' })
      return
    }

    setSaving('password')
    setMsg(null)
    try {
      await apiPost('v1/auth/password', { current_password: currentPassword, new_password: newPassword })
      setMsg({ type: 'success', text: 'Password changed successfully' })
      setCurrentPassword('')
      setNewPassword('')
      setConfirmPassword('')
    } catch (e) {
      setMsg({ type: 'error', text: e instanceof Error ? e.message : 'Failed to change password' })
    } finally {
      setSaving(null)
    }
  }

  const changeUsername = async () => {
    if (newUsername.length < 3) {
      setMsg({ type: 'error', text: 'Username must be at least 3 characters' })
      return
    }

    setSaving('username')
    setMsg(null)
    try {
      await apiPost('v1/auth/username', { username: newUsername })
      setMsg({ type: 'success', text: 'Username changed successfully' })
      const meRes = await apiGet<MeResponse>('v1/auth/me').catch(() => null)
      if (meRes?.user) {
        setMe(meRes)
      }
    } catch (e) {
      setMsg({ type: 'error', text: e instanceof Error ? e.message : 'Failed to change username' })
    } finally {
      setSaving(null)
    }
  }

  const handleThemeChange = async (nextTheme: 'secureserve' | 'default') => {
    if (nextTheme === theme) {
      return
    }

    setSaving('theme')
    setMsg(null)
    try {
      await setTheme(nextTheme)
      setMsg({ type: 'success', text: 'Theme changed successfully' })
    } catch (e) {
      setMsg({ type: 'error', text: e instanceof Error ? e.message : 'Failed to change theme' })
    } finally {
      setSaving(null)
    }
  }

  return (
    <div className="space-y-6 max-w-3xl">
      {msg && (
        <div className={`px-5 py-4 rounded-lg text-base ${msg.type === 'success' ? 'bg-success/10 text-success' : 'bg-error/10 text-error'}`}>
          {msg.text}
        </div>
      )}

      <Card title="Theme" subtitle="Customize the appearance">
        <div className="space-y-4">
          <div>
            <label className="block text-sm text-fg-muted mb-2">Theme</label>
            <select
              value={theme}
              onChange={(e) => handleThemeChange(e.target.value as 'secureserve' | 'default')}
              disabled={saving === 'theme'}
              className="w-full h-12 px-4 rounded-lg bg-bg-elevated border border-border text-base text-fg outline-none focus:border-border-focus transition-colors cursor-pointer disabled:opacity-50"
            >
              <option value="secureserve">Theme 1</option>
              <option value="default">Theme 2</option>
            </select>
            <p className="mt-2 text-sm text-fg-faint">
              {theme === 'secureserve'
                ? 'Modern dark theme with glassmorphic design'
                : 'Classic dark theme with traditional styling'}
            </p>
          </div>
        </div>
      </Card>

      <div className="grid gap-6 lg:grid-cols-2">
        <Card title="Server" subtitle="General configuration">
          <div className="space-y-4">
            <div>
              <label className="block text-sm text-fg-muted mb-2">Server Name</label>
              <input
                value={serverName}
                onChange={(e) => setServerName(e.target.value)}
                className="w-full h-12 px-4 rounded-lg bg-bg-elevated border border-border text-base text-fg outline-none focus:border-border-focus transition-colors"
              />
            </div>
            {server?.name && (
              <p className="text-sm text-fg-faint">Current server row name: {server.name}</p>
            )}
            <button
              onClick={() => save('server', 'v1/settings/server', { name: serverName })}
              disabled={saving === 'server'}
              className="h-12 px-5 rounded-lg bg-emerald-500/15 text-emerald-400 border border-emerald-500/20 text-base font-medium hover:bg-emerald-500/20 disabled:opacity-50 transition-colors"
            >
              {saving === 'server' ? 'Saving...' : 'Save'}
            </button>
          </div>
        </Card>

        <Card title="Logging" subtitle="Control IP visibility in panel logs">
          <div className="space-y-4">
            <label className="flex items-start gap-3 cursor-pointer">
              <input
                type="checkbox"
                checked={showPlayerIps}
                onChange={(e) => setShowPlayerIps(e.target.checked)}
                className="mt-1 rounded border-border bg-bg"
              />
              <div>
                <div className="text-base text-fg">Show player IPs in web logs</div>
                <div className="text-sm text-fg-faint mt-1">
                  When disabled, the nginx panel hides and stops storing IPs in web audit logs.
                </div>
              </div>
            </label>
            <div className="text-sm text-fg-faint">
              For in-game peleg-admin logs, also set <span className="font-mono">SvConfig.Logging.IncludePlayerIpsInLogs</span> in the Lua resource.
            </div>
            <button
              onClick={() => save('logging', 'v1/settings/logging', { show_player_ips: showPlayerIps })}
              disabled={saving === 'logging'}
              className="h-12 px-5 rounded-lg bg-emerald-500/15 text-emerald-400 border border-emerald-500/20 text-base font-medium hover:bg-emerald-500/20 disabled:opacity-50 transition-colors"
            >
              {saving === 'logging' ? 'Saving...' : 'Save'}
            </button>
          </div>
        </Card>
      </div>

      <div className="grid gap-6 lg:grid-cols-2">
        <Card title="Framework" subtitle="Used for player and money queries">
          <div className="space-y-4">
            <div>
              <label className="block text-sm text-fg-muted mb-2">Framework</label>
              <select
                value={frameworkName}
                onChange={(e) => setFrameworkName(e.target.value)}
                className="w-full h-12 px-4 rounded-lg bg-bg-elevated border border-border text-base text-fg outline-none focus:border-border-focus transition-colors cursor-pointer"
              >
                <option value="esx">ESX</option>
                <option value="qb">QB</option>
                <option value="qbox">Qbox</option>
                <option value="vrp">vRP</option>
              </select>
            </div>
            <p className="text-sm text-fg-faint">
              Detected: {server?.detected_framework && server.detected_framework.trim() !== '' ? server.detected_framework : 'Unknown'}
            </p>
            <button
              onClick={() => save('framework', 'v1/settings/framework', { name: frameworkName })}
              disabled={saving === 'framework'}
              className="h-12 px-5 rounded-lg bg-emerald-500/15 text-emerald-400 border border-emerald-500/20 text-base font-medium hover:bg-emerald-500/20 disabled:opacity-50 transition-colors"
            >
              {saving === 'framework' ? 'Saving...' : 'Save'}
            </button>
          </div>
        </Card>

        <Card title="Inventory" subtitle="Used for profile inventory reads">
          <div className="space-y-4">
            <div>
              <label className="block text-sm text-fg-muted mb-2">Inventory System</label>
              <select
                value={inventoryName}
                onChange={(e) => setInventoryName(e.target.value)}
                className="w-full h-12 px-4 rounded-lg bg-bg-elevated border border-border text-base text-fg outline-none focus:border-border-focus transition-colors cursor-pointer"
              >
                <option value="ox_inventory">ox_inventory</option>
                <option value="qb-inventory">qb-inventory</option>
                <option value="qs-inventory">qs-inventory</option>
                <option value="vrp">vRP</option>
              </select>
            </div>
            <p className="text-sm text-fg-faint">
              Detected: {server?.detected_inventory && server.detected_inventory.trim() !== '' ? server.detected_inventory : 'Unknown'}
            </p>
            <button
              onClick={() => save('inventory', 'v1/settings/inventory', { name: inventoryName })}
              disabled={saving === 'inventory'}
              className="h-12 px-5 rounded-lg bg-emerald-500/15 text-emerald-400 border border-emerald-500/20 text-base font-medium hover:bg-emerald-500/20 disabled:opacity-50 transition-colors"
            >
              {saving === 'inventory' ? 'Saving...' : 'Save'}
            </button>
          </div>
        </Card>
      </div>

      <Card title="Account" subtitle="Change your account settings">
        <div className="space-y-6">
          <div>
            <h3 className="text-base font-medium text-fg mb-4">Change Username</h3>
            <div className="space-y-4">
              <div>
                <label className="block text-sm text-fg-muted mb-2">Current Username</label>
                <input
                  value={me?.user?.username ?? ''}
                  disabled
                  className="w-full h-12 px-4 rounded-lg bg-bg-active border border-border text-base text-fg-faint outline-none"
                />
              </div>
              <div>
                <label className="block text-sm text-fg-muted mb-2">New Username</label>
                <input
                  value={newUsername}
                  onChange={(e) => setNewUsername(e.target.value)}
                  className="w-full h-12 px-4 rounded-lg bg-bg border border-border text-base text-fg outline-none focus:border-border-focus transition-colors"
                  placeholder="Enter new username"
                />
              </div>
              <button
                onClick={changeUsername}
                disabled={saving === 'username' || newUsername === me?.user?.username}
                className="h-12 px-5 rounded-lg bg-emerald-500/15 text-emerald-400 border border-emerald-500/20 text-base font-medium hover:bg-emerald-500/20 disabled:opacity-50 transition-colors"
              >
                {saving === 'username' ? 'Saving...' : 'Change Username'}
              </button>
            </div>
          </div>

          <div className="border-t border-border pt-6">
            <h3 className="text-base font-medium text-fg mb-4">Change Password</h3>
            <div className="space-y-4">
              <div>
                <label className="block text-sm text-fg-muted mb-2">Current Password</label>
                <input
                  type="password"
                  value={currentPassword}
                  onChange={(e) => setCurrentPassword(e.target.value)}
                  className="w-full h-12 px-4 rounded-lg bg-bg border border-border text-base text-fg outline-none focus:border-border-focus transition-colors"
                  placeholder="Enter current password"
                />
              </div>
              <div>
                <label className="block text-sm text-fg-muted mb-2">New Password</label>
                <input
                  type="password"
                  value={newPassword}
                  onChange={(e) => setNewPassword(e.target.value)}
                  className="w-full h-12 px-4 rounded-lg bg-bg border border-border text-base text-fg outline-none focus:border-border-focus transition-colors"
                  placeholder="Enter new password"
                />
              </div>
              <div>
                <label className="block text-sm text-fg-muted mb-2">Confirm New Password</label>
                <input
                  type="password"
                  value={confirmPassword}
                  onChange={(e) => setConfirmPassword(e.target.value)}
                  className="w-full h-12 px-4 rounded-lg bg-bg border border-border text-base text-fg outline-none focus:border-border-focus transition-colors"
                  placeholder="Confirm new password"
                />
              </div>
              <button
                onClick={changePassword}
                disabled={saving === 'password' || !currentPassword || !newPassword || !confirmPassword}
                className="h-12 px-5 rounded-lg bg-emerald-500/15 text-emerald-400 border border-emerald-500/20 text-base font-medium hover:bg-emerald-500/20 disabled:opacity-50 transition-colors"
              >
                {saving === 'password' ? 'Changing...' : 'Change Password'}
              </button>
            </div>
          </div>
        </div>
      </Card>
    </div>
  )
}
