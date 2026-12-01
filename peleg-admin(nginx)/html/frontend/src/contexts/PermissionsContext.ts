import { createContext, useContext } from 'react'

export const PermissionsContext = createContext<Record<string, boolean>>({})

export function hasPermission(grants: Record<string, boolean>, permission: string): boolean {
  if (grants['*'] === true || grants[permission] === true) return true
  const parts = permission.split('.')
  while (parts.length > 1) {
    parts.pop()
    if (grants[parts.join('.') + '.*'] === true) return true
  }
  return false
}

export function usePermission(permission: string): boolean {
  return hasPermission(useContext(PermissionsContext), permission)
}
