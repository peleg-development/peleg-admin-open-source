import { useState, useEffect, useCallback } from 'react';
import { useNavigate } from 'react-router-dom';
import { Line } from 'react-chartjs-2';
import { Chart as ChartJS, CategoryScale, LinearScale, PointElement, LineElement, Title, Tooltip, Legend, Filler } from 'chart.js';
import { AdminProfile } from '../types/ui';
import { useNuiEvent } from '../useNuiEvent';

ChartJS.register(CategoryScale, LinearScale, PointElement, LineElement, Title, Tooltip, Legend, Filler);

interface ModalProps {
  isOpen: boolean;
  onClose: () => void;
  title: string;
  children: React.ReactNode;
  footer?: React.ReactNode;
}

const Modal = ({ isOpen, onClose, title, children, footer }: ModalProps) => {
  if (!isOpen) return null;
  return (
    <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/80" data-modal="true" data-open="true">
      <div className="w-full max-w-sm rounded bg-[#1e2128] border border-[#2f333d]">
        <div className="flex items-center justify-between px-4 py-3 border-b border-[#2f333d]">
          <span className="text-[14px] text-white">{title}</span>
          <button onClick={onClose} className="w-7 h-7 rounded flex items-center justify-center text-[#6b7280] hover:text-white hover:bg-[#2a2e36] transition-colors">
            <i className="fa-solid fa-times text-xs" />
          </button>
        </div>
        <div className="p-4">{children}</div>
        {footer && <div className="flex justify-end gap-2 px-4 py-3 border-t border-[#2f333d]">{footer}</div>}
      </div>
    </div>
  );
};

const chartData = {
  labels: ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'],
  datasets: [
    {
      label: 'CPU',
      data: [25, 35, 45, 38, 52, 42, 48],
      borderColor: '#ffffff',
      backgroundColor: 'rgba(255, 255, 255, 0.1)',
      tension: 0.4,
      fill: true,
      borderWidth: 2,
      pointRadius: 0,
      pointHoverRadius: 4,
    },
    {
      label: 'Memory',
      data: [18, 28, 35, 32, 40, 35, 38],
      borderColor: '#14b8a6',
      backgroundColor: 'rgba(20, 184, 166, 0.1)',
      tension: 0.4,
      fill: true,
      borderWidth: 2,
      pointRadius: 0,
      pointHoverRadius: 4,
    },
  ]
};

const chartOptions = {
  responsive: true,
  maintainAspectRatio: false,
  plugins: { 
    legend: { 
      display: true,
      position: 'top' as const,
      align: 'end' as const,
      labels: {
        usePointStyle: true,
        pointStyle: 'circle',
        padding: 20,
        color: '#6b7280',
        font: { size: 11 }
      }
    },
    tooltip: {
      backgroundColor: '#23262e',
      borderColor: '#2f333d',
      borderWidth: 1,
      padding: 12,
      titleColor: '#fff',
      bodyColor: '#9ca3af',
      cornerRadius: 0,
      displayColors: true,
    }
  },
  scales: {
    x: { 
      grid: { display: false }, 
      ticks: { color: '#6b7280', font: { size: 11 } } 
    },
    y: { 
      grid: { color: '#2f333d', drawBorder: false }, 
      ticks: { color: '#6b7280', font: { size: 11 } } 
    }
  },
  interaction: {
    intersect: false,
    mode: 'index' as const,
  },
};

interface DashboardProps {
  adminProfile?: AdminProfile | null;
}

interface DashboardStats {
  players: number;
  maxPlayers: number;
  uptime: string;
  bans: number;
  resources: number;
  serverName: string;
}

interface DashboardServerInfoPayload {
  players?: number;
  maxPlayers?: number;
  uptime?: string;
  activeBans?: number;
  resourceCount?: number;
  serverName?: string;
}

/** @internal payload shape reference for updateDashboardData events */
type _DashboardDataPayload = { serverInfo?: DashboardServerInfoPayload; recentActivity?: any[] };
const _ddp = (null as unknown) as _DashboardDataPayload; void _ddp;

const defaultStats: DashboardStats = {
  players: 0,
  maxPlayers: 32,
  uptime: '0h',
  bans: 0,
  resources: 0,
  serverName: 'Server'
};

