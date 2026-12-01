import React, { memo } from 'react';
import { useNavigate } from 'react-router-dom';
import { usePlayerManagementContext } from '../../contexts/PlayerManagementContext';
import { getPlayerDisplayId } from '../../utils/playerDisplay';

/**
 * Player management sidebar with player info, switcher and navigation
 * Styled to match main sidebar design system
 */
const PlayerManagementSidebar: React.FC = () => {
  const navigate = useNavigate();
  const {
    selectedPlayer,
    activeSection,
    setActiveSection,
    playerSelectorOpen,
    setPlayerSelectorOpen,
    players,
    handlePlayerSwitch,
    getInitials
  } = usePlayerManagementContext();

  if (!selectedPlayer) return null;

  const sidebarItems = [
    { id: 'overview', label: 'Overview', icon: 'fa-solid fa-user', desc: 'Basic info' },
    { id: 'stats', label: 'Statistics', icon: 'fa-solid fa-chart-simple', desc: 'Skills & stats' },
    { id: 'inventory', label: 'Inventory', icon: 'fa-solid fa-box-open', desc: 'Items & storage' },
    { id: 'vehicles', label: 'Vehicles', icon: 'fa-solid fa-car', desc: 'Owned vehicles' },
    { id: 'history', label: 'History', icon: 'fa-solid fa-clock-rotate-left', desc: 'Activity log' },
    { id: 'manage', label: 'Manage', icon: 'fa-solid fa-user-pen', desc: 'Items, money, job' },
    { id: 'moderation', label: 'Moderation', icon: 'fa-solid fa-gavel', desc: 'Ban, jail, warn' },
    { id: 'actions', label: 'Actions', icon: 'fa-solid fa-bolt', desc: 'Quick actions' },
  ];

  const isOnline = selectedPlayer?.isOnline !== false;

  return (
    <div className="w-64 flex flex-col bg-[#16181e] border-r border-[#2a2e36]">
      {/* Header with Player Info */}
      <div className="p-4 border-b border-[#2a2e36]">
        {/* Back Button */}
        <button
          onClick={() => navigate('/players')}
          className="flex items-center text-[#6b7280] hover:text-white text-xs mb-4 transition-colors"
        >
          <i className="fa-solid fa-arrow-left mr-1.5" />
          Back to List
        </button>
        
        {/* Player Card */}
        <div className="flex items-center gap-3">
          <div className="relative">
            <div className="h-10 w-10 rounded bg-[#252a32] flex items-center justify-center font-semibold text-sm text-white">
              {getInitials(selectedPlayer.name)}
            </div>
            <div className={`absolute -bottom-0.5 -right-0.5 w-3 h-3 rounded-full border-2 border-[#16181e] ${isOnline ? 'bg-emerald-500' : 'bg-gray-500'}`} />
          </div>
          <div className="min-w-0 flex-1">
            <h1 className="text-white font-medium text-sm truncate">
              {selectedPlayer.name}
            </h1>
            <div className="flex items-center gap-2 text-[11px] text-[#6b7280]">
              <span>ID: {getPlayerDisplayId(selectedPlayer)}</span>
              <span className={isOnline ? 'text-emerald-400' : 'text-gray-400'}>
                {isOnline ? '● Online' : '○ Offline'}
              </span>
            </div>
          </div>
        </div>
      </div>

      {/* Player Selector */}
      <div className="p-3 border-b border-[#2a2e36]">
        <div className="relative">
          <button
            onClick={() => setPlayerSelectorOpen(!playerSelectorOpen)}
            className="w-full flex items-center gap-2 px-3 py-2 rounded bg-[#1e2128] hover:bg-[#252a32] transition-colors text-[13px] text-[#9ca3af] hover:text-white border border-[#2f333d]"
          >
            <i className="fa-solid fa-repeat text-xs" />
            <span>Switch Player</span>
            <i className={`fa-solid fa-chevron-down text-[10px] ml-auto transition-transform ${playerSelectorOpen ? 'rotate-180' : ''}`} />
          </button>
          
          {playerSelectorOpen && (
            <div className="absolute top-full left-0 right-0 mt-1 rounded border border-[#2f333d] bg-[#1e2128] z-10 overflow-hidden shadow-xl">
              <div className="p-2 border-b border-[#2f333d]">
                <input
                  type="text"
                  placeholder="Search players..."
                  className="w-full px-3 py-2 rounded bg-[#252a32] border border-[#3a4049] text-white text-[13px] placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049]"
                />
              </div>
              <div className="max-h-48 overflow-y-auto custom-scrollbar">
                {players.map((player) => {
                  const isSelected = player.id === selectedPlayer.id;
                  const playerOnline = player?.isOnline !== false;
                  return (
                    <button
                      key={player.id}
                      onClick={() => handlePlayerSwitch(player.id.toString())}
                      className={`w-full px-3 py-2.5 text-left text-[13px] transition-colors ${
                        isSelected ? 'bg-white/10 text-white' : 'text-[#9ca3af] hover:bg-[#252a32] hover:text-white'
                      }`}
                    >
                      <div className="flex items-center gap-2.5">
                        <div className="h-7 w-7 rounded bg-[#252a32] flex items-center justify-center font-semibold text-[10px] text-white">
                          {getInitials(player.name)}
                        </div>
                        <div className="min-w-0 flex-1">
                          <div className="font-medium truncate">{player.name}</div>
                          <div className="text-[10px] text-[#6b7280]">ID: {getPlayerDisplayId(player)}</div>
                        </div>
                        <div className={`w-2 h-2 rounded-full ${playerOnline ? 'bg-emerald-500' : 'bg-gray-500'}`} />
                      </div>
                    </button>
                  );
                })}
              </div>
            </div>
          )}
        </div>
      </div>

      {/* Navigation */}
      <nav className="flex-1 p-2 overflow-y-auto custom-scrollbar">
        <div className="space-y-0.5">
          {sidebarItems.map((item) => {
            const isActive = activeSection === item.id;
            return (
              <button
                key={item.id}
                onClick={() => setActiveSection(item.id as any)}
                className={`w-full flex items-center gap-3 px-3 py-2.5 rounded transition-colors text-left ${
                  isActive 
                    ? 'bg-white/10 text-white border border-white/30' 
                    : 'text-[#6b7280] hover:text-white hover:bg-[#252a32]'
                }`}
              >
                <i className={`${item.icon} w-4 text-center ${isActive ? 'text-white' : ''}`} />
                <div className="flex-1 min-w-0">
                  <div className="text-[13px] font-medium">{item.label}</div>
                  <div className="text-[10px] text-[#6b7280]">{item.desc}</div>
                </div>
                {isActive && (
                  <i className="fa-solid fa-chevron-right text-[10px] text-white" />
                )}
              </button>
            );
          })}
        </div>
      </nav>

      {/* Footer */}
      <div className="p-3 border-t border-[#2a2e36]">
        <div className="text-[10px] text-[#6b7280] text-center">
          Player Management
        </div>
      </div>
    </div>
  );
};

export default memo(PlayerManagementSidebar);
