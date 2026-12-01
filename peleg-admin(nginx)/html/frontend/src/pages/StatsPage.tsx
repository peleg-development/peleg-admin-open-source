import { useEffect, useMemo, useState } from 'react'
import { Link } from 'react-router-dom'
import { apiGet } from '../api/http'
import { Card, Table } from '../components'
import { SearchIcon } from '../components/icons'

type Player = {
  identifier: string
  license: string
  display_name: string
  money?: Record<string, number>
  money_total?: number
  duplicate_serials?: number
  identifiers?: Record<string, string> | null
}

type DuplicateSerial = {
  serial: string
  item_name: string
  count: number
  players: Array<{ license: string; display_name: string; amount: number }>
}

type StatsResponse = {
  ok: boolean
  framework: string
  inventory_system: string
  players: Player[]
  duplicates?: DuplicateSerial[]
}

export function StatsPage() {
  const [stats, setStats] = useState<StatsResponse | null>(null)
  const [search, setSearch] = useState('')
  const [sort, setSort] = useState<'desc' | 'asc' | 'name' | 'dupes'>('desc')
  const [tab, setTab] = useState<'economy' | 'duplicates'>('economy')
  const [loading, setLoading] = useState(true)

  useEffect(() => {
    const load = async () => {
      setLoading(true)
      const res = await apiGet<StatsResponse>('v1/stats').catch(() => null)
      setStats(res)
      setLoading(false)
    }
    load()
  }, [])

  const filtered = useMemo(() => {
    const q = search.toLowerCase()
    let result = (stats?.players ?? []).filter(p => {
      const identifiers = Object.entries(p.identifiers ?? {}).map(([k, v]) => `${k}:${v}`).join(' ').toLowerCase()
      return !q
        || p.display_name.toLowerCase().includes(q)
        || p.license.toLowerCase().includes(q)
        || identifiers.includes(q)
    })
    if (sort === 'name') result = [...result].sort((a, b) => a.display_name.localeCompare(b.display_name))
    else if (sort === 'asc') result = [...result].sort((a, b) => (a.money_total ?? 0) - (b.money_total ?? 0))
    else if (sort === 'dupes') result = [...result].sort((a, b) => (b.duplicate_serials ?? 0) - (a.duplicate_serials ?? 0))
    else result = [...result].sort((a, b) => (b.money_total ?? 0) - (a.money_total ?? 0))
    return result
  }, [stats, search, sort])

  const duplicates = stats?.duplicates ?? []

  const playerCols = [
    { key: 'name', header: 'Player', render: (p: Player) => (
      <Link to={`/players/${encodeURIComponent(p.license)}`} className="block hover:text-accent">
        <div className="text-fg font-medium">{p.display_name}</div>
        <div className="text-2xs text-fg-faint font-mono">{p.license}</div>
        {p.identifiers && Object.keys(p.identifiers).length > 0 && (
          <div className="text-2xs text-fg-faint font-mono truncate max-w-[360px]">
            {Object.entries(p.identifiers).map(([k, v]) => `${k}:${v}`).join(' · ')}
          </div>
        )}
      </Link>
    )},
    { key: 'cash', header: 'Cash', render: (p: Player) => <span className="text-xs font-mono text-success">${(p.money?.cash ?? 0).toLocaleString()}</span> },
    { key: 'bank', header: 'Bank', render: (p: Player) => <span className="text-xs font-mono text-accent">${(p.money?.bank ?? 0).toLocaleString()}</span> },
    { key: 'total', header: 'Total', render: (p: Player) => <span className="text-sm font-mono font-medium text-fg">${(p.money_total ?? 0).toLocaleString()}</span> },
    { key: 'dupes', header: 'Dupes', render: (p: Player) => (
      <span className={`text-xs font-mono ${(p.duplicate_serials ?? 0) > 0 ? 'text-error' : 'text-fg-faint'}`}>
        {p.duplicate_serials ?? 0}
      </span>
    )},
  ]

  const dupeCols = [
    { key: 'serial', header: 'Serial', render: (d: DuplicateSerial) => <span className="text-fg font-mono text-xs">{d.serial}</span> },
    { key: 'item', header: 'Item', render: (d: DuplicateSerial) => <span className="text-fg">{d.item_name}</span> },
    { key: 'count', header: 'Count', render: (d: DuplicateSerial) => <span className="text-error font-medium">{d.count}</span> },
    { key: 'players', header: 'Players', render: (d: DuplicateSerial) => (
      <div className="space-y-1">
        {d.players.slice(0, 3).map((p, i) => (
          <Link key={i} to={`/players/${encodeURIComponent(p.license)}`} className="block text-xs hover:text-accent">
            {p.display_name} <span className="text-fg-faint">({p.amount}x)</span>
          </Link>
        ))}
        {d.players.length > 3 && <span className="text-xs text-fg-faint">+{d.players.length - 3} more</span>}
      </div>
    )},
  ]

  const tabClass = (active: boolean) => `px-4 py-2 text-sm font-medium transition-colors ${active ? 'text-fg border-b-2 border-fg' : 'text-fg-muted hover:text-fg'}`

  return (
    <div className="space-y-4 max-w-6xl">
      <Card>
        <div className="flex flex-wrap items-center gap-4 mb-4">
          <div className="relative flex-1 min-w-[240px]">
            <SearchIcon size={16} className="absolute left-4 top-1/2 -translate-y-1/2 text-fg-faint" />
            <input
              value={search}
              onChange={e => setSearch(e.target.value)}
              className="w-full h-12 pl-11 pr-4 rounded-lg bg-bg border border-border text-base text-fg placeholder:text-fg-faint outline-none focus:border-border-focus transition-colors"
              placeholder="Search players..."
            />
          </div>
          <select
            value={sort}
            onChange={e => setSort(e.target.value as 'desc' | 'asc' | 'name' | 'dupes')}
            className="h-12 px-4 rounded-lg bg-bg border border-border text-base text-fg outline-none cursor-pointer"
          >
            <option value="desc">Richest first</option>
            <option value="asc">Poorest first</option>
            <option value="dupes">Most duplicates</option>
            <option value="name">Name A-Z</option>
          </select>
        </div>
        <div className="text-sm text-fg-faint">
          Players: <span className="text-fg-muted">{stats?.players?.length ?? 0}</span>
          {duplicates.length > 0 && (
            <>
              {' • '}
              <span className="text-error">Duplicate serials: {duplicates.length}</span>
            </>
          )}
        </div>
      </Card>

      {/* Tabs */}
      <div className="flex border-b border-border">
        <button onClick={() => setTab('economy')} className={tabClass(tab === 'economy')}>Economy</button>
        <button onClick={() => setTab('duplicates')} className={tabClass(tab === 'duplicates')}>
          Duplicate Serials {duplicates.length > 0 && <span className="ml-1 px-1.5 py-0.5 rounded bg-error/20 text-error text-xs">{duplicates.length}</span>}
        </button>
      </div>

      {tab === 'economy' && (
        <Card title="Economy Overview" subtitle={`${filtered.length} players`} noPadding>
          <Table columns={playerCols} data={filtered} keyExtractor={p => p.identifier} emptyMessage="No data" loading={loading} />
        </Card>
      )}

      {tab === 'duplicates' && (
        <Card title="Duplicate Serial Weapons" subtitle={`${duplicates.length} duplicated items found`} noPadding>
          {duplicates.length === 0 ? (
            <div className="px-4 py-8 text-center text-fg-muted">
              <div className="text-success text-lg mb-2">✓</div>
              No duplicate serial numbers detected
            </div>
          ) : (
            <Table columns={dupeCols} data={duplicates} keyExtractor={d => d.serial} emptyMessage="No duplicates" loading={loading} />
          )}
        </Card>
      )}
    </div>
  )
}
