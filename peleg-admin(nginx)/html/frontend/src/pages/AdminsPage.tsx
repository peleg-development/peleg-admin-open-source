import { useEffect, useState } from 'react'
import { apiDelete, apiGet, apiPut } from '../api/http'
import { Card, Table } from '../components'

type Admin = {
  id: number
  username: string
  identifier?: string | null
  peleg_license?: string | null
  peleg_identifiers?: Record<string, string> | null
  display_name?: string | null
  is_active: boolean
  must_change_password: boolean
  group_id?: number | null
  group_name?: string | null
  created_at?: string | null
  updated_at?: string | null
}

type Group = { id: number; name: string }
type AdminsResponse = { ok: boolean; items: Admin[]; groups?: Group[] }
type MeResponse = { ok: boolean; user?: { id: number } }

export function AdminsPage() {
  const [admins, setAdmins] = useState<AdminsResponse | null>(null)
  const [loading, setLoading] = useState(true)
  const [search, setSearch] = useState('')
  const [groups, setGroups] = useState<Group[]>([])
  const [meId, setMeId] = useState<number | null>(null)
  const [savingId, setSavingId] = useState<number | null>(null)
  const [deletingId, setDeletingId] = useState<number | null>(null)
  const [msg, setMsg] = useState<{ type: 'success' | 'error'; text: string } | null>(null)

  useEffect(() => {
    const load = async () => {
      setLoading(true)
      const [res, me] = await Promise.all([
        apiGet<AdminsResponse>('v1/admins').catch(() => null),
        apiGet<MeResponse>('v1/auth/me').catch(() => null),
      ])
      setAdmins(res)
      setGroups(res?.groups ?? [])
      setMeId(me?.user?.id ?? null)
      setLoading(false)
    }
    load()
  }, [])

  const updateAdmin = (adminId: number, changes: Partial<Admin>) => {
    setAdmins((prev) => {
      if (!prev) return prev
      return {
        ...prev,
        items: prev.items.map((admin) => (admin.id === adminId ? { ...admin, ...changes } : admin)),
      }
    })
  }

  const changeGroup = async (adminId: number, groupId: number) => {
    const admin = admins?.items.find((item) => item.id === adminId)
    if (!admin || groupId <= 0 || admin.group_id === groupId) return

    setSavingId(adminId)
    setMsg(null)
    try {
      await apiPut(`v1/admins/${adminId}/group`, { group_id: groupId })
      const groupName = groups.find((g) => g.id === groupId)?.name ?? null
      updateAdmin(adminId, { group_id: groupId, group_name: groupName })
      setMsg({ type: 'success', text: 'Group updated' })
    } catch (e) {
      setMsg({ type: 'error', text: e instanceof Error ? e.message : 'Failed to update group' })
    } finally {
      setSavingId(null)
    }
  }

  const removeAdmin = async (admin: Admin) => {
    if (deletingId !== null) return
    if (admin.id === meId) {
      setMsg({ type: 'error', text: 'You cannot remove your own account' })
      return
    }
    if (!window.confirm(`Remove admin "${admin.username}"?`)) return

    setDeletingId(admin.id)
    setMsg(null)
    try {
      await apiDelete(`v1/admins/${admin.id}`)
      setAdmins((prev) => {
        if (!prev) return prev
        return { ...prev, items: prev.items.filter((item) => item.id !== admin.id) }
      })
      setMsg({ type: 'success', text: 'Admin removed' })
    } catch (e) {
      setMsg({ type: 'error', text: e instanceof Error ? e.message : 'Failed to remove admin' })
    } finally {
      setDeletingId(null)
    }
  }

  const filtered = (admins?.items ?? []).filter(a => {
    if (!search) return true
    const q = search.toLowerCase()
    return a.username.toLowerCase().includes(q) || 
           (a.display_name && a.display_name.toLowerCase().includes(q)) ||
           (a.group_name && a.group_name.toLowerCase().includes(q)) ||
           (a.identifier && a.identifier.toLowerCase().includes(q)) ||
           (a.peleg_license && a.peleg_license.toLowerCase().includes(q)) ||
           Object.values(a.peleg_identifiers ?? {}).some((value) => value.toLowerCase().includes(q))
  })

  const hasGroups = groups.length > 0

  const cols = [
    {
      key: 'admin',
      header: 'Admin',
      render: (a: Admin) => (
        <div>
          <div className="text-fg font-medium">{a.username}</div>
          {a.display_name && <div className="text-xs text-fg-faint">{a.display_name}</div>}
          {a.identifier && <div className="text-2xs text-fg-faint font-mono mt-1">{a.identifier}</div>}
        </div>
      ),
    },
    {
      key: 'identifiers',
      header: 'Identifiers',
      render: (a: Admin) => {
        const entries = Object.entries(a.peleg_identifiers ?? {})
        if (entries.length === 0) {
          return <span className="text-xs text-fg-faint">No identifiers</span>
        }
        return (
          <div className="space-y-1">
            {entries.map(([key, value]) => (
              <div key={key} className="text-2xs text-fg-faint">
                <span className="text-fg-muted">{key}:</span>{' '}
                <span className="text-fg font-mono">{value}</span>
              </div>
            ))}
          </div>
        )
      },
    },
    {
      key: 'group',
      header: 'Group',
      render: (a: Admin) => (
        <div className="space-y-1">
          {hasGroups ? (
            <select
              value={a.group_id ? String(a.group_id) : ''}
              onChange={(e) => changeGroup(a.id, Number(e.target.value))}
              disabled={savingId === a.id}
              className="h-8 w-full rounded bg-bg border border-border text-xs text-fg outline-none focus:border-border-hover"
            >
              <option value="" disabled>Select group</option>
              {groups.map((group) => (
                <option key={group.id} value={group.id}>
                  {group.name}
                </option>
              ))}
            </select>
          ) : (
            <span className="text-xs text-fg-faint">{a.group_name ?? 'Unknown'}</span>
          )}
          {savingId === a.id && <div className="text-2xs text-fg-faint">Saving...</div>}
        </div>
      ),
    },
    {
      key: 'status',
      header: 'Status',
      render: (a: Admin) => (
        <div className="space-y-1">
          <span className={`text-xs px-2 py-0.5 rounded-full ${a.is_active ? 'bg-success/10 text-success' : 'bg-error/10 text-error'}`}>
            {a.is_active ? 'Active' : 'Inactive'}
          </span>
          {a.must_change_password && (
            <div className="text-xs text-warning">Must change password</div>
          )}
        </div>
      ),
    },
    {
      key: 'created',
      header: 'Created',
      render: (a: Admin) => (
        <span className="text-xs text-fg-faint">{a.created_at ? new Date(a.created_at).toLocaleDateString() : 'Unknown'}</span>
      ),
    },
    {
      key: 'actions',
      header: '',
      className: 'text-right',
      render: (a: Admin) => (
        <button
          onClick={() => removeAdmin(a)}
          disabled={deletingId === a.id || a.id === meId}
          className="text-xs text-error hover:underline disabled:opacity-50"
          title={a.id === meId ? 'You cannot remove your own account' : 'Remove admin'}
        >
          Remove
        </button>
      ),
    },
  ]

  return (
    <div className="space-y-4 max-w-6xl">
      {msg && (
        <div className={`px-4 py-3 rounded text-sm ${msg.type === 'success' ? 'bg-success/10 text-success' : 'bg-error/10 text-error'}`}>{msg.text}</div>
      )}
      <Card>
        <div className="flex flex-wrap items-center gap-3 mb-3">
          <div className="relative flex-1 min-w-[200px]">
            <input
              value={search}
              onChange={e => setSearch(e.target.value)}
              className="w-full h-9 pl-3 pr-3 rounded bg-bg border border-border text-sm text-fg placeholder:text-fg-faint outline-none focus:border-border-hover transition-colors"
              placeholder="Search admins..."
            />
          </div>
        </div>
        <div className="text-xs text-fg-faint">
          Total: <span className="text-fg-muted">{filtered.length}</span> admin{filtered.length !== 1 ? 's' : ''}
        </div>
      </Card>

      <Card title="Admins" subtitle={`${filtered.length} admin${filtered.length !== 1 ? 's' : ''} found`} noPadding>
        <Table 
          columns={cols} 
          data={filtered} 
          keyExtractor={a => String(a.id)} 
          emptyMessage="No admins found" 
          loading={loading} 
        />
      </Card>
    </div>
  )
}

