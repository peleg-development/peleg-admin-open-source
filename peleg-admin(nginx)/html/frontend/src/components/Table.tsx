import { ReactNode } from 'react'

type Column<T> = {
  key: string
  header: string
  className?: string
  render?: (item: T, index: number) => ReactNode
}

type TableProps<T> = {
  columns: Column<T>[]
  data: T[]
  keyExtractor: (item: T, index: number) => string
  emptyMessage?: string
  loading?: boolean
  loadingRows?: number
}

export function Table<T>({ columns, data, keyExtractor, emptyMessage = 'No data', loading, loadingRows = 5 }: TableProps<T>) {
  return (
    <div className="overflow-x-auto">
      <table className="w-full text-base">
        <thead>
          <tr className="border-b border-border">
            {columns.map((col) => (
              <th key={col.key} className={`px-5 py-4 text-left text-sm font-medium text-fg-faint uppercase tracking-wide ${col.className ?? ''}`}>
                {col.header}
              </th>
            ))}
          </tr>
        </thead>
        <tbody className="divide-y divide-border">
          {loading ? (
            Array.from({ length: loadingRows }).map((_, i) => (
              <tr key={i}>
                {columns.map((col) => (
                  <td key={col.key} className="px-5 py-4">
                    <div className="h-5 w-24 bg-bg-active rounded animate-pulse" />
                  </td>
                ))}
              </tr>
            ))
          ) : data.length === 0 ? (
            <tr>
              <td colSpan={columns.length} className="px-5 py-10 text-center text-fg-muted">{emptyMessage}</td>
            </tr>
          ) : (
            data.map((item, i) => (
              <tr key={keyExtractor(item, i)} className="hover:bg-bg-hover transition-colors">
                {columns.map((col) => (
                  <td key={col.key} className={`px-5 py-4 text-fg-muted ${col.className ?? ''}`}>
                    {col.render ? col.render(item, i) : (item as Record<string, unknown>)[col.key]?.toString()}
                  </td>
                ))}
              </tr>
            ))
          )}
        </tbody>
      </table>
    </div>
  )
}
