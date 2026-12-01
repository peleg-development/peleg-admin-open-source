import { useEffect, useMemo, useState } from 'react'
import { Link } from 'react-router-dom'
import { usePermission } from '../contexts/PermissionsContext'
import { apiGet } from '../api/http'
import { Card, Table } from '../components'
import { SearchIcon } from '../components/icons'

type Player = {
  identifier: string
  display_name: string
  framework?: string
  license?: string
  citizenid?: string
  identifiers?: Record<string, string> | null
}

type PlayersResponse = { ok: boolean; items: Player[] }

type OnlinePlayer = {
  license: string
  identifier?: string
  citizenid?: string
  account_license?: string
  license_raw?: string
  match_keys?: string[]
}

type OnlineResponse = { ok: boolean; items: OnlinePlayer[] }

function pushKey(set: Set<string>, value: string | undefined | null) {
  if (typeof value !== 'string') {
    return
  }
  const trimmed = value.trim()
  if (trimmed === '') {
    return
  }
  set.add(trimmed)
}

function collectPlayerKeys(player: Player): string[] {
  const keys = new Set<string>()
  pushKey(keys, player.license)
  pushKey(keys, player.identifier)
  pushKey(keys, player.citizenid)
  Object.values(player.identifiers ?? {}).forEach((value) => pushKey(keys, value))
  return Array.from(keys)
}

export function PlayersPage() {
  const canViewProfile = usePermission('players.view')
  const [players, setPlayers] = useState<PlayersResponse | null>(null)
  const [online, setOnline] = useState<OnlineResponse | null>(null)
  const [search, setSearch] = useState('')
  const [onlineOnly, setOnlineOnly] = useState(false)
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    const load = async () => {
      setLoading(true)
      const [playersRes, onlineRes] = await Promise.all([
        apiGet<PlayersResponse>('v1/players').catch(() => null),
        apiGet<OnlineResponse>('v1/players/online').catch(() => null),
      ])
      setPlayers(playersRes)
      setOnline(onlineRes)
      setLoading(false)
    }

    load()
  }, [])

  const onlineSet = useMemo(() => {
    const keys = new Set<string>()
    ;(online?.items ?? []).forEach((player) => {
      pushKey(keys, player.license)
      pushKey(keys, player.identifier)
      pushKey(keys, player.citizenid)
      pushKey(keys, player.account_license)
      pushKey(keys, player.license_raw)
      ;(player.match_keys ?? []).forEach((value) => pushKey(keys, value))
    })
    return keys
  }, [online])

  const filtered = useMemo(() => {
    const q = search.toLowerCase()
    return (players?.items ?? []).filter((player) => {
      const identifiers = Object.entries(player.identifiers ?? {}).map(([k, v]) => `${k}:${v}`).join(' ').toLowerCase()
      const match = !q
        || player.display_name.toLowerCase().includes(q)
        || (player.license ?? '').toLowerCase().includes(q)
        || (player.citizenid ?? '').toLowerCase().includes(q)
        || identifiers.includes(q)
      const isOnline = collectPlayerKeys(player).some((value) => onlineSet.has(value))
      return match && (!onlineOnly || isOnline)
    })
  }, [players, search, onlineOnly, onlineSet])

  const cols = [
    {
      key: 'name',
      header: 'Player',
      render: (player: Player) => (
        <div>
          <div className="text-fg font-medium">{player.display_name}</div>
          <div className="text-2xs text-fg-faint font-mono">{player.license ?? player.identifier}</div>
          {player.identifiers && Object.keys(player.identifiers).length > 0 && (
            <div className="text-2xs text-fg-faint font-mono truncate max-w-[360px]">
              {Object.entries(player.identifiers).map(([k, v]) => `${k}:${v}`).join(' | ')}
            </div>
          )}
        </div>
      ),
    },
    { key: 'cid', header: 'Player ID', render: (player: Player) => <span className="text-xs font-mono">{player.citizenid ?? '-'}</span> },
    {
      key: 'status',
      header: 'Status',
      render: (player: Player) => {
        const isOnline = collectPlayerKeys(player).some((value) => onlineSet.has(value))
        return <span className={`text-xs px-2 py-0.5 rounded-full ${isOnline ? 'bg-success/10 text-success' : 'bg-bg-active text-fg-faint'}`}>{isOnline ? 'Online' : 'Offline'}</span>
      },
    },
    {
      key: 'action',
      header: '',
      className: 'text-right',
      render: (player: Player) => canViewProfile && (
        <Link to={`/players/${encodeURIComponent(player.license ?? player.identifier)}`} className="text-xs text-accent hover:underline">
          View -&gt;
        </Link>
      ),
    },
  ]

  return (
    <div className="space-y-4 max-w-5xl">
      <Card>
        <div className="flex flex-wrap items-center gap-3">
          <div className="relative flex-1 min-w-[240px]">
            <SearchIcon size={16} className="absolute left-4 top-1/2 -translate-y-1/2 text-fg-faint" />
            <input
              value={search}
              onChange={(e) => setSearch(e.target.value)}
              className="w-full h-12 pl-11 pr-4 rounded-lg bg-bg border border-border text-base text-fg placeholder:text-fg-faint outline-none focus:border-border-focus transition-colors"
              placeholder="Search players..."
            />
          </div>
          <label className="flex items-center gap-2 text-sm text-fg-muted cursor-pointer">
            <input type="checkbox" checked={onlineOnly} onChange={(e) => setOnlineOnly(e.target.checked)} className="rounded border-border bg-bg" />
            Online only
          </label>
        </div>
      </Card>

      <Card title="Players" subtitle={`${filtered.length} total / ${online?.items?.length ?? 0} online`} noPadding>
        <Table columns={cols} data={filtered} keyExtractor={(player) => player.identifier} emptyMessage="No players found" loading={loading} />
      </Card>
    </div>
  )
}
