import { isNuiMessage } from './useNuiEvent';
import { useState, useEffect, useCallback } from 'react';
import { Routes, Route, useNavigate, Navigate } from 'react-router-dom';
import Dashboard from './pages/Dashboard';
import Players from './pages/Players';
import PlayerManagement from './pages/PlayerManagement';
import PlayerView from './pages/PlayerView';
import Logs from './pages/Logs';
import Bans from './pages/Bans';
import AdminManagement from './pages/AdminManagement';
import SelfOptions from './pages/SelfOptions';
import Console from './pages/Console';
import Reports from './pages/Reports';
import CustomPageHost from './pages/CustomPageHost';
import Sidebar from './components/layout/Sidebar';
import Topbar from './components/layout/Topbar';
import ToastNotification from './components/ui/ToastNotification';
import GameNotification from './components/ui/GameNotification';
import QuickMenu from './components/ui/QuickMenu';
import ScreenshotModal from './components/ui/ScreenshotModal';
import ReportChat, { ReportChatMessage } from './components/ui/ReportChat';
import ComserveHud from './components/ui/ComserveHud';
import { SearchProvider } from './contexts/SearchContext';
import { PlayersProvider } from './contexts/PlayersContext';
import { AdminProfile, CustomAdminPage, UITheme, isUITheme } from './types/ui';
import { applyTranslations, isTranslationMap } from './utils/localization';

const wait = (ms: number) => new Promise<void>((resolve) => setTimeout(resolve, ms));

const normalizeCustomPages = (raw: unknown): CustomAdminPage[] => {
  if (!Array.isArray(raw)) {
    return [];
  }

  const normalized = raw
    .map((entry): CustomAdminPage | null => {
      const page = entry as Record<string, unknown>;
      const id = typeof page.id === 'string' ? page.id.trim().toLowerCase() : '';
      if (!id) return null;

      const label = typeof page.label === 'string' && page.label.trim() !== '' ? page.label.trim() : id;
      const icon = typeof page.icon === 'string' && page.icon.trim() !== '' ? page.icon.trim() : 'fa-solid fa-puzzle-piece';
      const resource = typeof page.resource === 'string' ? page.resource.trim() : '';
      const url = typeof page.url === 'string' ? page.url.trim() : '';
      if (!url) return null;

      const route = typeof page.route === 'string' && page.route.trim() !== '' ? page.route.trim() : `/custom/${id}`;
      const order = Number.isFinite(Number(page.order)) ? Math.floor(Number(page.order)) : 1000;
      const permission = typeof page.permission === 'string' && page.permission.trim() !== '' ? page.permission.trim() : undefined;

      return {
        id,
        label,
        icon,
        route,
        url,
        order,
        permission,
        resource
      };
    })
    .filter((entry): entry is CustomAdminPage => entry !== null);

  const uniqueById = new Map<string, CustomAdminPage>();
  normalized.forEach((page) => {
    uniqueById.set(page.id, page);
  });

  return Array.from(uniqueById.values()).sort((a, b) => {
    if (a.order === b.order) {
      return a.label.localeCompare(b.label);
    }
    return a.order - b.order;
  });
};

