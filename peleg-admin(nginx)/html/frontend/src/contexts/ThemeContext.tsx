import { createContext, useContext, useEffect, useState, ReactNode } from 'react'
import { apiGet, apiPut } from '../api/http'

type Theme = 'secureserve' | 'default'

type ThemeContextType = {
  theme: Theme
  setTheme: (theme: Theme) => Promise<void>
  isLoading: boolean
}

const ThemeContext = createContext<ThemeContextType | undefined>(undefined)

export function ThemeProvider({ children }: { children: ReactNode }) {
  const [theme, setThemeState] = useState<Theme>('secureserve')
  const [isLoading, setIsLoading] = useState(true)

  useEffect(() => {
    const loadTheme = async () => {
      try {
        const stored = localStorage.getItem('theme') as Theme | null
        if (stored && (stored === 'secureserve' || stored === 'default')) {
          setThemeState(stored)
          applyTheme(stored)
        } else {
          try {
            const res = await apiGet<{ ok: boolean; theme?: Theme }>('v1/settings/theme').catch(() => null)
            if (res?.ok && res.theme && (res.theme === 'secureserve' || res.theme === 'default')) {
              setThemeState(res.theme)
              applyTheme(res.theme)
              localStorage.setItem('theme', res.theme)
            } else {
              setThemeState('secureserve')
              applyTheme('secureserve')
            }
          } catch {
            setThemeState('secureserve')
            applyTheme('secureserve')
          }
        }
      } catch {
        setThemeState('secureserve')
        applyTheme('secureserve')
      } finally {
        setIsLoading(false)
      }
    }
    loadTheme()
  }, [])

  const applyTheme = (newTheme: Theme) => {
    document.documentElement.setAttribute('data-theme', newTheme)
  }

  const setTheme = async (newTheme: Theme) => {
    setThemeState(newTheme)
    applyTheme(newTheme)
    localStorage.setItem('theme', newTheme)
    
    try {
      await apiPut('v1/settings/theme', { theme: newTheme })
    } catch (e) {
      console.error('Failed to save theme to backend:', e)
    }
  }

  return (
    <ThemeContext.Provider value={{ theme, setTheme, isLoading }}>
      {children}
    </ThemeContext.Provider>
  )
}

export function useTheme() {
  const context = useContext(ThemeContext)
  if (context === undefined) {
    throw new Error('useTheme must be used within a ThemeProvider')
  }
  return context
}
