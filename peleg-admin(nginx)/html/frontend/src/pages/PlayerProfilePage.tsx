import { useEffect, useState } from 'react'
import { Link, useParams } from 'react-router-dom'
import { apiDelete, apiGet, apiPost, apiPut } from '../api/http'
import { usePermission } from '../contexts/PermissionsContext'
import { Card, Table } from '../components'

type PlayerProfile = {
  identifier: string
  license: string
  citizenid?: string | null
  display_name: string
  job?: string | null
  grade?: number | null
  gang?: string | null
  gang_grade?: number | null
  money?: Record<string, number> | null
  framework: string
}

type InventoryItem = {
  name: string
  amount: number
  slot?: number
  metadata?: Record<string, unknown>
}

type PelegHistoryItem = {
  reason?: string
  date?: string
  admin?: string
  expirationTime?: number
  adminIdentifier?: string
}

type PelegSummary = {
  trust_score: number | null
  warnings?: PelegHistoryItem[]
  admin_jail_history: PelegHistoryItem[]
  kick_history: PelegHistoryItem[]
  identifiers?: Record<string, string> | null
  last_seen?: string | null
  playtime?: number | null
  created_at?: string | null
  name?: string | null
}

type ProfileResponse = {
  ok: boolean
  framework: string
  player: PlayerProfile
  inventory: { system: string; items: InventoryItem[]; source?: string }
  peleg: { items: Array<{ key: string; value: unknown }>; red: unknown }
  peleg_summary?: PelegSummary | null
  online?: {
    license: string
    identifier?: string | null
    citizenid?: string | null
    account_license?: string | null
    license_raw?: string | null
    name: string
    display_name?: string | null
    last_seen?: string | null
    source?: string | null
    is_online?: boolean
    job?: string | { name?: string; label?: string } | null
    grade?: number | null
    match_keys?: string[]
  } | null
}

type Warning = { warning_id: string; reason: string; revoked_at: string | null; created_at: string }
type Ban = { ban_id: string; reason: string; expires_at: string | null; revoked_at: string | null; created_at: string }
type WarningsResponse = { ok: boolean; items: Warning[] }
type BansResponse = { ok: boolean; items: Ban[] }