function App() {
  const navigate = useNavigate();
  const [sidebarOpen, setSidebarOpen] = useState(true);
  const [sidebarMinimized, setSidebarMinimized] = useState(true);
  const [isVisible, setIsVisible] = useState(false);
  const [hasInitialized, setHasInitialized] = useState(false);
  const [theme, setTheme] = useState<UITheme>(() => {
    try {
      const stored = localStorage.getItem('ui-theme');
      return isUITheme(stored) ? stored : 'default';
    } catch {
      return 'default';
    }
  });
  const [localeCode, setLocaleCode] = useState('en');
  const [availableLocales, setAvailableLocales] = useState<string[]>(['en']);
  const [translations, setTranslations] = useState<Record<string, string>>({});
  const [adminProfile, setAdminProfile] = useState<AdminProfile | null>(null);
  const [customPages, setCustomPages] = useState<CustomAdminPage[]>([]);
  const [notification, setNotification] = useState<{
    isOpen: boolean;
    type: 'warning' | 'message';
    data: any;
  }>({
    isOpen: false,
    type: 'warning',
    data: {}
  });

  const [gameNotification, setGameNotification] = useState<{
    isOpen: boolean;
    type: 'success' | 'error' | 'info' | 'warning';
    message: string;
  }>({
    isOpen: false,
    type: 'info',
    message: ''
  });

  const [announcement, setAnnouncement] = useState<{
    isOpen: boolean;
    message: string;
  }>({
    isOpen: false,
    message: ''
  });

  const [quickMenuOpen, setQuickMenuOpen] = useState(false);
  const [coordsOverlay, setCoordsOverlay] = useState<{ enabled: boolean; x: number; y: number; z: number; h: number }>({ enabled: false, x: 0, y: 0, z: 0, h: 0 });
  const [selfModeContext, setSelfModeContext] = useState<{ enabled: boolean; modes: string[] }>({ enabled: false, modes: [] });
  const [screenshot, setScreenshot] = useState<{ isOpen: boolean; url: string | null }>({
    isOpen: false,
    url: null
  });
  const [reportChat, setReportChat] = useState<{
    isOpen: boolean;
    hasActiveReport: boolean;
    reporterName: string;
    messages: ReportChatMessage[];
  }>({
    isOpen: false,
    hasActiveReport: false,
    reporterName: '',
    messages: []
  });
  const [comserveHud, setComserveHud] = useState<{
    isOpen: boolean;
    remaining: number;
    total: number;
    reason: string;
    admin: string;
    assignedAt: number;
    applyClothing: boolean;
  }>({
    isOpen: false,
    remaining: 0,
    total: 0,
    reason: '',
    admin: '',
    assignedAt: 0,
    applyClothing: false
  });

  // Auto-close announcement after 10 seconds
  useEffect(() => {
    if (announcement.isOpen) {
      const timer = setTimeout(() => {
        setAnnouncement({ isOpen: false, message: '' });
      }, 10000); // 10 seconds

      return () => clearTimeout(timer);
    }
  }, [announcement.isOpen]);

  // Listen for NUI messages from FiveM
  useEffect(() => {
    // Function to handle messages from the game client
    const handleMessage = (event: MessageEvent) => {
      if (!isNuiMessage(event)) return;
      const data = event.data;
      
      const effectiveAction = data.action ?? data.type;
      
      const normalizeReportMessage = (raw: any): ReportChatMessage => ({
        id: raw?.id ?? `${Date.now()}-${Math.random()}`,
        sender: typeof raw?.sender === 'string' && raw.sender !== '' ? raw.sender : 'System',
        senderType: raw?.senderType === 'admin' || raw?.senderType === 'player' || raw?.senderType === 'system'
          ? raw.senderType
          : 'system',
        message: typeof raw?.message === 'string' ? raw.message : '',
        timestamp: typeof raw?.timestamp === 'number' ? raw.timestamp : Math.floor(Date.now() / 1000)
      });
      const normalizeComserveHud = (raw: any) => ({
        isOpen: !!raw?.active,
        remaining: Number.isFinite(Number(raw?.remaining)) ? Number(raw.remaining) : 0,
        total: Number.isFinite(Number(raw?.total)) ? Number(raw.total) : 0,
        reason: typeof raw?.reason === 'string' ? raw.reason : '',
        admin: typeof raw?.admin === 'string' ? raw.admin : '',
        assignedAt: Number.isFinite(Number(raw?.assignedAt)) ? Number(raw.assignedAt) : 0,
        applyClothing: raw?.applyClothing === true
      });

      const applyLocalePayload = (payload: any) => {
        if (typeof payload?.locale === 'string' && payload.locale.trim() !== '') {
          setLocaleCode(payload.locale.trim().toLowerCase());
        }

        if (Array.isArray(payload?.availableLocales)) {
          const nextLocales = payload.availableLocales
            .filter((entry: unknown): entry is string => typeof entry === 'string' && entry.trim() !== '')
            .map((entry: string) => entry.trim().toLowerCase())
            .filter((entry: string, index: number, all: string[]) => all.indexOf(entry) === index)
            .sort();

          if (nextLocales.length > 0) {
            setAvailableLocales(nextLocales);
          }
        }

        if (isTranslationMap(payload?.translations)) {
          setTranslations(payload.translations);
        }
      };

      if (effectiveAction === 'initialize' || effectiveAction === 'setLocale') {
        applyLocalePayload(data);
        if (effectiveAction === 'initialize' && data?.config && typeof data.config === 'object') {
          (window as any).__PELEG_ADMIN_CONFIG = data.config;
          window.dispatchEvent(new CustomEvent('pelegAdminConfig', { detail: data.config }));
        }
      }
      
      if (effectiveAction === 'setVisible') {
        const visible = !!(data.show ?? data.value);
        setIsVisible(visible);
      } else if (data.type === 'toggle') {
        setIsVisible(data.value);
      } else if (effectiveAction === 'show') {
        setIsVisible(true);
      } else if (effectiveAction === 'hide') {
        setIsVisible(false);
      } else if (data.action === 'openAdminPanel') {
        setQuickMenuOpen(false);
      } else if (data.action === 'openQuickMenu') {
        setIsVisible(false);
        setQuickMenuOpen(true);
      } else if (data.action === 'closeQuickMenu') {
        setQuickMenuOpen(false);
      } else if (data.action === 'openBigMenu') {
        setQuickMenuOpen(false);
      } else if (data.action === 'updateAdminList') {
        // Dispatch custom event for admin management page
        window.dispatchEvent(new CustomEvent('updateAdminList', { detail: data.admins }));
      } else if (data.action === 'updateAdminGroups') {
        // Dispatch custom event for admin management page
        window.dispatchEvent(new CustomEvent('updateAdminGroups', { detail: data.groups }));
      } else if (data.action === 'showWarning') {
        setNotification({
          isOpen: true,
          type: 'warning',
          data: data.warning
        });
      } else if (data.action === 'showMessage') {
        setNotification({
          isOpen: true,
          type: 'message',
          data: data.message
        });
      } else if (data.action === 'announcement') {
        setAnnouncement({
          isOpen: true,
          message: data.message
        });
      } else if (data.action === 'playReportSound') {
        const resourceNameFn = (window as any).GetParentResourceName;
        const soundUrl = typeof resourceNameFn === 'function'
          ? `https://cfx-nui-${resourceNameFn()}/report.mp3`
          : '/report.mp3';
        const reportAudio = new Audio(soundUrl);
        reportAudio.volume = 1.0;
        reportAudio.play().catch(() => {});
      } else if (data.action === 'notification') {
        setGameNotification({
          isOpen: true,
          type: data.type || 'info',
          message: data.message
        });
      } else if (data.action === 'copyToClipboard') {
        try {
          const text = typeof data.data === 'string' ? data.data : (typeof data.message === 'string' ? data.message : '');
          if (!text) return;
          
          if (text.startsWith('data:image/')) {
            setScreenshot({ isOpen: true, url: text });
            return;
          }
          
          const inFiveM = (window as any).GetParentResourceName || (window as any).invokeNative;
          if (!inFiveM && navigator && navigator.clipboard && navigator.clipboard.writeText) {
            navigator.clipboard.writeText(text).catch(() => {
              const ta = document.createElement('textarea');
              ta.value = text;
              ta.style.position = 'fixed';
              ta.style.left = '-9999px';
              document.body.appendChild(ta);
              ta.focus();
              ta.select();
              try { document.execCommand('copy'); } catch {}
              document.body.removeChild(ta);
            });
          } else {
            const ta = document.createElement('textarea');
            ta.value = text;
            ta.style.position = 'fixed';
            ta.style.left = '-9999px';
            document.body.appendChild(ta);
            ta.focus();
            ta.select();
            try { document.execCommand('copy'); } catch {}
            document.body.removeChild(ta);
          }
        } catch (err) {
          console.error('Clipboard copy failed:', err);
        }
      } else if (data.action === 'toggleCoordsOverlay') {
        setCoordsOverlay(prev => ({ ...prev, enabled: !!data.enabled }));
      } else if (data.action === 'updateCoordsOverlay') {
        const c = data.coords || {};
        setCoordsOverlay(prev => ({
          enabled: prev.enabled,
          x: typeof c.x === 'number' ? c.x : prev.x,
          y: typeof c.y === 'number' ? c.y : prev.y,
          z: typeof c.z === 'number' ? c.z : prev.z,
          h: typeof c.h === 'number' ? c.h : prev.h,
        }));
      } else if (data.action === 'selfModeContext') {
        const modes = Array.isArray(data.modes)
          ? data.modes.filter((entry: unknown): entry is string => typeof entry === 'string' && entry.trim() !== '')
          : [];
        setSelfModeContext({
          enabled: !!data.enabled && modes.length > 0,
          modes
        });
      } else if (data.action === 'setComserveHud') {
        setComserveHud(normalizeComserveHud(data.comserve || {}));
      } else if (data.action === 'closeComserveHud') {
        setComserveHud({
          isOpen: false,
          remaining: 0,
          total: 0,
          reason: '',
          admin: '',
          assignedAt: 0,
          applyClothing: false
        });
      } else if (data.action === 'openReportChat') {
        const report = data.report || {};
        setReportChat({
          isOpen: true,
          hasActiveReport: !!report.active,
          reporterName: typeof report.reporterName === 'string' ? report.reporterName : '',
          messages: Array.isArray(report.messages) ? report.messages.map(normalizeReportMessage) : []
        });
      } else if (data.action === 'reportChatState') {
        const report = data.report || {};
        setReportChat(prev => ({
          ...prev,
          isOpen: true,
          hasActiveReport: !!report.active,
          reporterName: typeof report.reporterName === 'string' ? report.reporterName : prev.reporterName,
          messages: Array.isArray(report.messages) ? report.messages.map(normalizeReportMessage) : prev.messages
        }));
      } else if (data.action === 'reportChatMessage') {
        const incoming = normalizeReportMessage(data.message || {});
        setReportChat(prev => ({
          ...prev,
          isOpen: true,
          messages: [...prev.messages, incoming]
        }));
      } else if (data.action === 'closeReportChat') {
        setReportChat(prev => ({ ...prev, isOpen: false }));
      } else if (data.action === 'setCustomPages') {
        setCustomPages(normalizeCustomPages(data.pages));
      }
    };

    // Add event listener for messages
    window.addEventListener('message', handleMessage);

    // For development in a browser (not inside FiveM): show the UI by default
    const isFiveM = typeof (window as any).GetParentResourceName === 'function';
    if (process.env.NODE_ENV === 'development' && !isFiveM) {
      setIsVisible(true);
    }

    // Cleanup
    return () => {
      window.removeEventListener('message', handleMessage);
    };
    }, []);

  useEffect(() => {
    const root = document.getElementById('root');
    if (!root || Object.keys(translations).length === 0) return;

    let applying = false;
    const applyLocaleToDom = () => {
      if (applying) return;
      applying = true;
      applyTranslations(root, translations);
      applying = false;
    };

    applyLocaleToDom();

    const observer = new MutationObserver(() => {
      if (!applying) {
        applyLocaleToDom();
      }
    });

    observer.observe(root, {
      subtree: true,
      childList: true,
      characterData: true,
      attributes: true,
      attributeFilter: ['placeholder', 'title', 'aria-label', 'alt', 'value']
    });

    return () => observer.disconnect();
  }, [translations, localeCode, isVisible, quickMenuOpen, reportChat.isOpen, announcement.isOpen]);

  const handleLocaleChange = useCallback(async (nextLocaleCode: string) => {
    const locale = nextLocaleCode.trim().toLowerCase();
    if (!locale) return;
    if (locale === localeCode) return;

    const previousLocale = localeCode;
    setLocaleCode(locale);

    try {
      const response = await fetch('https://peleg-admin/setLocale', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify({ locale })
      });
      const payload = await response.json();

      if (payload?.status !== 'ok') {
        setLocaleCode(previousLocale);
        setGameNotification({
          isOpen: true,
          type: 'error',
          message: payload?.message || 'Failed to set language'
        });
        return;
      }

      if (typeof payload?.locale === 'string' && payload.locale.trim() !== '') {
        setLocaleCode(payload.locale.trim().toLowerCase());
      }

      if (Array.isArray(payload?.availableLocales)) {
        const nextLocales = payload.availableLocales
          .filter((entry: unknown): entry is string => typeof entry === 'string' && entry.trim() !== '')
          .map((entry: string) => entry.trim().toLowerCase())
          .filter((entry: string, index: number, all: string[]) => all.indexOf(entry) === index)
          .sort();
        if (nextLocales.length > 0) {
          setAvailableLocales(nextLocales);
        }
      }

      if (isTranslationMap(payload?.translations)) {
        setTranslations(payload.translations);
      }
    } catch {
      setLocaleCode(previousLocale);
      setGameNotification({
        isOpen: true,
        type: 'error',
        message: 'Failed to set language'
      });
    }
  }, [localeCode]);

  // Navigate to dashboard on initial UI load
  useEffect(() => {
    if (isVisible && !hasInitialized) {
      navigate('/');
      setHasInitialized(true);
    }
  }, [isVisible, hasInitialized, navigate]);

  useEffect(() => {
    try {
      localStorage.setItem('ui-theme', theme);
    } catch {}
  }, [theme]);

  const fetchCurrentAdminProfile = useCallback(async (retryCount = 2) => {
    for (let attempt = 0; attempt <= retryCount; attempt += 1) {
      try {
        const response = await fetch('https://peleg-admin/getCurrentAdminProfile', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json; charset=UTF-8' },
          body: JSON.stringify({})
        });
        const payload = await response.json();

        if (payload?.status === 'ok' && payload.profile) {
          setAdminProfile(payload.profile);
          return true;
        }
      } catch {}

      if (attempt < retryCount) {
        await wait(350);
      }
    }

    setAdminProfile((prev) => prev ?? {
      identifier: '',
      displayName: 'Admin'
    });
    return false;
  }, []);

  const fetchCustomPages = useCallback(async () => {
    try {
      const response = await fetch('https://peleg-admin/getCustomPages', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify({})
      });
      const payload = await response.json();

      if (payload?.status === 'ok') {
        setCustomPages(normalizeCustomPages(payload.pages));
        return true;
      }
    } catch {}

    setCustomPages([]);
    return false;
  }, []);

  useEffect(() => {
    if (!isVisible) return;

    fetchCurrentAdminProfile();
    const intervalId = window.setInterval(() => {
      fetchCurrentAdminProfile(0);
    }, 30000);

    return () => window.clearInterval(intervalId);
  }, [isVisible, fetchCurrentAdminProfile]);

  useEffect(() => {
    if (!isVisible) return;
    fetchCustomPages();
  }, [isVisible, fetchCustomPages]);

  // Cross-route: open player from Logs → navigate to /players and prefill search with license/identifier
  useEffect(() => {
    const handler = (event: CustomEvent) => {
      const detail = event.detail || {};
      // avoid loops if already forwarded
      if (detail.forwarded) return;
      try {
        // Prefer license; else fall back to any identifier string
        let query = '';
        if (Array.isArray(detail.identifiers)) {
          const lic = detail.identifiers.find((id: string) => typeof id === 'string' && id.startsWith('license:'));
          query = lic || (detail.identifiers.find((id: string) => typeof id === 'string') || '');
        }
        sessionStorage.setItem('pendingPlayerSearch', query);
      } catch {}
      navigate('/players');
      setTimeout(() => {
        window.dispatchEvent(new CustomEvent('prefillPlayersSearchFromLogs', { detail: { forwarded: true } }));
      }, 100);
    };
    // @ts-ignore
    window.addEventListener('openPlayerManagementFromLogs', handler as any);
    return () => {
      // @ts-ignore
      window.removeEventListener('openPlayerManagementFromLogs', handler as any);
    };
  }, [navigate]);

  // Close NUI on escape key and handle quick menu
  useEffect(() => {
    const handleKeyDown = (event: KeyboardEvent) => {
      if (event.key === 'Escape' && reportChat.isOpen) {
        event.preventDefault();
        setReportChat(prev => ({ ...prev, isOpen: false }));
        fetch('https://peleg-admin/reportChatClose', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({}),
        });
        return;
      }

      // Quick menu toggle (F1 key)
      if (event.key === 'F1' && isVisible) {
        event.preventDefault();
        setQuickMenuOpen(prev => !prev);
        return;
      }

      if (event.key === 'Escape' && isVisible) {
        // Close quick menu if open
        if (quickMenuOpen) {
          setQuickMenuOpen(false);
          // Notify Lua that quick menu closed
          fetch('https://peleg-admin/closeQuickMenu', {
            method: 'POST',
            headers: {
              'Content-Type': 'application/json',
            },
            body: JSON.stringify({}),
          });
          return;
        }

        // Check if any modals are currently open by looking for modal elements
        const modalElements = document.querySelectorAll('[data-modal="true"]');
        const hasOpenModals = Array.from(modalElements).some(modal => {
          const isOpen = modal.getAttribute('data-open') === 'true';
          return isOpen;
        });
        
        // Only close the NUI if no modals are open
        if (!hasOpenModals) {
          setIsVisible(false);
          // Send message to Lua
          fetch('https://peleg-admin/close', {
            method: 'POST',
            headers: {
              'Content-Type': 'application/json',
            },
            body: JSON.stringify({}),
          });
          // Make sure all UI elements are removed from DOM when closed
          document.body.style.display = 'block';
          document.body.style.backgroundColor = 'transparent';
        }
      }
    };

    // When UI opens, reset any lingering styles
    if (isVisible) {
      document.body.style.display = 'block';
      document.body.style.backgroundColor = 'transparent';
    }

    window.addEventListener('keydown', handleKeyDown);
    return () => {
      window.removeEventListener('keydown', handleKeyDown);
    };
  }, [isVisible, quickMenuOpen, reportChat.isOpen]);

  // Stop spectating only when the entire UI closes
  useEffect(() => {
    if (!isVisible) {
      fetch('https://peleg-admin/stopSpectate', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({})
      }).catch(() => {
        // Ignore errors as this is cleanup
      });
    }
  }, [isVisible]);

  // Stop spectating when navigating away from player view
  useEffect(() => {
    const handleBeforeUnload = () => {
      fetch('https://peleg-admin/stopSpectate', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({})
      }).catch(() => {
        // Ignore errors as this is cleanup
      });
    };

    window.addEventListener('beforeunload', handleBeforeUnload);
    return () => window.removeEventListener('beforeunload', handleBeforeUnload);
  }, []);
  
  // If the panel is hidden, don't render the main UI but keep notifications
  if (!isVisible) {
    // Make sure the overlay is removed when UI is hidden
    document.body.classList.remove('modal-open');
    document.body.style.backgroundColor = 'transparent';
  } else {
    // Add class to body when UI is shown
    document.body.classList.add('modal-open');
  }

  return (
    <div className={`theme-global theme-${theme}`} data-locale={localeCode}>
      <SearchProvider>
        <PlayersProvider>
        {/* Main Admin Panel - Only show when visible */}
        {isVisible && (
        <div className="fixed inset-0 z-50 bg-black/70 flex items-center justify-center">
          <div className={`theme-shell theme-scope theme-${theme} w-[88vw] max-w-[1400px] h-[82vh] max-h-[860px] bg-[#14161c] rounded-lg shadow-2xl overflow-hidden border border-[#252830]`}>
            <div className="flex h-full">
              {/* Sidebar */}
              <Sidebar 
                sidebarOpen={sidebarOpen} 
                setSidebarOpen={setSidebarOpen}
                sidebarMinimized={sidebarMinimized}
                setSidebarMinimized={setSidebarMinimized}
                customPages={customPages}
              />
              
              {/* Main content */}
              <div className="flex-1 flex flex-col h-full overflow-hidden">
                <Topbar 
                  setSidebarOpen={setSidebarOpen} 
                  theme={theme} 
                  onThemeChange={setTheme}
                  adminProfile={adminProfile}
                  localeCode={localeCode}
                  availableLocales={availableLocales}
                  onLocaleChange={handleLocaleChange}
                />
                
                <main className="flex-1 overflow-auto bg-[#16181e] px-6 py-4">
                  <Routes>
                    <Route path="/" element={<Dashboard adminProfile={adminProfile} />} />
                    <Route path="/players" element={<Players />} />
                    <Route path="/players/:playerId" element={<PlayerManagement />} />
                    <Route path="/player-view" element={<PlayerView />} />
                    <Route path="/reports" element={<Reports />} />
                    <Route path="/logs" element={<Logs />} />
                    <Route path="/bans" element={<Bans />} />
                    <Route path="/admin-management" element={<AdminManagement />} />
                    <Route path="/selfoptions" element={<SelfOptions adminProfile={adminProfile} />} />
                    <Route path="/console" element={<Console />} />
                    <Route path="/custom/:pageId" element={<CustomPageHost pages={customPages} />} />
                    <Route path="*" element={<Navigate to="/" replace />} />
                  </Routes>
                </main>
                

              </div>
            </div>
          </div>
        </div>
      )}

      {/* Toast Notification - Always render */}
      <ToastNotification
        isOpen={notification.isOpen}
        onClose={() => setNotification(prev => ({ ...prev, isOpen: false }))}
        type={notification.type}
        data={notification.data}
      />

      {/* Game Notification - Always render, independent of admin panel */}
      <GameNotification
        isOpen={gameNotification.isOpen}
        onClose={() => setGameNotification(prev => ({ ...prev, isOpen: false }))}
        type={gameNotification.type}
        message={gameNotification.message}
      />

      {/* Coords Overlay - Top Center */}
      {coordsOverlay.enabled && (
        <div className="fixed top-2 left-1/2 -translate-x-1/2 z-[70]">
          <div className={`theme-${theme} theme-overlay px-3 py-1.5 rounded-md border text-xs tracking-wide shadow`}>
            <span className="text-blue-400">X</span>: {coordsOverlay.x.toFixed(2)}
            <span className="mx-2 opacity-40">|</span>
            <span className="text-green-400">Y</span>: {coordsOverlay.y.toFixed(2)}
            <span className="mx-2 opacity-40">|</span>
            <span className="text-yellow-400">Z</span>: {coordsOverlay.z.toFixed(2)}
            <span className="mx-2 opacity-40">|</span>
            <span className="text-purple-400">H</span>: {coordsOverlay.h.toFixed(2)}
          </div>
        </div>
      )}

      {/* Self Mode Context - Right Center Dashboard Style */}
      {selfModeContext.enabled && (
        <div className="fixed right-5 top-1/2 -translate-y-1/2 z-[70] pointer-events-none">
          <div className="w-64 rounded-lg bg-[#1e2128] border border-[#2f333d] shadow-2xl overflow-hidden">
            {/* Header */}
            <div className="px-4 py-3 bg-[#252a32] border-b border-[#2f333d] flex items-center justify-between">
              <div className="flex items-center gap-2">
                <div className="w-2 h-2 rounded-full bg-emerald-400 animate-pulse"></div>
                <span className="text-[12px] font-medium text-white">Active Self Modes</span>
              </div>
              <i className="fa-solid fa-bolt text-emerald-400 text-xs"></i>
            </div>
            
            {/* Mode List */}
            <div className="p-3 space-y-2">
              {selfModeContext.modes.map((mode, index) => (
                <div 
                  key={mode} 
                  className="flex items-center gap-3 p-2.5 rounded bg-[#252a32] border border-[#2f333d]"
                  style={{ animationDelay: `${index * 50}ms` }}
                >
                  <div className="w-8 h-8 rounded bg-emerald-500/20 flex items-center justify-center shrink-0">
                    <i className="fa-solid fa-check text-emerald-400 text-xs"></i>
                  </div>
                  <div className="flex-1 min-w-0">
                    <span className="text-[13px] text-white font-medium truncate block">{mode}</span>
                  </div>
                  <div className="w-1.5 h-1.5 rounded-full bg-emerald-400"></div>
                </div>
              ))}
            </div>
            
            {/* Footer */}
            <div className="px-4 py-2.5 bg-[#16181e] border-t border-[#2f333d]">
              <div className="flex items-center justify-center gap-2 text-[11px] text-[#6b7280]">
                <i className="fa-solid fa-keyboard text-[10px]"></i>
                <span>Press <span className="text-white font-semibold px-1 py-0.5 bg-[#2f333d] rounded text-[10px]">E</span> to disable all</span>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* Server Announcement Banner - Always render */}
      {announcement.isOpen && (
        <div className="fixed top-0 left-0 right-0 z-[60] pointer-events-none">
          <div className="bg-black/90 backdrop-blur-md border-b border-white/10 animate-slideDown">
            <div className="max-w-4xl mx-auto px-6 py-3">
              <div className="flex items-center justify-center space-x-4">
                <div className="flex items-center space-x-3 bg-white/10 rounded-full px-4 py-2">
                  <i className="fa-solid fa-bullhorn text-white/80 text-sm"></i>
                  <span className="text-white/80 text-sm font-medium">ANNOUNCEMENT</span>
                </div>
                <div className="text-white text-base font-medium">
                  {announcement.message}
                </div>
              </div>
            </div>
          </div>
        </div>
      )}

      <ComserveHud
        isOpen={comserveHud.isOpen}
        remaining={comserveHud.remaining}
        total={comserveHud.total}
        reason={comserveHud.reason}
        admin={comserveHud.admin}
        assignedAt={comserveHud.assignedAt}
        applyClothing={comserveHud.applyClothing}
        theme={theme}
      />

      {/* Report Chat - /report flow */}
      <ReportChat
        isOpen={reportChat.isOpen}
        hasActiveReport={reportChat.hasActiveReport}
        reporterName={reportChat.reporterName}
        messages={reportChat.messages}
        onSend={(message) => {
          fetch('https://peleg-admin/reportChatSend', {
            method: 'POST',
            headers: {
              'Content-Type': 'application/json',
            },
            body: JSON.stringify({ message }),
          });
        }}
        onClose={() => {
          setReportChat(prev => ({ ...prev, isOpen: false }));
          fetch('https://peleg-admin/reportChatClose', {
            method: 'POST',
            headers: {
              'Content-Type': 'application/json',
            },
            body: JSON.stringify({}),
          });
        }}
      />

      {/* Quick Menu - Always render when open */}
      <QuickMenu 
        isVisible={quickMenuOpen} 
        onClose={() => {
          setQuickMenuOpen(false);
          // Notify Lua that quick menu closed
          fetch('https://peleg-admin/closeQuickMenu', {
            method: 'POST',
            headers: {
              'Content-Type': 'application/json',
            },
            body: JSON.stringify({}),
          });
        }}
        theme={theme}
      />

      {/* Screenshot Modal */}
      <ScreenshotModal
        isOpen={screenshot.isOpen}
        onClose={() => setScreenshot({ isOpen: false, url: null })}
        screenshotUrl={screenshot.url}
        theme={theme}
      />
        </PlayersProvider>
      </SearchProvider>
    </div>
  );
}

export default App; 
