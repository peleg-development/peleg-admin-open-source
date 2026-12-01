import { useEffect, useMemo, useState } from 'react'
import { apiGet } from '../api/http'
import { Card, Table } from '../components'

type LogItem = {
  id: number
  action: string
  admin_name?: string | null
  admin_id?: number | null
  target_license?: string | null
  target_name?: string | null
  ip?: string | null
  created_at?: string | null
  metadata?: Record<string, unknown>
}

type LogsResponse = {
  ok: boolean
  show_player_ips?: boolean
  items: LogItem[]
}

export function LogsPage() {
  const [logs, setLogs] = useState<LogsResponse | null>(null)
  const [action, setAction] = useState('')
  const [license, setLicense] = useState('')
  const [loading, setLoading] = useState(true)

  const load = async () => {
    setLoading(true)
    const params = new URLSearchParams()
    if (action) params.set('action', action)
    if (license) params.set('license', license)
    const path = params.toString() ? `v1/logs?${params}` : 'v1/logs'
    const res = await apiGet<LogsResponse>(path).catch(() => null)
    setLogs(res)
    setLoading(false)
  }

  useEffect(() => {
    load()
  }, [action, license])

  const cols = useMemo(() => {
    const base = [
      { key: 'action', header: 'Action', render: (l: LogItem) => <span className="text-fg font-medium">{l.action}</span> },
      { key: 'admin', header: 'Admin', render: (l: LogItem) => <span className="text-fg">{l.admin_name ?? (l.admin_id ? `ID: ${l.admin_id}` : '-')}</span> },
      {
        key: 'target',
        header: 'Target',
        render: (l: LogItem) => (
          <div>
            {l.target_name && <div className="text-fg">{l.target_name}</div>}
            {l.target_license && <div className="text-xs font-mono text-fg-faint">{l.target_license}</div>}
            {!l.target_name && !l.target_license && <span className="text-fg-faint">-</span>}
          </div>
        ),
      },
    ]

    if (logs?.show_player_ips !== false) {
      base.push({
        key: 'ip',
        header: 'IP',
        render: (l: LogItem) => <span className="text-xs font-mono text-fg-faint">{l.ip ?? '-'}</span>,
      })
    }

    base.push({
      key: 'time',
      header: 'Time',
      render: (l: LogItem) => <span className="text-xs text-fg-faint">{l.created_at ?? '-'}</span>,
    })

    return base
  }, [logs?.show_player_ips])

  return (
    <div className="space-y-4 max-w-5xl">
      <Card>
        <div className="flex flex-wrap items-end gap-4">
          <div className="flex-1 min-w-[180px]">
            <label className="block text-sm text-fg-muted mb-2">Action</label>
            <input
              value={action}
              onChange={(e) => setAction(e.target.value)}
              className="w-full h-12 px-4 rounded-lg bg-bg border border-border text-base text-fg placeholder:text-fg-faint outline-none focus:border-border-focus transition-colors"
              placeholder="e.g. players.list"
            />
          </div>
          <div className="flex-1 min-w-[180px]">
            <label className="block text-sm text-fg-muted mb-2">Player / License</label>
            <input
              value={license}
              onChange={(e) => setLicense(e.target.value)}
              className="w-full h-12 px-4 rounded-lg bg-bg border border-border text-base text-fg placeholder:text-fg-faint outline-none focus:border-border-focus transition-colors"
              placeholder="license:... or user id"
            />
          </div>
          <button onClick={load} className="h-12 px-5 rounded-lg bg-bg-active text-base text-fg hover:bg-bg-hover transition-colors">
            Apply
          </button>
        </div>
        {logs?.show_player_ips === false && (
          <div className="mt-3 text-sm text-fg-faint">
            Player IPs are hidden by the current logging setting.
          </div>
        )}
      </Card>

      <Card title="Audit Log" noPadding>
        <Table columns={cols} data={logs?.items ?? []} keyExtractor={(l) => String(l.id)} emptyMessage="No logs found" loading={loading} />
      </Card>
    </div>
  )
}
