import { useEffect, useRef } from 'react';

export function isNuiMessage(event: MessageEvent): boolean {
  // FiveM dispatches native NUI messages locally without a source window.
  return event.source === null || (event.source === window && event.origin === window.location.origin);
}

/**
 * Listens for a specific NUI message action and invokes the callback.
 * Uses a ref-stable handler so the listener is registered only once per
 * event name, avoiding handler thrashing on every React render.
 *
 * @param event - The NUI action name to listen for
 * @param callback - Invoked with the message payload (excluding `action`)
 */
export const useNuiEvent = <T = any>(event: string, callback: (data: T) => void) => {
  const callbackRef = useRef(callback);
  callbackRef.current = callback;

  useEffect(() => {
    if (typeof window.addEventListener !== 'function') return;

    const handler = (e: MessageEvent) => {
      if (!isNuiMessage(e) || !e.data) return;

      try {
        const { action, ...data } = e.data;

        if (action === event) {
          const safeData = { ...data } as T;
          callbackRef.current(safeData);
        }
      } catch (error) {
        console.error(`Error handling NUI event "${event}":`, error);
      }
    };

    window.addEventListener('message', handler);
    return () => window.removeEventListener('message', handler);
  }, [event]);
};

/**
 * Helper function to make NUI fetch requests to the Lua callbacks
 * 
 * @param eventName The name of the callback event
 * @param data The data to send with the request
 * @returns Promise with the response data
 */
export const fetchNui = async <T = any>(eventName: string, data: any = {}): Promise<T> => {
  try {
    const resourceName = 'peleg-admin'; // Change this if your resource name is different
    const resp = await fetch(`https://${resourceName}/${eventName}`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
      },
      body: JSON.stringify(data),
    });

    const responseData = await resp.json();
    return responseData as T;
  } catch (error) {
    console.error(`Error fetching NUI event "${eventName}":`, error);
    throw error;
  }
};

export default useNuiEvent; 