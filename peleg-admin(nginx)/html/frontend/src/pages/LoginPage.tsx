import { useState } from 'react'
import { useNavigate } from 'react-router-dom'
import { apiPost } from '../api/http'

export function LoginPage() {
  const navigate = useNavigate()
  const [username, setUsername] = useState('')
  const [password, setPassword] = useState('')
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState<string | null>(null)

  const onSubmit = async (e: React.FormEvent) => {
    e.preventDefault()
    setError(null)
    setLoading(true)
    try {
      await apiPost('v1/auth/login', { username, password })
      navigate('/')
      window.location.reload()
    } catch (err: unknown) {
      setError(err instanceof Error ? err.message : 'Authentication failed')
    } finally {
      setLoading(false)
    }
  }

  return (
    <div className="w-full max-w-md">
      <div className="bg-bg-elevated border border-border rounded-xl p-8">
        <div className="text-center mb-8">
          <h1 className="text-2xl font-semibold text-fg">Peleg Admin</h1>
          <p className="mt-2 text-base text-fg-muted">Server Management</p>
        </div>

        <form onSubmit={onSubmit} className="space-y-5">
          <div>
            <label className="block text-sm text-fg-muted mb-2">Username</label>
            <input
              type="text"
              value={username}
              onChange={(e) => setUsername(e.target.value)}
              className="w-full h-12 px-4 rounded-lg bg-bg border border-border text-base text-fg placeholder:text-fg-faint outline-none focus:border-border-hover transition-colors"
              placeholder="Enter username"
              autoFocus
            />
          </div>
          <div>
            <label className="block text-sm text-fg-muted mb-2">Password</label>
            <input
              type="password"
              value={password}
              onChange={(e) => setPassword(e.target.value)}
              className="w-full h-12 px-4 rounded-lg bg-bg border border-border text-base text-fg placeholder:text-fg-faint outline-none focus:border-border-hover transition-colors"
              placeholder="Enter password"
            />
          </div>
          
          {error && (
            <div className="px-4 py-3 rounded-lg bg-error/10 border border-error/20 text-base text-error">{error}</div>
          )}

          <button
            type="submit"
            disabled={loading || !username || !password}
            className="w-full h-12 rounded-lg bg-fg text-bg text-base font-medium hover:bg-fg/90 disabled:opacity-50 disabled:cursor-not-allowed transition-colors"
          >
            {loading ? 'Signing in...' : 'Sign In'}
          </button>
        </form>
      </div>
    </div>
  )
}
