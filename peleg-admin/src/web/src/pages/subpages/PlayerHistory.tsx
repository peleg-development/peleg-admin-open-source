import React, { useState } from 'react';
import { HistoryCategory, PlayerHistory as PlayerHistoryData } from '../../types/player';

type Player = any;

interface PlayerHistoryProps {
  selectedPlayer: Player;
  playerHistory: PlayerHistoryData;
  historyCategory: HistoryCategory;
  onCategoryChange: (category: HistoryCategory) => void;
  onRefreshHistory: () => void;
}

const PlayerHistory: React.FC<PlayerHistoryProps> = ({
  selectedPlayer,
  playerHistory,
  historyCategory,
  onCategoryChange,
  onRefreshHistory
}) => {
  const [showConfirmModal, setShowConfirmModal] = useState(false);
  const [confirmAction, setConfirmAction] = useState<{
    type: 'warning' | 'ban' | 'adminjail';
    index: number;
    item: any;
  } | null>(null);

  const handleRemoveClick = (type: 'warning' | 'ban' | 'adminjail', index: number, item: any) => {
    setConfirmAction({ type, index, item });
    setShowConfirmModal(true);
  };

  const handleConfirmRemove = async () => {
    if (!confirmAction || !selectedPlayer) return;

    try {
      let endpoint = '';
      let body: any = {};

      switch (confirmAction.type) {
        case 'warning':
          endpoint = 'https://peleg-admin/removeWarning';
          body = {
            playerId: selectedPlayer.id,
            warningIndex: confirmAction.index
          };
          break;
        case 'ban':
          endpoint = 'https://peleg-admin/removeBan';
          body = {
            playerId: selectedPlayer.id,
            banIndex: confirmAction.index
          };
          break;
        case 'adminjail':
          endpoint = 'https://peleg-admin/adminUnjail';
          body = {
            playerId: selectedPlayer.id
          };
          break;
      }

      const response = await fetch(endpoint, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify(body)
      });

      const data = await response.json();
      if (data.status === 'ok') {
        onRefreshHistory();
      }
    } catch (error) {
      console.error('Error removing item:', error);
    } finally {
      setShowConfirmModal(false);
      setConfirmAction(null);
    }
  };

  const formatDate = (dateValue?: string | number) => {
    if (dateValue === undefined || dateValue === null || dateValue === '') return 'Unknown date';

    let date: Date;
    if (typeof dateValue === 'number') {
      const timestampMs = dateValue > 1000000000000 ? dateValue : dateValue * 1000;
      date = new Date(timestampMs);
    } else {
      date = new Date(dateValue);
    }

    if (Number.isNaN(date.getTime())) return 'Unknown date';
    return date.toLocaleDateString() + ' ' + date.toLocaleTimeString();
  };

  const formatTimeAgo = (dateValue?: string | number) => {
    if (!dateValue) return 'Unknown';
    
    let date: Date;
    if (typeof dateValue === 'number') {
      const timestampMs = dateValue > 1000000000000 ? dateValue : dateValue * 1000;
      date = new Date(timestampMs);
    } else {
      date = new Date(dateValue);
    }
    
    const now = new Date();
    const seconds = Math.floor((now.getTime() - date.getTime()) / 1000);
    
    if (seconds < 60) return 'Just now';
    const minutes = Math.floor(seconds / 60);
    if (minutes < 60) return `${minutes}m ago`;
    const hours = Math.floor(minutes / 60);
    if (hours < 24) return `${hours}h ago`;
    const days = Math.floor(hours / 24);
    if (days < 30) return `${days}d ago`;
    const months = Math.floor(days / 30);
    return `${months}mo ago`;
  };

  const getWarningStatus = (expirationTime?: number) => {
    if (!expirationTime) return { status: 'Permanent', color: 'text-rose-400', bgColor: 'bg-rose-500/10', borderColor: 'border-rose-500/20' };

    const now = Math.floor(Date.now() / 1000);
    if (expirationTime <= now) {
      return { status: 'Expired', color: 'text-gray-400', bgColor: 'bg-gray-500/10', borderColor: 'border-gray-500/20' };
    }

    const timeLeft = expirationTime - now;
    if (timeLeft > 86400) {
      const days = Math.floor(timeLeft / 86400);
      return { status: `${days} days left`, color: 'text-amber-400', bgColor: 'bg-amber-500/10', borderColor: 'border-amber-500/20' };
    } else if (timeLeft > 3600) {
      const hours = Math.floor(timeLeft / 3600);
      return { status: `${hours}h left`, color: 'text-orange-400', bgColor: 'bg-orange-500/10', borderColor: 'border-orange-500/20' };
    } else {
      const minutes = Math.floor(timeLeft / 60);
      return { status: `${minutes}m left`, color: 'text-rose-400', bgColor: 'bg-rose-500/10', borderColor: 'border-rose-500/20' };
    }
  };

  const categories = [
    { id: 'warnings', label: 'Warnings', icon: 'fa-triangle-exclamation', count: playerHistory.warnings.length },
    { id: 'bans', label: 'Bans', icon: 'fa-ban', count: playerHistory.bans.length },
    { id: 'adminjail', label: 'Admin Jail', icon: 'fa-lock', count: (playerHistory.adminJail?.active ? 1 : 0) + (playerHistory.adminJail?.history?.length || 0) },
    { id: 'comserve', label: 'Comserve', icon: 'fa-broom', count: (playerHistory.comserve?.history?.length || 0) + (playerHistory.comserve?.active ? 1 : 0) },
  ] as const;

  const categoryStyles: Record<HistoryCategory, {
    activeCard: string;
    activeIcon: string;
    activeCount: string;
  }> = {
    warnings: {
      activeCard: 'bg-amber-500/10 border-amber-500/30',
      activeIcon: 'bg-amber-500/20 text-amber-400',
      activeCount: 'text-amber-400',
    },
    bans: {
      activeCard: 'bg-rose-500/10 border-rose-500/30',
      activeIcon: 'bg-rose-500/20 text-rose-400',
      activeCount: 'text-rose-400',
    },
    adminjail: {
      activeCard: 'bg-yellow-500/10 border-yellow-500/30',
      activeIcon: 'bg-yellow-500/20 text-yellow-400',
      activeCount: 'text-yellow-400',
    },
    comserve: {
      activeCard: 'bg-cyan-500/10 border-cyan-500/30',
      activeIcon: 'bg-cyan-500/20 text-cyan-400',
      activeCount: 'text-cyan-400',
    },
  };

  return (
    <div className="h-full overflow-y-auto custom-scrollbar pr-1 space-y-4">
      {/* Category Cards */}
      <div className="grid grid-cols-2 lg:grid-cols-4 gap-3">
        {categories.map((cat) => {
          const isActive = historyCategory === cat.id;
          const style = categoryStyles[cat.id];
          return (
            <button
              key={cat.id}
              onClick={() => onCategoryChange(cat.id as HistoryCategory)}
              className={`group rounded border p-4 text-left transition-all ${
                isActive 
                  ? style.activeCard
                  : 'bg-[#1e2128] border-[#2f333d] hover:bg-[#252a32]'
              }`}
            >
              <div className="flex items-center justify-between mb-2">
                <div className={`w-8 h-8 rounded flex items-center justify-center ${
                  isActive ? style.activeIcon : 'bg-[#252a32] text-[#6b7280] group-hover:text-[#d1d5db]'
                }`}>
                  <i className={`fas ${cat.icon}`}></i>
                </div>
                <span className={`text-lg font-semibold ${isActive ? style.activeCount : 'text-white'}`}>
                  {cat.count}
                </span>
              </div>
              <span className={`text-[13px] ${isActive ? 'text-white' : 'text-[#9ca3af] group-hover:text-white'}`}>
                {cat.label}
              </span>
            </button>
          );
        })}
      </div>

      {/* Content Area */}
      <div className="bg-[#1e2128] rounded border border-[#2f333d] p-4">
        {/* Header */}
        <div className="flex items-center justify-between mb-4">
          <h3 className="text-[14px] text-[#6b7280] flex items-center gap-2">
            <i className={`fas ${categories.find(c => c.id === historyCategory)?.icon}`}></i>
            {categories.find(c => c.id === historyCategory)?.label} History
          </h3>
          <button
            onClick={onRefreshHistory}
            className="w-8 h-8 rounded flex items-center justify-center bg-[#252a32] hover:bg-[#2f333d] text-[#9ca3af] hover:text-white transition-colors border border-[#2f333d]"
          >
            <i className="fas fa-sync-alt text-xs"></i>
          </button>
        </div>

        {/* Warnings */}
        {historyCategory === 'warnings' && (
          <div className="space-y-2">
            {playerHistory.warnings.length === 0 ? (
              <div className="flex flex-col items-center justify-center py-12 text-center">
                <div className="w-16 h-16 rounded-full bg-[#252a32] flex items-center justify-center mb-4">
                  <i className="fas fa-check-circle text-emerald-400 text-2xl"></i>
                </div>
                <h3 className="text-white font-medium mb-1">No Warnings</h3>
                <p className="text-[#6b7280] text-[13px]">This player has a clean record</p>
              </div>
            ) : (
              playerHistory.warnings.map((warning, index) => {
                const status = getWarningStatus(warning.expirationTime);
                return (
                  <div 
                    key={index} 
                    className="bg-[#252a32] rounded border border-[#2f333d] p-3 hover:bg-[#2a2e36] transition-colors"
                  >
                    <div className="flex items-start justify-between">
                      <div className="flex-1 min-w-0">
                        <div className="flex items-center gap-2 mb-1">
                          <span className={`inline-flex items-center text-[11px] px-2 py-0.5 rounded ${status.bgColor} ${status.color} border ${status.borderColor}`}>
                            {status.status}
                          </span>
                          <span className="text-[11px] text-[#6b7280]">{formatTimeAgo(warning.date)}</span>
                        </div>
                        <p className="text-white text-[13px] mb-1">{warning.reason}</p>
                        <div className="flex items-center gap-3 text-[11px] text-[#6b7280]">
                          <span className="flex items-center gap-1">
                            <i className="fas fa-shield-alt"></i>
                            {warning.admin}
                          </span>
                          <span>{formatDate(warning.date)}</span>
                        </div>
                      </div>
                      <button
                        onClick={() => handleRemoveClick('warning', index, warning)}
                        className="ml-3 w-7 h-7 rounded flex items-center justify-center text-rose-400 hover:bg-rose-500/10 transition-colors"
                        title="Remove Warning"
                      >
                        <i className="fas fa-trash-alt text-xs"></i>
                      </button>
                    </div>
                  </div>
                );
              })
            )}
          </div>
        )}

        {/* Bans */}
        {historyCategory === 'bans' && (
          <div className="space-y-2">
            {playerHistory.bans.length === 0 ? (
              <div className="flex flex-col items-center justify-center py-12 text-center">
                <div className="w-16 h-16 rounded-full bg-[#252a32] flex items-center justify-center mb-4">
                  <i className="fas fa-check-circle text-emerald-400 text-2xl"></i>
                </div>
                <h3 className="text-white font-medium mb-1">No Bans</h3>
                <p className="text-[#6b7280] text-[13px]">This player has never been banned</p>
              </div>
            ) : (
              playerHistory.bans.map((ban, index) => {
                const status = getWarningStatus(ban.expirationTime);
                return (
                  <div 
                    key={index} 
                    className="bg-[#252a32] rounded border border-[#2f333d] p-3 hover:bg-[#2a2e36] transition-colors"
                  >
                    <div className="flex items-start justify-between">
                      <div className="flex-1 min-w-0">
                        <div className="flex items-center gap-2 mb-1">
                          <span className={`inline-flex items-center text-[11px] px-2 py-0.5 rounded ${status.bgColor} ${status.color} border ${status.borderColor}`}>
                            {status.status}
                          </span>
                          <span className="text-[11px] text-[#6b7280]">{formatTimeAgo(ban.date)}</span>
                        </div>
                        <p className="text-white text-[13px] mb-1">{ban.reason}</p>
                        <div className="flex items-center gap-3 text-[11px] text-[#6b7280]">
                          <span className="flex items-center gap-1">
                            <i className="fas fa-shield-alt"></i>
                            {ban.admin}
                          </span>
                          <span>{formatDate(ban.date)}</span>
                        </div>
                      </div>
                      <button
                        onClick={() => handleRemoveClick('ban', index, ban)}
                        className="ml-3 w-7 h-7 rounded flex items-center justify-center text-rose-400 hover:bg-rose-500/10 transition-colors"
                        title="Remove Ban"
                      >
                        <i className="fas fa-trash-alt text-xs"></i>
                      </button>
                    </div>
                  </div>
                );
              })
            )}
          </div>
        )}

        {/* Admin Jail */}
        {historyCategory === 'adminjail' && (
          <div className="space-y-2">
            {playerHistory.adminJail?.active && (
              <div className="bg-[#252a32] rounded border border-yellow-500/20 p-3">
                <div className="flex items-start justify-between">
                  <div className="flex-1">
                    <div className="flex items-center gap-2 mb-1">
                      <span className="inline-flex items-center text-[11px] px-2 py-0.5 rounded bg-yellow-500/10 text-yellow-400 border border-yellow-500/20">
                        <i className="fas fa-lock mr-1"></i>
                        Currently Jailed
                      </span>
                    </div>
                    <p className="text-white text-[13px] mb-1">{playerHistory.adminJail.active.reason}</p>
                    <div className="flex items-center gap-3 text-[11px] text-[#6b7280]">
                      <span className="flex items-center gap-1">
                        <i className="fas fa-shield-alt"></i>
                        {playerHistory.adminJail.active.admin}
                      </span>
                      <span>{formatDate(playerHistory.adminJail.active.date)}</span>
                    </div>
                  </div>
                  <button
                    onClick={() => handleRemoveClick('adminjail', 0, playerHistory.adminJail?.active)}
                    className="ml-3 w-7 h-7 rounded flex items-center justify-center text-rose-400 hover:bg-rose-500/10 transition-colors"
                    title="Release"
                  >
                    <i className="fas fa-unlock text-xs"></i>
                  </button>
                </div>
              </div>
            )}

            {playerHistory.adminJail?.history && playerHistory.adminJail.history.length > 0 ? (
              <div className="space-y-2">
                <h4 className="text-[11px] font-medium text-[#6b7280] uppercase tracking-wider">History</h4>
                {playerHistory.adminJail.history.map((jail, index) => (
                  <div key={index} className="bg-[#252a32] rounded border border-[#2f333d] p-3">
                    <p className="text-white text-[13px] mb-1">{jail.reason}</p>
                    <div className="flex items-center gap-3 text-[11px] text-[#6b7280]">
                      <span className="flex items-center gap-1">
                        <i className="fas fa-shield-alt"></i>
                        {jail.admin}
                      </span>
                      <span>{formatDate(jail.date)}</span>
                      {jail.expirationTime && (
                        <span>Released: {formatDate(jail.expirationTime)}</span>
                      )}
                    </div>
                  </div>
                ))}
              </div>
            ) : (
              !playerHistory.adminJail?.active && (
                <div className="flex flex-col items-center justify-center py-12 text-center">
                  <div className="w-16 h-16 rounded-full bg-[#252a32] flex items-center justify-center mb-4">
                    <i className="fas fa-check-circle text-emerald-400 text-2xl"></i>
                  </div>
                  <h3 className="text-white font-medium mb-1">No Admin Jail History</h3>
                  <p className="text-[#6b7280] text-[13px]">This player has never been jailed</p>
                </div>
              )
            )}
          </div>
        )}

        {/* Comserve */}
        {historyCategory === 'comserve' && (
          <div className="space-y-2">
            {playerHistory.comserve?.active && (
              <div className="bg-[#252a32] rounded border border-cyan-500/20 p-3">
                <div className="flex items-start justify-between">
                  <div className="flex-1">
                    <div className="flex items-center gap-2 mb-1">
                      <span className="inline-flex items-center text-[11px] px-2 py-0.5 rounded bg-cyan-500/10 text-cyan-400 border border-cyan-500/20">
                        <i className="fas fa-broom mr-1"></i>
                        Active Service
                      </span>
                    </div>
                    <p className="text-white text-[13px] mb-2">{playerHistory.comserve.active.reason}</p>
                    <div className="bg-[#1e2128] rounded p-2 border border-[#2f333d]">
                      <div className="flex items-center justify-between text-[12px] mb-1">
                        <span className="text-[#6b7280]">Progress</span>
                        <span className="text-white">
                          {playerHistory.comserve.active.remaining}/{playerHistory.comserve.active.total} tasks
                        </span>
                      </div>
                      <div className="h-1.5 bg-[#2f333d] rounded-full overflow-hidden">
                        <div 
                          className="h-full rounded-full bg-cyan-500"
                          style={{ 
                            width: `${((playerHistory.comserve.active.total - playerHistory.comserve.active.remaining) / playerHistory.comserve.active.total) * 100}%` 
                          }}
                        ></div>
                      </div>
                    </div>
                    <div className="flex items-center gap-3 text-[11px] text-[#6b7280] mt-2">
                      <span className="flex items-center gap-1">
                        <i className="fas fa-shield-alt"></i>
                        {playerHistory.comserve.active.admin}
                      </span>
                      <span>{formatDate(playerHistory.comserve.active.assignedAt)}</span>
                    </div>
                  </div>
                </div>
              </div>
            )}

            {playerHistory.comserve?.history && playerHistory.comserve.history.length > 0 ? (
              <div className="space-y-2">
                <h4 className="text-[11px] font-medium text-[#6b7280] uppercase tracking-wider">History</h4>
                {playerHistory.comserve.history.map((entry, index) => (
                  <div key={index} className="bg-[#252a32] rounded border border-[#2f333d] p-3">
                    <div className="flex items-center gap-2 mb-1">
                      <span className={`inline-flex items-center text-[11px] px-2 py-0.5 rounded ${
                        entry.status === 'completed'
                          ? 'bg-emerald-500/10 text-emerald-400 border border-emerald-500/20'
                          : 'bg-rose-500/10 text-rose-400 border border-rose-500/20'
                      }`}>
                        {entry.status === 'completed' ? 'Completed' : 'Removed'}
                      </span>
                    </div>
                    <p className="text-white text-[13px] mb-1">{entry.reason}</p>
                    <div className="flex items-center gap-3 text-[11px] text-[#6b7280]">
                      <span className="flex items-center gap-1">
                        <i className="fas fa-shield-alt"></i>
                        {entry.admin}
                      </span>
                      <span>{formatDate(entry.assignedAt)}</span>
                      {entry.total && <span>{entry.total} tasks</span>}
                    </div>
                  </div>
                ))}
              </div>
            ) : (
              !playerHistory.comserve?.active && (
                <div className="flex flex-col items-center justify-center py-12 text-center">
                  <div className="w-16 h-16 rounded-full bg-[#252a32] flex items-center justify-center mb-4">
                    <i className="fas fa-check-circle text-emerald-400 text-2xl"></i>
                  </div>
                  <h3 className="text-white font-medium mb-1">No Comserve History</h3>
                  <p className="text-[#6b7280] text-[13px]">This player has no community service record</p>
                </div>
              )
            )}
          </div>
        )}
      </div>

      {/* Confirm Remove Modal */}
      {showConfirmModal && confirmAction && (
        <div className="fixed inset-0 bg-black/70 flex items-center justify-center z-50 p-4">
          <div 
            className="bg-[#1e2128] rounded border border-[#2f333d] w-full max-w-sm overflow-hidden"
            onClick={e => e.stopPropagation()}
          >
            {/* Header */}
            <div className="flex items-center justify-between px-4 py-3 border-b border-[#2f333d] bg-[#252a32]">
              <div className="flex items-center gap-3">
                <div className="w-8 h-8 rounded bg-rose-500/10 flex items-center justify-center">
                  <i className="fas fa-trash-alt text-rose-400"></i>
                </div>
                <div>
                  <h3 className="text-white font-medium text-[14px]">Confirm Removal</h3>
                  <p className="text-[11px] text-[#6b7280]">This action cannot be undone</p>
                </div>
              </div>
              <button
                onClick={() => setShowConfirmModal(false)}
                className="w-7 h-7 rounded flex items-center justify-center text-[#6b7280] hover:text-white hover:bg-[#2a2e36] transition-colors"
              >
                <i className="fas fa-times text-xs"></i>
              </button>
            </div>

            {/* Content */}
            <div className="p-4">
              <div className="bg-[#252a32] rounded p-3 border border-[#2f333d] mb-3">
                <p className="text-[#6b7280] text-[12px] mb-1">Reason</p>
                <p className="text-white text-[13px]">{confirmAction.item.reason}</p>
                <div className="mt-2 pt-2 border-t border-[#2f333d] flex items-center gap-3 text-[11px] text-[#6b7280]">
                  <span className="flex items-center gap-1">
                    <i className="fas fa-shield-alt"></i>
                    {confirmAction.item.admin}
                  </span>
                  <span>{formatDate(confirmAction.item.date)}</span>
                </div>
              </div>
            </div>

            {/* Footer */}
            <div className="flex items-center justify-end gap-2 px-4 py-3 border-t border-[#2f333d] bg-[#252a32]">
              <button
                onClick={() => setShowConfirmModal(false)}
                className="px-3 py-1.5 text-[13px] rounded text-[#9ca3af] hover:text-white hover:bg-[#2a2e36] transition-colors"
              >
                Cancel
              </button>
              <button
                onClick={handleConfirmRemove}
                className="px-3 py-1.5 text-[13px] rounded bg-rose-500 hover:bg-rose-400 text-white transition-colors font-medium flex items-center gap-2"
              >
                <i className="fas fa-trash-alt"></i>
                Remove {confirmAction.type === 'adminjail' ? 'Jail' : confirmAction.type}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};

export default PlayerHistory;
