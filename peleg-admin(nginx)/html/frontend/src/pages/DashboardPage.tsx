import { useEffect, useState } from 'react'
import { Link } from 'react-router-dom'
import { apiGet } from '../api/http'
import { usePermission } from '../contexts/PermissionsContext'
import { Card, CardGrid, KpiCard, Table } from '../components'
import { ActivityIcon, ServerIcon, UsersIcon } from '../components/icons'

type PingResponse = { ok: boolean; time: number }
type MeResponse = { ok: boolean; user?: { id: number; username: string } }
type PlayerItem = { identifier: string; display_name: string; license?: string; citizenid?: string }
type PlayersResponse = { ok: boolean; framework: string; items: PlayerItem[] }
type OnlinePlayer = { player_source: number; license: string; name: string; ping: number; job: string; grade: number }
type OnlinePlayersResponse = { ok: boolean; items: OnlinePlayer[] }

export function DashboardPage() {
  const canViewProfile = usePermission('players.view')
  const [ping, setPing] = useState<PingResponse | null>(null)
  const [me, setMe] = useState<MeResponse | null>(null)
  const [players, setPlayers] = useState<PlayersResponse | null>(null)
  const [online, setOnline] = useState<OnlinePlayersResponse | null>(null)
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    const load = async () => {
      setLoading(true)
      const [p, m] = await Promise.all([
        apiGet<PingResponse>('v1/ping').catch(() => null),
        apiGet<MeResponse>('v1/auth/me').catch(() => ({ ok: false })),
      ])
      setPing(p)
      setMe(m)
      if (m?.ok) {
        const [pl, on] = await Promise.all([
          apiGet<PlayersResponse>('v1/players').catch(() => null),
          apiGet<OnlinePlayersResponse>('v1/players/online').catch(() => null),
        ])
        setPlayers(pl)
        setOnline(on)
      }
      setLoading(false)
    }
    load()
  }, [])

  const spark = (n: number) => Array.from({ length: 7 }, () => n + Math.random() * 20 - 10)

  const playerCols = [
    { key: 'name', header: 'Player', render: (p: PlayerItem) => (
      <div>
        <div className="text-fg font-medium">{p.display_name}</div>
        <div className="text-2xs text-fg-faint font-mono">{p.license ?? p.identifier}</div>
      </div>
    )},
    { key: 'cid', header: 'Citizen ID', render: (p: PlayerItem) => <span className="text-xs font-mono">{p.citizenid ?? '—'}</span> },
    { key: 'action', header: '', className: 'text-right', render: (p: PlayerItem) => canViewProfile && (
      <Link to={`/players/${encodeURIComponent(p.license ?? p.identifier)}`} className="text-xs text-accent hover:underline">View →</Link>
    )},
  ]

  const onlineCols = [
    { key: 'name', header: 'Player', render: (p: OnlinePlayer) => (
      <div>
        <div className="text-fg font-medium">{p.name}</div>
        <div className="text-2xs text-fg-faint">ID: {p.player_source}</div>
      </div>
    )},
    { key: 'job', header: 'Job', render: (p: OnlinePlayer) => <span className="text-xs px-2 py-0.5 rounded-full bg-accent/10 text-accent">{p.job}</span> },
    { key: 'ping', header: 'Ping', render: (p: OnlinePlayer) => (
      <span className={`text-xs font-mono ${p.ping < 80 ? 'text-success' : p.ping < 150 ? 'text-warning' : 'text-error'}`}>{p.ping}ms</span>
    )},
  ]

  return (
    <div className="space-y-6 max-w-6xl">
      <CardGrid cols={4}>
        <KpiCard title="Status" value={ping?.ok ? 'Online' : 'Offline'} icon={<ServerIcon size={14} />} loading={loading} />
        <KpiCard title="Auth" value={me?.ok ? 'Connected' : 'Guest'} loading={loading} />
        <KpiCard title="Players" value={players?.items?.length ?? 0} change={12} changeLabel="week" icon={<UsersIcon size={14} />} sparkline={spark(50)} loading={loading} />
        <KpiCard title="Online" value={online?.items?.length ?? 0} change={online?.items?.length ? 8 : -5} changeLabel="day" icon={<ActivityIcon size={14} />} sparkline={spark(10)} loading={loading} />
      </CardGrid>

      {me?.ok ? (
        <div className="grid gap-6 lg:grid-cols-2">
          <Card title="Online Players" subtitle={`${online?.items?.length ?? 0} connected`} noPadding>
            <Table columns={onlineCols} data={online?.items?.slice(0, 5) ?? []} keyExtractor={(p) => p.license} emptyMessage="No players online" loading={loading} loadingRows={3} />
            {(online?.items?.length ?? 0) > 5 && (
              <div className="px-4 py-3 border-t border-border">
                <Link to="/players" className="text-xs text-accent hover:underline">View all {online?.items?.length} →</Link>
              </div>
            )}
          </Card>
          <Card title="Recent Players" subtitle={`${players?.items?.length ?? 0} registered`} noPadding>
            <Table columns={playerCols} data={players?.items?.slice(0, 5) ?? []} keyExtractor={(p) => p.identifier} emptyMessage="No players" loading={loading} loadingRows={3} />
            {(players?.items?.length ?? 0) > 5 && (
              <div className="px-4 py-3 border-t border-border">
                <Link to="/players" className="text-xs text-accent hover:underline">View all {players?.items?.length} →</Link>
              </div>
            )}
          </Card>
        </div>
      ) : !loading && (
        <Card>
          <div className="py-16 text-center">
            <div className="mx-auto mb-4 w-12 h-12 rounded-full bg-bg-active flex items-center justify-center">
              <UsersIcon size={20} className="text-fg-muted" />
            </div>
            <h3 className="text-lg font-medium text-fg">Authentication Required</h3>
            <p className="mt-2 text-sm text-fg-muted max-w-sm mx-auto">Sign in to access player management.</p>
            <Link to="/login" className="inline-flex mt-6 px-4 py-2 rounded bg-fg text-bg text-sm font-medium hover:bg-fg/90 transition-colors">Sign In</Link>
          </div>
        </Card>
      )}

      {me?.ok && (
        <Card title="System">
          <div className="grid gap-3 sm:grid-cols-2 lg:grid-cols-3">
            {[
              { label: 'Server Time', value: ping?.time ? new Date(ping.time * 1000).toLocaleTimeString() : '—' },
              { label: 'Admin', value: me?.user?.username ?? '—' },
              { label: 'Connection', value: ping?.ok ? 'Connected' : 'Disconnected', dot: ping?.ok },
            ].map((i) => (
              <div key={i.label} className="p-3 rounded bg-bg-hover">
                <div className="text-2xs text-fg-faint uppercase tracking-wide">{i.label}</div>
                <div className="mt-1 text-sm text-fg flex items-center gap-2">
                  {i.dot !== undefined && <span className={`w-1.5 h-1.5 rounded-full ${i.dot ? 'bg-success' : 'bg-error'}`} />}
                  {i.value}
                </div>
              </div>
            ))}
          </div>
        </Card>
      )}
    </div>
  )
}