export function PlayerProfilePage() {
  const canViewWarnings = usePermission('warnings.view')
  const canCreateWarning = usePermission('warnings.create')
  const canRevokeWarning = usePermission('warnings.revoke')
  const canViewBans = usePermission('bans.view')
  const canRevokeBan = usePermission('bans.revoke')
  const canCreateBan = usePermission('bans.create')
  const tempGrant = usePermission('bans.create.temporary')
  const permanentGrant = usePermission('bans.create.permanent')
  const canBanTemporarily = canCreateBan || tempGrant
  const canBanPermanently = canCreateBan || permanentGrant
  const { license: param } = useParams()
  const license = param ? decodeURIComponent(param) : ''

  const [profile, setProfile] = useState<ProfileResponse | null>(null)
  const [warnings, setWarnings] = useState<WarningsResponse | null>(null)
  const [bans, setBans] = useState<BansResponse | null>(null)
  const [loading, setLoading] = useState(true)
  const [error, setError] = useState<string | null>(null)

  // Job form
  const [jobName, setJobName] = useState('')
  const [jobGrade, setJobGrade] = useState('')

  // Gang form
  const [gangName, setGangName] = useState('')
  const [gangGrade, setGangGrade] = useState('')

  // Money form
  const [moneyMode, setMoneyMode] = useState<'set' | 'add' | 'remove'>('set')
  const [moneyCash, setMoneyCash] = useState('')
  const [moneyBank, setMoneyBank] = useState('')
  const [moneyCrypto, setMoneyCrypto] = useState('')
  const [moneyBlack, setMoneyBlack] = useState('')

  // Inventory form
  const [invAction, setInvAction] = useState<'add' | 'remove' | 'set'>('add')
  const [invName, setInvName] = useState('')
  const [invAmount, setInvAmount] = useState('1')
  const [invMeta, setInvMeta] = useState('')

  // Warnings/Bans form
  const [warnReason, setWarnReason] = useState('')
  const [banReason, setBanReason] = useState('')
  const [banExpires, setBanExpires] = useState('')

  const load = async () => {
    if (!license) return
    setLoading(true)
    setError(null)
    try {
      const [p, w, b] = await Promise.all([
        apiGet<ProfileResponse>(`v1/players/${encodeURIComponent(license)}`),
        canViewWarnings ? apiGet<WarningsResponse>(`v1/players/${encodeURIComponent(license)}/warnings`).catch(() => null) : null,
        canViewBans ? apiGet<BansResponse>(`v1/players/${encodeURIComponent(license)}/bans`).catch(() => null) : null,
      ])
      setProfile(p)
      setWarnings(w)
      setBans(b)
      if (p?.player) {
        setJobName((p.player.job && p.player.job.trim()) ? p.player.job : '')
        setJobGrade(p.player.grade !== null && p.player.grade !== undefined ? p.player.grade.toString() : '')
        setGangName((p.player.gang && p.player.gang.trim()) ? p.player.gang : '')
        setGangGrade(p.player.gang_grade !== null && p.player.gang_grade !== undefined ? p.player.gang_grade.toString() : '')
        const m = p.player.money ?? {}
        setMoneyCash(m.cash?.toString() ?? '')
        setMoneyBank(m.bank?.toString() ?? '')
        setMoneyCrypto(m.crypto?.toString() ?? '')
        setMoneyBlack((m.black_money ?? m.black)?.toString() ?? '')
      }
    } catch (e) {
      setError(e instanceof Error ? e.message : 'Failed to load')
    } finally {
      setLoading(false)
    }
  }

  useEffect(() => { load() }, [license, canViewWarnings, canViewBans])

  const updateJob = async () => {
    if (!jobName) return
    try {
      await apiPut(`v1/players/${encodeURIComponent(license)}/job`, { job: jobName, grade: jobGrade ? parseInt(jobGrade) : undefined })
      load()
    } catch (e) { setError(e instanceof Error ? e.message : 'Failed') }
  }

  const updateGang = async () => {
    try {
      await apiPut(`v1/players/${encodeURIComponent(license)}/gang`, { gang: gangName, grade: gangGrade ? parseInt(gangGrade) : undefined })
      load()
    } catch (e) { setError(e instanceof Error ? e.message : 'Failed') }
  }

  const updateMoney = async () => {
    const money: Record<string, number> = {}
    if (moneyCash) money.cash = parseFloat(moneyCash)
    if (moneyBank) money.bank = parseFloat(moneyBank)
    if (moneyCrypto) money.crypto = parseFloat(moneyCrypto)
    if (moneyBlack) money.black_money = parseFloat(moneyBlack)
    if (Object.keys(money).length === 0) return
    try {
      await apiPut(`v1/players/${encodeURIComponent(license)}/money`, { mode: moneyMode, money })
      load()
    } catch (e) { setError(e instanceof Error ? e.message : 'Failed') }
  }

  const updateInventory = async () => {
    if (!invName || !invAmount) return
    let meta: unknown
    if (invMeta) {
      try { meta = JSON.parse(invMeta) } catch { setError('Invalid JSON'); return }
    }
    try {
      await apiPost(`v1/players/${encodeURIComponent(license)}/inventory`, {
        action: invAction, name: invName, amount: parseInt(invAmount), metadata: meta
      })
      setInvName('')
      setInvAmount('1')
      setInvMeta('')
      load()
    } catch (e) { setError(e instanceof Error ? e.message : 'Failed') }
  }

  const addWarning = async () => {
    if (!warnReason) return
    try {
      await apiPost(`v1/players/${encodeURIComponent(license)}/warnings`, { reason: warnReason })
      setWarnReason('')
      load()
    } catch (e) { setError(e instanceof Error ? e.message : 'Failed') }
  }

  const addBan = async () => {
    if (!banReason || (!canBanPermanently && !banExpires)) return
    try {
      const expiresAt = banExpires ? new Date(banExpires).toISOString() : null
      await apiPost(`v1/players/${encodeURIComponent(license)}/bans`, { reason: banReason, expires_at: expiresAt })
      setBanReason('')
      setBanExpires('')
      load()
    } catch (e) { setError(e instanceof Error ? e.message : 'Failed') }
  }

  const revoke = async (type: 'warnings' | 'bans', id: string) => {
    const reason = prompt('Revoke reason (optional)') ?? ''
    try {
      await apiDelete(`v1/players/${encodeURIComponent(license)}/${type}/${id}`, reason ? { reason } : undefined)
      load()
    } catch (e) { setError(e instanceof Error ? e.message : 'Failed') }
  }

  const player = profile?.player
  const money = player?.money ?? {}
  const inventory = profile?.inventory?.items ?? []
  const pelegData = profile?.peleg?.items ?? []
  const pelegSummary = profile?.peleg_summary
  const playerIdLabel = player?.framework === 'vrp' ? 'User ID' : 'Citizen ID'
  const playtimeValue = pelegSummary?.playtime !== null && pelegSummary?.playtime !== undefined
    ? `${Math.floor(pelegSummary.playtime / 60)}h ${pelegSummary.playtime % 60}m`
    : '-'

  const inputClass = 'w-full h-9 px-3 rounded bg-bg border border-border text-sm text-fg placeholder:text-fg-faint outline-none focus:border-border-hover transition-colors'
  const selectClass = inputClass + ' cursor-pointer'
  const btnClass = 'h-9 px-4 rounded text-sm font-medium transition-colors disabled:opacity-50'
  const btnPrimary = btnClass + ' bg-fg text-bg hover:bg-fg/90'
  const btnSecondary = btnClass + ' bg-bg-active text-fg hover:bg-bg-hover'

  if (loading) return <div className="text-center py-12 text-fg-muted">Loading...</div>
  if (!player) return <div className="text-center py-12 text-fg-muted">Player not found</div>

  return (
    <div className="space-y-6 max-w-6xl">
      {/* Breadcrumb */}
      <div className="flex items-center gap-2 text-sm text-fg-muted">
        <Link to="/players" className="hover:text-fg">Players</Link>
        <span>/</span>
        <span className="text-fg">{player.display_name}</span>
      </div>

      {error && <div className="px-4 py-3 rounded bg-error/10 border border-error/20 text-sm text-error">{error}</div>}

      {/* Player Info */}
      <div className="grid gap-4 lg:grid-cols-2">
        <Card>
          <div className="flex items-start justify-between mb-4">
            <div>
              <h2 className="text-lg font-semibold text-fg">{player.display_name}</h2>
              <p className="text-xs text-fg-faint font-mono mt-1">{license}</p>
            </div>
            {profile?.online ? (
              <div className="text-right">
                <span className="text-xs px-2 py-1 rounded-full bg-success/10 text-success">Online</span>
                {profile.online.last_seen && (
                  <div className="mt-1 text-2xs text-fg-faint">Last seen {profile.online.last_seen}</div>
                )}
              </div>
            ) : (
              <span className="text-xs px-2 py-1 rounded-full bg-bg-active text-fg-faint">Offline</span>
            )}
          </div>
          <div className="grid gap-3 sm:grid-cols-2">
            {[
              {
                label: 'Job',
                value: (player.job && player.job.trim()) ? `${player.job}${player.grade !== null && player.grade !== undefined ? ` (${player.grade})` : ''}` : '-',
              },
              {
                label: 'Gang',
                value: (player.gang && player.gang.trim()) ? `${player.gang}${player.gang_grade !== null && player.gang_grade !== undefined ? ` (${player.gang_grade})` : ''}` : '-',
              },
              { label: playerIdLabel, value: player.citizenid ?? '-' },
              { label: 'Identifier', value: player.identifier },
            ].map(i => (
              <div key={i.label} className="p-3 rounded bg-bg-hover">
                <div className="text-2xs text-fg-faint uppercase">{i.label}</div>
                <div className="mt-1 text-sm text-fg font-mono truncate">{i.value || '-'}</div>
              </div>
            ))}
          </div>
        </Card>

        <Card title="Money">
          <div className="grid gap-3 sm:grid-cols-2 mb-4">
            {Object.entries(money).map(([k, v]) => (
              <div key={k} className="flex justify-between p-3 rounded bg-bg-hover">
                <span className="text-xs text-fg-faint uppercase">{k}</span>
                <span className="text-sm font-mono text-success">${v?.toLocaleString()}</span>
              </div>
            ))}
            {Object.keys(money).length === 0 && <div className="text-sm text-fg-muted col-span-2">No data</div>}
          </div>
          <div className="border-t border-border pt-4 space-y-3">
            <div className="grid gap-2 sm:grid-cols-4">
              <input value={moneyCash} onChange={e => setMoneyCash(e.target.value)} className={inputClass} placeholder="Cash" type="number" />
              <input value={moneyBank} onChange={e => setMoneyBank(e.target.value)} className={inputClass} placeholder="Bank" type="number" />
              <input value={moneyCrypto} onChange={e => setMoneyCrypto(e.target.value)} className={inputClass} placeholder="Crypto" type="number" />
              <input value={moneyBlack} onChange={e => setMoneyBlack(e.target.value)} className={inputClass} placeholder="Black" type="number" />
            </div>
            <div className="flex gap-2">
              <select value={moneyMode} onChange={e => setMoneyMode(e.target.value as 'set' | 'add' | 'remove')} className={selectClass + ' flex-1'}>
                <option value="set">Set</option>
                <option value="add">Add</option>
                <option value="remove">Remove</option>
              </select>
              <button onClick={updateMoney} className={btnPrimary}>Apply</button>
            </div>
          </div>
        </Card>
      </div>

      {/* Job & Gang */}
      <div className="grid gap-4 lg:grid-cols-2">
        <Card title="Update Job" subtitle={player.job && player.job.trim() ? `Current: ${player.job}${player.grade !== null && player.grade !== undefined ? ` (${player.grade})` : ''}` : 'Current: None'}>
          <div className="flex gap-2">
            <input value={jobName} onChange={e => setJobName(e.target.value)} className={inputClass + ' flex-1 min-w-[140px]'} placeholder="Job name" />
            <input value={jobGrade} onChange={e => setJobGrade(e.target.value)} className={inputClass + ' w-20'} placeholder="Grade" type="number" />
            <button onClick={updateJob} disabled={!jobName.trim()} className={btnPrimary}>Update</button>
          </div>
        </Card>
        <Card title="Update Gang" subtitle={player.gang && player.gang.trim() ? `Current: ${player.gang}${player.gang_grade !== null && player.gang_grade !== undefined ? ` (${player.gang_grade})` : ''}` : 'Current: None'}>
          <div className="flex gap-2">
            <input value={gangName} onChange={e => setGangName(e.target.value)} className={inputClass + ' flex-1 min-w-[140px]'} placeholder="Gang name (empty to clear)" />
            <input value={gangGrade} onChange={e => setGangGrade(e.target.value)} className={inputClass + ' w-20'} placeholder="Grade" type="number" />
            <button onClick={updateGang} className={btnPrimary}>Update</button>
          </div>
        </Card>
      </div>

      {/* Inventory */}
      <Card title="Inventory" subtitle={`${inventory.length} items`}>
        <div className="flex flex-wrap gap-2 mb-4">
          <select value={invAction} onChange={e => setInvAction(e.target.value as 'add' | 'remove' | 'set')} className={selectClass + ' w-24'}>
            <option value="add">Add</option>
            <option value="remove">Remove</option>
            <option value="set">Set</option>
          </select>
          <input value={invName} onChange={e => setInvName(e.target.value)} className={inputClass + ' flex-1 min-w-[120px]'} placeholder="Item name" />
          <input value={invAmount} onChange={e => setInvAmount(e.target.value)} className={inputClass + ' w-20'} placeholder="Qty" type="number" />
          <input value={invMeta} onChange={e => setInvMeta(e.target.value)} className={inputClass + ' flex-1 min-w-[150px]'} placeholder="Metadata JSON (optional)" />
          <button onClick={updateInventory} disabled={!invName} className={btnPrimary}>Apply</button>
        </div>
        <div className="border-t border-border -mx-4 -mb-4">
          <Table
            columns={[
              { key: 'name', header: 'Item', render: (i: InventoryItem) => <span className="text-fg">{i.name}</span> },
              { key: 'amount', header: 'Qty', render: (i: InventoryItem) => <span>{i.amount}</span> },
              { key: 'slot', header: 'Slot', render: (i: InventoryItem) => <span className="text-fg-faint">{i.slot ?? '-'}</span> },
              { key: 'meta', header: 'Metadata', render: (i: InventoryItem) => (
                <span className="text-2xs text-fg-faint font-mono truncate max-w-[200px] block">
                  {i.metadata ? JSON.stringify(i.metadata) : '-'}
                </span>
              )},
            ]}
            data={inventory}
            keyExtractor={(i, idx) => `${i.name}-${idx}`}
            emptyMessage="Empty inventory"
          />
        </div>
      </Card>

      {/* Peleg Summary */}
      {pelegSummary && (
        <Card title="Peleg Summary" subtitle="Trust score & history">
          <div className="grid gap-3 sm:grid-cols-4 mb-4">
            {[
              { label: 'Trust Score', value: pelegSummary.trust_score ?? '-' },
              { label: 'Playtime', value: playtimeValue },
              { label: 'Last Seen', value: pelegSummary.last_seen ?? '-' },
              { label: 'Created', value: pelegSummary.created_at ?? '-' },
            ].map(i => (
              <div key={i.label} className="p-3 rounded bg-bg-hover">
                <div className="text-2xs text-fg-faint uppercase">{i.label}</div>
                <div className="mt-1 text-sm text-fg">{i.value}</div>
              </div>
            ))}
          </div>
          {pelegSummary.identifiers && Object.keys(pelegSummary.identifiers).length > 0 && (
            <div className="mb-4">
              <h4 className="text-xs text-fg-muted mb-2">Identifiers</h4>
              <div className="grid gap-2 sm:grid-cols-2">
                {Object.entries(pelegSummary.identifiers).map(([k, v]) => (
                  <div key={k} className="flex justify-between p-2 rounded bg-bg-hover text-xs">
                    <span className="text-fg-faint">{k}</span>
                    <span className="text-fg font-mono truncate max-w-[200px]">{v}</span>
                  </div>
                ))}
              </div>
            </div>
          )}
          <div className="grid gap-4 lg:grid-cols-3">
            {canViewWarnings && pelegSummary.warnings && <div>
              <h4 className="text-xs text-fg-muted mb-2">Peleg Warnings ({pelegSummary.warnings.length})</h4>
              <div className="space-y-2 max-h-40 overflow-y-auto">
                {pelegSummary.warnings.length === 0 ? <div className="text-xs text-fg-faint">None</div> : pelegSummary.warnings.map((w, i) => (
                  <div key={i} className="p-2 rounded bg-bg-hover text-xs">
                    <div className="text-fg">{w.reason ?? '-'}</div>
                    <div className="text-fg-faint mt-1">{w.date ?? '-'} | {w.admin ?? '-'}</div>
                  </div>
                ))}
              </div>
            </div>}
            <div>
              <h4 className="text-xs text-fg-muted mb-2">Admin Jail ({pelegSummary.admin_jail_history.length})</h4>
              <div className="space-y-2 max-h-40 overflow-y-auto">
                {pelegSummary.admin_jail_history.length === 0 ? <div className="text-xs text-fg-faint">None</div> : pelegSummary.admin_jail_history.map((j, i) => (
                  <div key={i} className="p-2 rounded bg-bg-hover text-xs">
                    <div className="text-fg">{j.reason ?? '-'}</div>
                    <div className="text-fg-faint mt-1">{j.date ?? '-'} | {j.admin ?? '-'}</div>
                  </div>
                ))}
              </div>
            </div>
            <div>
              <h4 className="text-xs text-fg-muted mb-2">Kick History ({pelegSummary.kick_history.length})</h4>
              <div className="space-y-2 max-h-40 overflow-y-auto">
                {pelegSummary.kick_history.length === 0 ? <div className="text-xs text-fg-faint">None</div> : pelegSummary.kick_history.map((k, i) => (
                  <div key={i} className="p-2 rounded bg-bg-hover text-xs">
                    <div className="text-fg">{k.reason ?? '-'}</div>
                    <div className="text-fg-faint mt-1">{k.date ?? '-'} | {k.admin ?? '-'}</div>
                  </div>
                ))}
              </div>
            </div>
          </div>
        </Card>
      )}

      {/* Raw Peleg Data */}
      {pelegData.length > 0 && (
        <Card title="Peleg Raw Data" subtitle={`${pelegData.length} entries - Red: ${profile?.peleg?.red !== undefined ? JSON.stringify(profile.peleg.red) : 'N/A'}`} noPadding>
          <Table
            columns={[
              { key: 'key', header: 'Key', render: (d: { key: string; value: unknown }) => <span className="text-fg">{d.key}</span> },
              { key: 'value', header: 'Value', render: (d: { key: string; value: unknown }) => (
                <span className="text-xs text-fg-muted font-mono truncate max-w-[400px] block">
                  {typeof d.value === 'string' ? d.value : JSON.stringify(d.value)}
                </span>
              )},
            ]}
            data={pelegData}
            keyExtractor={(d, i) => `${d.key}-${i}`}
            emptyMessage="No data"
          />
        </Card>
      )}

      {/* Warnings & Bans */}
      <div className="grid gap-4 lg:grid-cols-2">
        {(canViewWarnings || canCreateWarning) && <Card title="Warnings" headerAction={canCreateWarning &&
          <div className="flex gap-2">
            <input value={warnReason} onChange={e => setWarnReason(e.target.value)} className="h-8 w-32 px-2 rounded bg-bg border border-border text-xs text-fg outline-none" placeholder="Reason" />
            <button onClick={addWarning} disabled={!warnReason} className="h-8 px-3 rounded bg-warning text-bg text-xs font-medium disabled:opacity-50">Add</button>
          </div>
        } noPadding>
          {canViewWarnings && <Table
            columns={[
              { key: 'reason', header: 'Reason', render: (w: Warning) => <span className="text-fg">{w.reason}</span> },
              { key: 'date', header: 'Date', render: (w: Warning) => <span className="text-xs text-fg-faint">{w.created_at}</span> },
              { key: 'status', header: 'Status', render: (w: Warning) => w.revoked_at ? <span className="text-xs text-fg-faint">Revoked</span> : <span className="text-xs text-warning">Active</span> },
              { key: 'action', header: '', className: 'text-right', render: (w: Warning) => canRevokeWarning && !w.revoked_at && (
                <button onClick={() => revoke('warnings', w.warning_id)} className="text-xs text-error hover:underline">Revoke</button>
              )},
            ]}
            data={warnings?.items ?? []}
            keyExtractor={w => w.warning_id}
            emptyMessage="No warnings"
          />}
        </Card>}

        {(canViewBans || canBanTemporarily || canBanPermanently) && <Card title="Bans" headerAction={(canBanTemporarily || canBanPermanently) &&
          <div className="flex gap-2">
            <input value={banReason} onChange={e => setBanReason(e.target.value)} className="h-8 w-24 px-2 rounded bg-bg border border-border text-xs text-fg outline-none" placeholder="Reason" />
            {canBanTemporarily && <input type="datetime-local" value={banExpires} onChange={e => setBanExpires(e.target.value)} required={!canBanPermanently} aria-label={canBanPermanently ? 'Optional ban expiration' : 'Required ban expiration'} className="h-8 px-2 rounded bg-bg border border-border text-xs text-fg outline-none" />}
            <button onClick={addBan} disabled={!banReason || (!canBanPermanently && !banExpires)} className="h-8 px-3 rounded bg-error text-fg text-xs font-medium disabled:opacity-50">{canBanPermanently && !banExpires ? 'Ban permanently' : 'Ban'}</button>
          </div>
        } noPadding>
          {canViewBans && <Table
            columns={[
              { key: 'reason', header: 'Reason', render: (b: Ban) => <span className="text-fg">{b.reason}</span> },
              { key: 'expires', header: 'Expires', render: (b: Ban) => <span className="text-xs text-fg-faint">{b.expires_at ?? 'Never'}</span> },
              { key: 'status', header: 'Status', render: (b: Ban) => b.revoked_at ? <span className="text-xs text-fg-faint">Revoked</span> : <span className="text-xs text-error">Active</span> },
              { key: 'action', header: '', className: 'text-right', render: (b: Ban) => canRevokeBan && !b.revoked_at && (
                <button onClick={() => revoke('bans', b.ban_id)} className="text-xs text-error hover:underline">Revoke</button>
              )},
            ]}
            data={bans?.items ?? []}
            keyExtractor={b => b.ban_id}
            emptyMessage="No bans"
          />}
        </Card>}
      </div>
    </div>
  )
}
