export function getApiBase(): string {
  const base = window.__PELEG__?.apiBase
  if (typeof base === 'string' && base.length > 0) {
    return base.replace(/\/+$/, '')
  }
  if (window.location.pathname.includes('/public/')) {
    return '../api'
  }
  return 'api'
}


