import { useEffect, useState } from 'react'
import { apiGet } from '../api/http'

type HealthResponse = {
  ok: boolean
  checks?: Record<string, boolean>
}

export function HealthPage() {
  const [data, setData] = useState<HealthResponse | null>(null)
  const [error, setError] = useState<string | null>(null)

  useEffect(() => {
    apiGet<HealthResponse>('v1/health')
      .then((d) => {
        setData(d)
        setError(null)
      })
      .catch((e: unknown) => {
        setData(null)
        setError(e instanceof Error ? e.message : 'unknown_error')
      })
  }, [])

  return (
    <div className="space-y-4">
      <div className="rounded-lg border border-slate-800 bg-slate-900/40 p-4">
        <div className="text-sm text-slate-300">Health</div>
        <div className="mt-2 text-lg font-semibold">
          {data?.ok ? 'OK' : error ? 'Error' : 'Loading'}
        </div>
        {error ? <div className="mt-2 text-sm text-red-400">{error}</div> : null}
        {data?.checks ? (
          <div className="mt-3 space-y-1 text-sm text-slate-300">
            {Object.entries(data.checks).map(([k, v]) => (
              <div key={k} className="flex items-center justify-between">
                <span>{k}</span>
                <span className={v ? 'text-emerald-400' : 'text-red-400'}>{v ? 'OK' : 'FAIL'}</span>
              </div>
            ))}
          </div>
        ) : null}
      </div>
    </div>
  )
}


