import { ReactNode } from 'react'
import { Header } from './Header'
import { Sidebar } from './Sidebar'

type LayoutProps = {
  children: ReactNode
  isAuthed: boolean
  onLogout?: () => void
  breadcrumbs?: { label: string; path?: string }[]
  title?: string
  subtitle?: string
  headerActions?: ReactNode
}

export function Layout({ children, isAuthed, onLogout, breadcrumbs, title, subtitle, headerActions }: LayoutProps) {
  return (
    <div className="min-h-screen bg-bg">
      <Sidebar isAuthed={isAuthed} onLogout={onLogout} />
      <div className="ml-[240px]">
        <Header breadcrumbs={breadcrumbs} title={title} subtitle={subtitle} actions={headerActions} />
        <main className="p-6">{children}</main>
      </div>
    </div>
  )
}
