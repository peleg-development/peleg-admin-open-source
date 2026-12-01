import { getApiBase } from './runtime'

export type ApiError = {
  ok: false
  error: string
  message?: string
}

let csrfToken: string | null = null

async function getCsrfToken(): Promise<string> {
  if (csrfToken) {
    return csrfToken
  }
  const url = `${getApiBase()}/v1/csrf`
  const res = await fetch(url, {
    method: 'GET',
    credentials: 'same-origin',
    headers: {
      Accept: 'application/json',
    },
  })
  const data = (await res.json()) as { csrf?: string }
  csrfToken = typeof data.csrf === 'string' ? data.csrf : ''
  return csrfToken
}

type Method = 'GET' | 'POST' | 'PUT' | 'DELETE'

async function request<T>(method: Method, path: string, body?: unknown, retryCsrf = true): Promise<T> {
  const url = `${getApiBase()}/${path.replace(/^[/]+/, '')}`
  const headers: Record<string, string> = { Accept: 'application/json' }
  if (method !== 'GET') {
    headers['X-CSRF-Token'] = await getCsrfToken()
  }
  if (body !== undefined) {
    headers['Content-Type'] = 'application/json'
  }

  const response = await fetch(url, {
    method,
    credentials: 'same-origin',
    headers,
    body: body === undefined ? undefined : JSON.stringify(body),
  })
  if (response.status === 419 && method !== 'GET' && retryCsrf) {
    csrfToken = null
    return request<T>(method, path, body, false)
  }

  const text = await response.text()
  const data = text && response.headers.get('content-type')?.includes('application/json')
    ? JSON.parse(text) as T | ApiError
    : null
  if (!response.ok) {
    const error = data as ApiError | null
    throw new Error(error?.error ?? 'http_error')
  }
  return data as T
}

export function apiGet<T>(path: string): Promise<T> {
  return request<T>('GET', path)
}

export function apiPost<T>(path: string, body: unknown): Promise<T> {
  return request<T>('POST', path, body)
}

export function apiPut<T>(path: string, body: unknown): Promise<T> {
  return request<T>('PUT', path, body)
}

export function apiDelete<T>(path: string, body?: unknown): Promise<T> {
  return request<T>('DELETE', path, body)
}
