import React from 'react';
import { getPlayerDisplayId } from '../../utils/playerDisplay';

type Player = any & {
  trustScore?: number;
};

interface PlayerOverviewProps {
  selectedPlayer: Player;
  playerMoney: { cash: number; bank: number; crypto: number };
  playerIdentifiers: { [key: string]: string };
}

const PlayerOverview: React.FC<PlayerOverviewProps> = ({ selectedPlayer, playerMoney, playerIdentifiers }) => {
  const formatJob = (job: any): string => {
    if (typeof job === 'string') return job;
    if (job && job.label) return job.label;
    if (job && job.name) return job.name;
    return 'Unknown';
  };

  const copyToClipboard = (text: string) => {
    const inFiveM = (window as any).GetParentResourceName || (window as any).invokeNative;
    if (!inFiveM && typeof navigator !== 'undefined' && navigator.clipboard && navigator.clipboard.writeText) {
      navigator.clipboard.writeText(text).catch(() => fallbackCopy(text));
    } else {
      fallbackCopy(text);
    }
  };

  const fallbackCopy = (text: string) => {
    try {
      const textArea = document.createElement('textarea');
      textArea.value = text;
      textArea.style.position = 'fixed';
      textArea.style.left = '-9999px';
      document.body.appendChild(textArea);
      textArea.select();
      document.execCommand('copy');
      document.body.removeChild(textArea);
    } catch (err) {
      console.warn('Failed to copy text:', err);
    }
  };

  const formatCurrency = (amount: number | undefined): string => {
    if (amount === undefined || amount === null) return '$0';
    return new Intl.NumberFormat('en-US', { style: 'currency', currency: 'USD', maximumFractionDigits: 0 }).format(amount);
  };

  const getTrustScore = (player: Player) => {
    const score = player.trustScore ?? (player as any).trust_score ?? 50;
    
    if (score >= 80) return { score: Math.round(score), level: 'Excellent', color: '#22c55e', icon: 'fa-shield-check', desc: 'Highly trusted' };
    if (score >= 65) return { score: Math.round(score), level: 'Good', color: '#60a5fa', icon: 'fa-shield', desc: 'Trusted player' };
    if (score >= 50) return { score: Math.round(score), level: 'Average', color: '#fbbf24', icon: 'fa-shield-halved', desc: 'Neutral standing' };
    if (score >= 35) return { score: Math.round(score), level: 'Poor', color: '#f97316', icon: 'fa-triangle-exclamation', desc: 'Exercise caution' };
    return { score: Math.round(score), level: 'Very Poor', color: '#ef4444', icon: 'fa-skull-crossbones', desc: 'High risk' };
  };

  const trust = getTrustScore(selectedPlayer);
  const isOnline = selectedPlayer?.isOnline !== false;

  const idItems = [
    { key: 'steam', label: 'Steam', icon: 'fa-brands fa-steam', color: '#60a5fa' },
    { key: 'discord', label: 'Discord', icon: 'fa-brands fa-discord', color: '#818cf8' },
    { key: 'license', label: 'License', icon: 'fa-solid fa-id-card', color: '#fb923c' },
    { key: 'fivem', label: 'FiveM', icon: 'fa-solid fa-gamepad', color: '#f59e0b' },
  ];

  return (
    <div className="space-y-4">
      {/* Top Stats Row */}
      <div className="grid grid-cols-4 gap-4">
        {/* Trust Score */}
        <div className="col-span-1 bg-[#1e2128] border border-[#2f333d] rounded p-4">
          <div className="flex items-center gap-3">
            <div className="relative w-16 h-16">
              <svg className="w-full h-full transform -rotate-90" viewBox="0 0 100 100">
                <circle cx="50" cy="50" r="42" fill="none" stroke="#2f333d" strokeWidth="8" />
                <circle cx="50" cy="50" r="42" fill="none" stroke={trust.color} strokeWidth="8" 
                  strokeLinecap="round" strokeDasharray={`${trust.score * 2.64} 264`} />
              </svg>
              <div className="absolute inset-0 flex items-center justify-center">
                <span className="text-lg font-bold text-white">{trust.score}</span>
              </div>
            </div>
            <div>
              <div className="text-xs text-[#6b7280]">Trust Score</div>
              <div className="text-sm font-medium" style={{ color: trust.color }}>{trust.level}</div>
              <div className="text-[10px] text-[#6b7280]">{trust.desc}</div>
            </div>
          </div>
        </div>

        {/* Playtime */}
        <div className="bg-[#1e2128] border border-[#2f333d] rounded p-4">
          <div className="flex items-center gap-3">
            <div className="w-10 h-10 rounded bg-[#252a32] flex items-center justify-center">
              <i className="fas fa-clock text-[#9ca3af]"></i>
            </div>
            <div>
              <div className="text-xs text-[#6b7280]">Playtime</div>
              <div className="text-white font-medium">{Math.floor(selectedPlayer?.playtime / 60) || 0}h</div>
              <div className="text-[10px] text-[#6b7280]">{selectedPlayer?.stats?.accountAge || 0} days old</div>
            </div>
          </div>
        </div>

        {/* Warnings */}
        <div className="bg-[#1e2128] border border-[#2f333d] rounded p-4">
          <div className="flex items-center gap-3">
            <div className={`w-10 h-10 rounded flex items-center justify-center ${selectedPlayer?.warns > 0 ? 'bg-rose-500/20' : 'bg-[#252a32]'}`}>
              <i className={`fas fa-triangle-exclamation ${selectedPlayer?.warns > 0 ? 'text-rose-400' : 'text-[#9ca3af]'}`}></i>
            </div>
            <div>
              <div className="text-xs text-[#6b7280]">Warnings</div>
              <div className={`font-medium ${selectedPlayer?.warns > 0 ? 'text-rose-400' : 'text-white'}`}>{selectedPlayer?.warns || 0}</div>
              <div className="text-[10px] text-[#6b7280]">Total active</div>
            </div>
          </div>
        </div>

        {/* Status */}
        <div className="bg-[#1e2128] border border-[#2f333d] rounded p-4">
          <div className="flex items-center gap-3">
            <div className={`w-10 h-10 rounded flex items-center justify-center ${isOnline ? 'bg-emerald-500/20' : 'bg-[#252a32]'}`}>
              <i className={`fas ${isOnline ? 'fa-check' : 'fa-times'} ${isOnline ? 'text-emerald-400' : 'text-[#9ca3af]'}`}></i>
            </div>
            <div>
              <div className="text-xs text-[#6b7280]">Status</div>
              <div className={`font-medium ${isOnline ? 'text-emerald-400' : 'text-white'}`}>{isOnline ? 'Online' : 'Offline'}</div>
              <div className="text-[10px] text-[#6b7280]">{selectedPlayer?.frozen ? 'Frozen' : 'Active'}</div>
            </div>
          </div>
        </div>
      </div>

      {/* Main Info Grid */}
      <div className="grid grid-cols-2 gap-4">
        {/* Financial Info */}
        <div className="bg-[#1e2128] border border-[#2f333d] rounded p-4">
          <h3 className="text-sm font-medium text-white mb-3 flex items-center gap-2">
            <i className="fas fa-wallet text-emerald-400"></i>
            Financial
          </h3>
          <div className="space-y-2">
            <div className="flex items-center justify-between p-2.5 bg-[#252a32] rounded">
              <div className="flex items-center gap-2">
                <i className="fas fa-money-bill-wave text-emerald-400"></i>
                <span className="text-sm text-[#9ca3af]">Cash</span>
              </div>
              <span className="text-white font-medium">{formatCurrency(playerMoney.cash)}</span>
            </div>
            <div className="flex items-center justify-between p-2.5 bg-[#252a32] rounded">
              <div className="flex items-center gap-2">
                <i className="fas fa-building-columns text-[#9ca3af]"></i>
                <span className="text-sm text-[#9ca3af]">Bank</span>
              </div>
              <span className="text-white font-medium">{formatCurrency(playerMoney.bank)}</span>
            </div>
            <div className="flex items-center justify-between p-2.5 bg-[#252a32] rounded">
              <div className="flex items-center gap-2">
                <i className="fab fa-btc text-amber-400"></i>
                <span className="text-sm text-[#9ca3af]">Crypto</span>
              </div>
              <span className="text-white font-medium">{formatCurrency(playerMoney.crypto)}</span>
            </div>
            <div className="flex items-center justify-between p-2.5 bg-white/5 rounded">
              <span className="text-sm text-white font-medium">Total</span>
              <span className="text-white font-bold">{formatCurrency(playerMoney.cash + playerMoney.bank)}</span>
            </div>
          </div>
        </div>

        {/* Player Info */}
        <div className="bg-[#1e2128] border border-[#2f333d] rounded p-4">
          <h3 className="text-sm font-medium text-white mb-3 flex items-center gap-2">
            <i className="fas fa-user text-white"></i>
            Player Info
          </h3>
          <div className="space-y-2">
            <div className="flex items-center justify-between p-2.5 bg-[#252a32] rounded">
              <span className="text-sm text-[#9ca3af]">Name</span>
              <span className="text-white">{selectedPlayer.name}</span>
            </div>
            <div className="flex items-center justify-between p-2.5 bg-[#252a32] rounded">
              <span className="text-sm text-[#9ca3af]">Player ID</span>
              <span className="text-white">{getPlayerDisplayId(selectedPlayer)}</span>
            </div>
            <div className="flex items-center justify-between p-2.5 bg-[#252a32] rounded">
              <span className="text-sm text-[#9ca3af]">Job</span>
              <span className="text-white">{formatJob(selectedPlayer.job)}</span>
            </div>
            <div className="flex items-center justify-between p-2.5 bg-[#252a32] rounded">
              <span className="text-sm text-[#9ca3af]">Ping</span>
              <span className={`${selectedPlayer.ping > 100 ? 'text-rose-400' : 'text-emerald-400'}`}>{selectedPlayer.ping} ms</span>
            </div>
          </div>
        </div>
      </div>

      {/* Identifiers */}
      <div className="bg-[#1e2128] border border-[#2f333d] rounded p-4">
        <h3 className="text-sm font-medium text-white mb-3 flex items-center gap-2">
          <i className="fas fa-fingerprint text-white"></i>
          Identifiers
        </h3>
        <div className="grid grid-cols-2 gap-2">
          {idItems.map(({ key, label, icon, color }) => {
            const value = selectedPlayer?.identifiers?.[key] || playerIdentifiers?.[key] || selectedPlayer?.[key];
            const display = value || 'Unknown';
            const isUnknown = !value;
            
            return (
              <div key={key} className="flex items-center justify-between p-2.5 bg-[#252a32] rounded">
                <div className="flex items-center gap-2">
                  <i className={icon} style={{ color: isUnknown ? '#6b7280' : color }}></i>
                  <span className="text-sm text-[#9ca3af]">{label}</span>
                </div>
                <div className="flex items-center gap-2">
                  <span className={`text-xs font-mono ${isUnknown ? 'text-[#6b7280] italic' : 'text-white'}`}>
                    {isUnknown ? display : (display.length > 12 ? display.substring(0, 12) + '...' : display)}
                  </span>
                  {!isUnknown && (
                    <button
                      onClick={() => copyToClipboard(value)}
                      className="px-2 py-1 bg-white/10 hover:bg-white/20 text-white text-xs rounded transition-colors"
                    >
                      <i className="fas fa-copy"></i>
                    </button>
                  )}
                </div>
              </div>
            );
          })}
        </div>
      </div>
    </div>
  );
};

export default PlayerOverview;
