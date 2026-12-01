export type PelegRuntime = {
  basePath?: string
  apiBase?: string
}

declare global {
  interface Window {
    __PELEG__?: PelegRuntime
  }
}