const Dashboard = ({ adminProfile }: DashboardProps) => {
  const navigate = useNavigate();
  const [stats, setStats] = useState<DashboardStats>(defaultStats);
  const [activities, setActivities] = useState<any[]>([]);
  const [modals, setModals] = useState({ clearArea: false, weather: false, vehicle: false, restart: false, announce: false });
  const [formData, setFormData] = useState({ clearAreaSize: '50', weather: 'CLEAR', vehicle: '', announce: '' });
  const clearAreaOptions = [
    { value: '50', label: '50m' },
    { value: '100', label: '100m' },
    { value: '200', label: '200m' },
    { value: '500', label: '500m' },
    { value: 'all', label: 'All Map' }
  ];

  const applyServerInfo = useCallback((si?: DashboardServerInfoPayload | null) => {
    if (!si || typeof si !== 'object') return;
    setStats((prev) => ({
      players: typeof si.players === 'number' ? si.players : prev.players,
      maxPlayers: typeof si.maxPlayers === 'number' ? si.maxPlayers : prev.maxPlayers,
      uptime: typeof si.uptime === 'string' && si.uptime.trim() !== '' ? si.uptime : prev.uptime,
      bans: typeof si.activeBans === 'number' ? si.activeBans : prev.bans,
      resources: typeof si.resourceCount === 'number' ? si.resourceCount : prev.resources,
      serverName: typeof si.serverName === 'string' && si.serverName.trim() !== '' ? si.serverName : prev.serverName
    }));
  }, []);

  useNuiEvent<any>('updateDashboardData', (data) => {
    if (data?.dashboardData?.serverInfo) {
      applyServerInfo(data.dashboardData.serverInfo);
    }
    if (Array.isArray(data?.dashboardData?.recentActivity)) {
      setActivities(data.dashboardData.recentActivity);
    }
  });

  useNuiEvent<any>('updateServerInfo', (data) => {
    if (data?.serverInfo) {
      applyServerInfo(data.serverInfo);
    }
  });

  useEffect(() => {
    if (typeof (window as any).invokeNative !== 'function') return;

    const triggerRefresh = () => {
      fetch('https://peleg-admin/refreshDashboardData', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify({})
      }).catch(() => {});
    };

    triggerRefresh();
    const interval = window.setInterval(triggerRefresh, 10000);
    return () => window.clearInterval(interval);
  }, []);

  const fetchNui = (endpoint: string, data = {}) => fetch(`https://peleg-admin/${endpoint}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(data) }).catch(console.error);

  const quickActions = [
    { icon: 'fa-broom', label: 'Clear Area', desc: 'Remove entities', onClick: () => setModals(m => ({ ...m, clearArea: true })), color: 'bg-gray-200/20', iconColor: 'text-white' },
    { icon: 'fa-cloud-sun', label: 'Weather', desc: 'Change weather', onClick: () => setModals(m => ({ ...m, weather: true })), color: 'bg-sky-500/20', iconColor: 'text-sky-400' },
    { icon: 'fa-car', label: 'Vehicle', desc: 'Spawn vehicle', onClick: () => setModals(m => ({ ...m, vehicle: true })), color: 'bg-emerald-400/20', iconColor: 'text-emerald-300' },
    { icon: 'fa-shield-halved', label: 'Godmode', desc: 'Toggle godmode', onClick: () => fetchNui('toggleGodmode'), color: 'bg-amber-400/20', iconColor: 'text-amber-300' },
  ];

  const weatherOptions = ['CLEAR', 'EXTRASUNNY', 'CLOUDS', 'OVERCAST', 'RAIN', 'THUNDER'];
  
  const formatTime = (ts: number) => { 
    const diff = Date.now() - ts; 
    return diff < 60000 ? 'Just now' : diff < 3600000 ? `${Math.floor(diff/60000)}m ago` : `${Math.floor(diff/3600000)}h ago`; 
  };



  const safeUsername = (() => {
    const raw = (adminProfile?.username || '').trim();
    if (!raw) return '';
    return /^(license|steam|discord|xbl|live|fivem|ip):/i.test(raw) ? '' : raw;
  })();

  const adminName = adminProfile?.discordUsername || adminProfile?.displayName || safeUsername || 'Admin';

  return (
    <div className="h-full flex flex-col p-5 gap-5 overflow-y-auto custom-scrollbar">
      {/* Header */}
      <div className="flex items-center justify-between shrink-0">
        <div>
          <h1 className="text-2xl font-bold text-white">{adminName}</h1>
        </div>
        <div className="flex items-center gap-3">
          <button onClick={() => setModals(m => ({ ...m, restart: true }))} className="px-4 py-2 rounded border border-[#3a4049] bg-[#252a32] text-[#9ca3af] hover:text-white hover:bg-[#2f333d] transition-all text-sm font-medium">
            <i className="fa-solid fa-rotate-right mr-2" />Restart
          </button>
          <button onClick={() => setModals(m => ({ ...m, announce: true }))} className="px-4 py-2 rounded bg-white hover:bg-gray-200 text-black transition-all text-sm font-medium">
            <i className="fa-solid fa-bullhorn mr-2" />Announce
          </button>
        </div>
      </div>

      {/* Stats Cards */}
      <div className="grid grid-cols-4 gap-4 shrink-0" data-no-translate>
        <div className="p-4 rounded-lg bg-[#1e2128] border border-[#2f333d]">
          <div className="flex items-center justify-between mb-3">
            <span className="text-[13px] text-[#6b7280]">Online Players</span>
            <i className="fa-solid fa-users text-[#6b7280]" />
          </div>
          <div className="text-2xl font-semibold text-white" data-no-translate>{stats.players} <span className="text-[#6b7280] font-normal">/ {stats.maxPlayers}</span></div>
        </div>

        <div className="p-4 rounded-lg bg-[#1e2128] border border-[#2f333d]">
          <div className="flex items-center justify-between mb-3">
            <span className="text-[13px] text-[#6b7280]">Uptime</span>
            <i className="fa-solid fa-clock text-[#6b7280]" />
          </div>
          <div className="text-2xl font-semibold text-white" data-no-translate>{stats.uptime}</div>
        </div>

        <div className="p-4 rounded-lg bg-[#1e2128] border border-[#2f333d]">
          <div className="flex items-center justify-between mb-3">
            <span className="text-[13px] text-[#6b7280]">Active Bans</span>
            <i className="fa-solid fa-ban text-[#6b7280]" />
          </div>
          <div className="text-2xl font-semibold text-white" data-no-translate>{stats.bans}</div>
        </div>

        <div className="p-4 rounded-lg bg-[#1e2128] border border-[#2f333d]">
          <div className="flex items-center justify-between mb-3">
            <span className="text-[13px] text-[#6b7280]">Resources</span>
            <i className="fa-solid fa-server text-[#6b7280]" />
          </div>
          <div className="text-2xl font-semibold text-white" data-no-translate>{stats.resources}</div>
        </div>
      </div>

      {/* Main Content Grid */}
      <div className="grid grid-cols-3 gap-4 min-h-0 flex-1">
        {/* Performance Chart */}
        <div className="col-span-2 rounded-lg bg-[#1e2128] border border-[#2f333d] p-4 flex flex-col min-h-0">
          <div className="flex items-center justify-between mb-4 shrink-0">
            <h3 className="text-[14px] text-[#6b7280]">Performance</h3>
            <div className="flex items-center gap-2">
              <span className="w-1.5 h-1.5 rounded-full bg-emerald-400 animate-pulse" />
              <span className="text-[12px] text-[#6b7280]">Live</span>
            </div>
          </div>
          <div className="flex-1 min-h-0 relative">
            <Line data={chartData} options={chartOptions} />
          </div>
        </div>

        {/* Activity Feed */}
        <div className="rounded-lg bg-[#1e2128] border border-[#2f333d] p-4 flex flex-col min-h-0">
          <h3 className="text-[14px] text-[#6b7280] mb-3 shrink-0">Recent Activity</h3>
          <div className="flex-1 overflow-y-auto space-y-2 custom-scrollbar pr-1 min-h-0">
            {activities.length === 0 ? (
              <div className="flex flex-col items-center justify-center py-8 text-center">
                <i className="fa-solid fa-inbox text-gray-700 text-xl mb-2" />
                <p className="text-[12px] text-[#6b7280]">No recent activity</p>
              </div>
            ) : (
              activities.slice(0, 8).map((a, index) => {
                const iconConfig = {
                  Banned: { icon: 'fa-gavel', bg: 'bg-rose-500/10', color: 'text-rose-400' },
                  Kicked: { icon: 'fa-user-xmark', bg: 'bg-amber-500/10', color: 'text-amber-400' },
                  Warned: { icon: 'fa-triangle-exclamation', bg: 'bg-yellow-500/10', color: 'text-yellow-400' },
                  Teleported: { icon: 'fa-location-dot', bg: 'bg-sky-500/10', color: 'text-sky-400' },
                  default: { icon: 'fa-circle-info', bg: 'bg-gray-500/10', color: 'text-gray-400' }
                };
                const cfg = iconConfig[a.action as keyof typeof iconConfig] || iconConfig.default;
                return (
                  <div 
                    key={a.id || index} 
                    className="flex items-center gap-3 p-2.5 rounded bg-[#252a32] border border-[#2f333d] hover:border-[#3a4049] transition-colors"
                  >
                    <div className={`w-8 h-8 rounded flex items-center justify-center ${cfg.bg} ${cfg.color}`}>
                      <i className={`fa-solid ${cfg.icon} text-xs`} />
                    </div>
                    <div className="flex-1 min-w-0">
                      <p className="text-[13px] text-white truncate">{a.target}</p>
                      <p className="text-[11px] text-[#6b7280]">{a.action} • {formatTime(a.timestamp)}</p>
                    </div>
                  </div>
                );
              })
            )}
          </div>
        </div>
      </div>

      {/* Quick Actions */}
      <div className="rounded-lg bg-[#1e2128] border border-[#2f333d] p-4 shrink-0">
        <h3 className="text-[14px] text-[#6b7280] mb-3">Quick Actions</h3>
        <div className="grid grid-cols-5 gap-3">
          {quickActions.map(({ icon, label, onClick, iconColor }) => (
            <button 
              key={label} 
              onClick={onClick} 
              className="flex items-center gap-3 p-2.5 rounded bg-[#252a32] border border-[#2f333d] hover:bg-[#2a2e36] transition-colors text-left"
            >
              <i className={`fa-solid ${icon} ${iconColor}`} />
              <span className="text-[13px] text-white truncate">{label}</span>
            </button>
          ))}
          <button 
            onClick={() => navigate('/selfoptions')} 
            className="flex items-center gap-3 p-2.5 rounded bg-[#252a32] border border-[#2f333d] hover:bg-[#2a2e36] transition-colors text-left"
          >
            <i className="fa-solid fa-ellipsis text-[#9ca3af]" />
            <span className="text-[13px] text-white truncate">More</span>
          </button>
        </div>
      </div>

      {/* Modals */}
      <Modal isOpen={modals.clearArea} onClose={() => setModals(m => ({ ...m, clearArea: false }))} title="Clear Area"
        footer={
          <>
            <button onClick={() => setModals(m => ({ ...m, clearArea: false }))} className="px-3 py-1.5 text-[13px] rounded text-[#9ca3af] hover:text-white hover:bg-[#2a2e36] transition-colors">Cancel</button>
            <button onClick={() => { fetchNui('clearArea', { size: formData.clearAreaSize }); setModals(m => ({ ...m, clearArea: false })); }} className="px-3 py-1.5 text-[13px] rounded bg-white hover:bg-gray-200 text-black transition-colors">Clear Area</button>
          </>
        }>
        <p className="text-[13px] text-[#6b7280] mb-3">Select a local radius or clear the entire map.</p>
        <div className="grid grid-cols-5 gap-2">
          {clearAreaOptions.map(({ value, label }) => (
            <button 
              key={value} 
              onClick={() => setFormData(d => ({ ...d, clearAreaSize: value }))} 
              className={`py-2.5 rounded text-[13px] border transition-all ${formData.clearAreaSize === value ? 'border-[#3a4049] bg-[#2a2e36] text-white' : 'border-[#2f333d] text-[#9ca3af] hover:bg-[#2a2e36] hover:text-[#d1d5db]'}`}
            >
              {label}
            </button>
          ))}
        </div>
      </Modal>

      <Modal isOpen={modals.weather} onClose={() => setModals(m => ({ ...m, weather: false }))} title="Set Weather"
        footer={
          <>
            <button onClick={() => setModals(m => ({ ...m, weather: false }))} className="px-3 py-1.5 text-[13px] rounded text-[#9ca3af] hover:text-white hover:bg-[#2a2e36] transition-colors">Cancel</button>
            <button onClick={() => { fetchNui('setWeather', { weather: formData.weather }); setModals(m => ({ ...m, weather: false })); }} className="px-3 py-1.5 text-[13px] rounded bg-white hover:bg-gray-200 text-black transition-colors">Set Weather</button>
          </>
        }>
        <p className="text-[13px] text-[#6b7280] mb-3">Select weather condition for the server.</p>
        <div className="grid grid-cols-2 gap-2">
          {weatherOptions.map(w => (
            <button 
              key={w} 
              onClick={() => setFormData(d => ({ ...d, weather: w }))} 
              className={`py-2.5 px-3 rounded text-[13px] border text-left transition-all ${formData.weather === w ? 'border-[#3a4049] bg-[#2a2e36] text-white' : 'border-[#2f333d] text-[#9ca3af] hover:bg-[#2a2e36] hover:text-[#d1d5db]'}`}
            >
              {w}
            </button>
          ))}
        </div>
      </Modal>

      <Modal isOpen={modals.vehicle} onClose={() => setModals(m => ({ ...m, vehicle: false }))} title="Spawn Vehicle"
        footer={
          <>
            <button onClick={() => setModals(m => ({ ...m, vehicle: false }))} className="px-3 py-1.5 text-[13px] rounded text-[#9ca3af] hover:text-white hover:bg-[#2a2e36] transition-colors">Cancel</button>
            <button onClick={() => { fetchNui('spawnVehicle', { model: formData.vehicle }); setModals(m => ({ ...m, vehicle: false })); setFormData(d => ({ ...d, vehicle: '' })); }} className="px-3 py-1.5 text-[13px] rounded bg-white hover:bg-gray-200 text-black transition-colors">Spawn</button>
          </>
        }>
        <p className="text-[13px] text-[#6b7280] mb-3">Enter the vehicle model name to spawn.</p>
        <input 
          type="text" 
          value={formData.vehicle} 
          onChange={e => setFormData(d => ({ ...d, vehicle: e.target.value }))} 
          placeholder="e.g., adder, banshee, bullet" 
          className="w-full px-3 py-2.5 text-[13px] rounded bg-[#252a32] border border-[#2f333d] text-white placeholder:text-[#6b7280] outline-none focus:border-[#2f333d] transition-all" 
        />
      </Modal>

      <Modal isOpen={modals.restart} onClose={() => setModals(m => ({ ...m, restart: false }))} title="Restart Server"
        footer={
          <>
            <button onClick={() => setModals(m => ({ ...m, restart: false }))} className="px-3 py-1.5 text-[13px] rounded text-[#9ca3af] hover:text-white hover:bg-[#2a2e36] transition-colors">Cancel</button>
            <button onClick={() => { fetchNui('restartServer'); setModals(m => ({ ...m, restart: false })); }} className="px-3 py-1.5 text-[13px] rounded bg-rose-500 hover:bg-rose-400 text-white transition-colors">Restart Server</button>
          </>
        }>
        <div className="flex items-start gap-3">
          <i className="fa-solid fa-triangle-exclamation text-rose-300 mt-0.5" />
          <div>
            <p className="text-[13px] text-white">Are you sure you want to restart the server?</p>
            <p className="text-[12px] text-[#6b7280] mt-1">All connected players will be disconnected. This action cannot be undone.</p>
          </div>
        </div>
      </Modal>

      <Modal isOpen={modals.announce} onClose={() => setModals(m => ({ ...m, announce: false }))} title="Server Announcement"
        footer={
          <>
            <button onClick={() => setModals(m => ({ ...m, announce: false }))} className="px-3 py-1.5 text-[13px] rounded text-[#9ca3af] hover:text-white hover:bg-[#2a2e36] transition-colors">Cancel</button>
            <button onClick={() => { fetchNui('announceMessage', { message: formData.announce }); setModals(m => ({ ...m, announce: false })); setFormData(d => ({ ...d, announce: '' })); }} className="px-3 py-1.5 text-[13px] rounded bg-white hover:bg-gray-200 text-black transition-colors">Send Announcement</button>
          </>
        }>
        <p className="text-[13px] text-[#6b7280] mb-3">This message will be displayed to all players on the server.</p>
        <textarea 
          value={formData.announce} 
          onChange={e => setFormData(d => ({ ...d, announce: e.target.value }))} 
          placeholder="Enter your announcement message..." 
          className="w-full px-3 py-2.5 text-[13px] rounded bg-[#252a32] border border-[#2f333d] text-white placeholder:text-[#6b7280] outline-none focus:border-[#2f333d] transition-all resize-none h-20" 
        />
      </Modal>
    </div>
  );
};

export default Dashboard;
