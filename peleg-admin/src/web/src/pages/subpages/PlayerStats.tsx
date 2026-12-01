import React from 'react';

type Player = any;

interface PlayerStatsProps {
  selectedPlayer: Player;
  playerStats: any;
  isInFiveM: boolean;
}

const PlayerStats: React.FC<PlayerStatsProps> = ({ selectedPlayer, playerStats }) => {
  const formatDate = (dateString: string) => {
    if (!dateString || dateString === 'Unknown') return 'Unknown';
    return new Date(dateString).toLocaleDateString('en-US', { 
      year: 'numeric', 
      month: 'short', 
      day: 'numeric' 
    });
  };

  const getHealthColor = (health: number) => {
    const h = Math.max(0, Math.min(100, Math.round(health)));
    if (h > 75) return 'text-emerald-400';
    if (h > 50) return 'text-amber-400';
    if (h > 25) return 'text-orange-400';
    return 'text-rose-400';
  };

  const getHealthBgColor = (health: number) => {
    const h = Math.max(0, Math.min(100, Math.round(health)));
    if (h > 75) return 'bg-emerald-500';
    if (h > 50) return 'bg-amber-500';
    if (h > 25) return 'bg-orange-500';
    return 'bg-rose-500';
  };

  // Neutral colors for needs - no theme colors
  const getNeedColor = (value: number, type: 'hunger' | 'thirst' | 'stress') => {
    if (type === 'hunger') {
      if (value > 70) return 'from-emerald-500 to-emerald-600';
      if (value > 40) return 'from-amber-500 to-amber-600';
      return 'from-rose-500 to-rose-600';
    } else if (type === 'thirst') {
      if (value > 70) return 'from-emerald-500 to-emerald-600';
      if (value > 40) return 'from-amber-500 to-amber-600';
      return 'from-rose-500 to-rose-600';
    } else if (type === 'stress') {
      if (value > 70) return 'from-rose-500 to-rose-600';
      if (value > 40) return 'from-amber-500 to-amber-600';
      return 'from-emerald-500 to-emerald-600';
    }
    return 'from-gray-500 to-gray-600';
  };

  const getNeedStatus = (value: number, type: 'hunger' | 'thirst' | 'stress') => {
    if (type === 'hunger') {
      if (value > 70) return { label: 'Well Fed', color: 'text-emerald-400' };
      if (value > 40) return { label: 'Hungry', color: 'text-amber-400' };
      return { label: 'Starving', color: 'text-rose-400' };
    } else if (type === 'thirst') {
      if (value > 70) return { label: 'Hydrated', color: 'text-emerald-400' };
      if (value > 40) return { label: 'Thirsty', color: 'text-amber-400' };
      return { label: 'Dehydrated', color: 'text-rose-400' };
    } else if (type === 'stress') {
      if (value > 70) return { label: 'Stressed', color: 'text-rose-400' };
      if (value > 40) return { label: 'Anxious', color: 'text-amber-400' };
      return { label: 'Relaxed', color: 'text-emerald-400' };
    }
    return { label: 'Unknown', color: 'text-gray-400' };
  };

  // Armor uses value-based colors like health
  const getArmorColor = (armor: number) => {
    const a = Math.max(0, Math.min(100, Math.round(armor)));
    if (a > 75) return 'text-emerald-400';
    if (a > 50) return 'text-amber-400';
    if (a > 25) return 'text-orange-400';
    return 'text-rose-400';
  };

  const getArmorBgColor = (armor: number) => {
    const a = Math.max(0, Math.min(100, Math.round(armor)));
    if (a > 75) return 'bg-emerald-500';
    if (a > 50) return 'bg-amber-500';
    if (a > 25) return 'bg-orange-500';
    return 'bg-rose-500';
  };

  const stats = playerStats || selectedPlayer?.stats || {};
  const health = Math.max(0, Math.min(100, Math.round(selectedPlayer.health || 0)));
  const armor = selectedPlayer.armor || 0;
  const hunger = Math.max(0, Math.min(100, Math.round(stats.hunger || 0)));
  const thirst = Math.max(0, Math.min(100, Math.round(stats.thirst || 0)));
  const stress = Math.max(0, Math.min(100, Math.round(stats.stress || 0)));

  return (
    <div className="h-full overflow-y-auto custom-scrollbar pr-1 space-y-4">
      {/* Quick Stats Cards - Dashboard Style */}
      <div className="grid grid-cols-2 lg:grid-cols-4 gap-3">
        <div className="bg-[#1e2128] rounded border border-[#2f333d] p-4">
          <div className="flex items-center justify-between mb-2">
            <span className="text-[13px] text-[#6b7280]">Health</span>
            <i className="fas fa-heartbeat text-rose-400"></i>
          </div>
          <div className={`text-2xl font-semibold ${getHealthColor(health)}`}>
            {health}%
          </div>
          <div className="mt-2 h-1.5 bg-[#252a32] rounded-full overflow-hidden">
            <div 
              className={`h-full rounded-full ${getHealthBgColor(health)}`}
              style={{ width: `${health}%` }}
            ></div>
          </div>
        </div>

        <div className="bg-[#1e2128] rounded border border-[#2f333d] p-4">
          <div className="flex items-center justify-between mb-2">
            <span className="text-[13px] text-[#6b7280]">Armor</span>
            <i className="fas fa-shield-alt" style={{ color: '#3b82f6' }}></i>
          </div>
          <div className={`text-2xl font-semibold ${getArmorColor(armor)}`}>{armor}%</div>
          <div className="mt-2 h-1.5 bg-[#252a32] rounded-full overflow-hidden">
            <div 
              className={`h-full rounded-full ${getArmorBgColor(armor)}`}
              style={{ width: `${armor}%` }}
            ></div>
          </div>
        </div>

        <div className="bg-[#1e2128] rounded border border-[#2f333d] p-4">
          <div className="flex items-center justify-between mb-2">
            <span className="text-[13px] text-[#6b7280]">Ping</span>
            <i className="fas fa-wifi text-emerald-400"></i>
          </div>
          <div className="text-2xl font-semibold text-white">{selectedPlayer.ping || 0}ms</div>
          <div className="mt-1 text-[11px] text-[#6b7280]">
            {selectedPlayer.ping < 50 ? 'Excellent' : selectedPlayer.ping < 100 ? 'Good' : 'Poor'}
          </div>
        </div>

        <div className="bg-[#1e2128] rounded border border-[#2f333d] p-4">
          <div className="flex items-center justify-between mb-2">
            <span className="text-[13px] text-[#6b7280]">Playtime</span>
            <i className="fas fa-clock text-amber-400"></i>
          </div>
          <div className="text-2xl font-semibold text-white">
            {Math.floor((selectedPlayer.playtime || 0) / 60)}h
          </div>
          <div className="mt-1 text-[11px] text-[#6b7280]">
            {(selectedPlayer.playtime || 0) % 60}m total
          </div>
        </div>
      </div>

      {/* Main Content Grid */}
      <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
        {/* Player Needs */}
        <div className="bg-[#1e2128] rounded border border-[#2f333d] p-4">
          <div className="flex items-center justify-between mb-4">
            <h3 className="text-[14px] font-medium text-white flex items-center">
              <i className="fas fa-user-check text-[#6b7280] mr-2"></i>
              Player Needs
            </h3>
          </div>
          
          <div className="space-y-3">
            {/* Hunger */}
            <div className="bg-[#252a32] rounded p-3">
              <div className="flex items-center justify-between mb-2">
                <div className="flex items-center gap-2">
                  <i className="fas fa-utensils text-amber-400"></i>
                  <span className="text-white text-[13px]">Hunger</span>
                </div>
                <div className="flex items-center gap-2">
                  <span className="text-white font-semibold text-[13px]">{hunger}%</span>
                  <span className={`text-[11px] ${getNeedStatus(hunger, 'hunger').color}`}>
                    {getNeedStatus(hunger, 'hunger').label}
                  </span>
                </div>
              </div>
              <div className="h-2 bg-[#1e2128] rounded-full overflow-hidden">
                <div 
                  className={`h-full rounded-full bg-gradient-to-r ${getNeedColor(hunger, 'hunger')} transition-all duration-300`}
                  style={{ width: `${hunger}%` }}
                ></div>
              </div>
            </div>

            {/* Thirst */}
            <div className="bg-[#252a32] rounded p-3">
              <div className="flex items-center justify-between mb-2">
                <div className="flex items-center gap-2">
                  <i className="fas fa-tint" style={{ color: '#3b82f6' }}></i>
                  <span className="text-white text-[13px]">Thirst</span>
                </div>
                <div className="flex items-center gap-2">
                  <span className="text-white font-semibold text-[13px]">{thirst}%</span>
                  <span className={`text-[11px] ${getNeedStatus(thirst, 'thirst').color}`}>
                    {getNeedStatus(thirst, 'thirst').label}
                  </span>
                </div>
              </div>
              <div className="h-2 bg-[#1e2128] rounded-full overflow-hidden">
                <div 
                  className={`h-full rounded-full bg-gradient-to-r ${getNeedColor(thirst, 'thirst')} transition-all duration-300`}
                  style={{ width: `${thirst}%` }}
                ></div>
              </div>
            </div>

            {/* Stress */}
            <div className="bg-[#252a32] rounded p-3">
              <div className="flex items-center justify-between mb-2">
                <div className="flex items-center gap-2">
                  <i className="fas fa-brain" style={{ color: '#ef4444' }}></i>
                  <span className="text-white text-[13px]">Stress</span>
                </div>
                <div className="flex items-center gap-2">
                  <span className="text-white font-semibold text-[13px]">{stress}%</span>
                  <span className={`text-[11px] ${getNeedStatus(stress, 'stress').color}`}>
                    {getNeedStatus(stress, 'stress').label}
                  </span>
                </div>
              </div>
              <div className="h-2 bg-[#1e2128] rounded-full overflow-hidden">
                <div 
                  className={`h-full rounded-full bg-gradient-to-r ${getNeedColor(stress, 'stress')} transition-all duration-300`}
                  style={{ width: `${stress}%` }}
                ></div>
              </div>
            </div>
          </div>
        </div>

        {/* Account Information */}
        <div className="bg-[#1e2128] rounded border border-[#2f333d] p-4">
          <div className="flex items-center justify-between mb-4">
            <h3 className="text-[14px] font-medium text-white flex items-center">
              <i className="fas fa-user-clock text-[#6b7280] mr-2"></i>
              Account Details
            </h3>
          </div>
          
          <div className="space-y-2">
            <div className="bg-[#252a32] rounded p-3 flex items-center justify-between">
              <div className="flex items-center gap-3">
                <div className="w-8 h-8 rounded bg-[#1e2128] border border-[#2f333d] flex items-center justify-center">
                  <i className="fas fa-calendar text-[13px]" style={{ color: '#3b82f6' }}></i>
                </div>
                <span className="text-[#9ca3af] text-[13px]">Account Age</span>
              </div>
              <span className="text-white font-semibold text-[13px]">{stats.accountAge || 0} days</span>
            </div>

            <div className="bg-[#252a32] rounded p-3 flex items-center justify-between">
              <div className="flex items-center gap-3">
                <div className="w-8 h-8 rounded bg-[#1e2128] border border-[#2f333d] flex items-center justify-center">
                  <i className="fas fa-clock text-[#6b7280] text-[13px]"></i>
                </div>
                <span className="text-[#9ca3af] text-[13px]">Last Joined</span>
              </div>
              <span className="text-white text-[12px]">{formatDate(stats.lastJoined)}</span>
            </div>

            <div className="bg-[#252a32] rounded p-3 flex items-center justify-between">
              <div className="flex items-center gap-3">
                <div className="w-8 h-8 rounded bg-[#1e2128] border border-[#2f333d] flex items-center justify-center">
                  <i className="fas fa-exclamation-triangle text-amber-400 text-[13px]"></i>
                </div>
                <span className="text-[#9ca3af] text-[13px]">Warnings</span>
              </div>
              <span className={`font-semibold text-[13px] ${(selectedPlayer.warns || 0) > 0 ? 'text-rose-400' : 'text-emerald-400'}`}>
                {selectedPlayer.warns || (stats.warnings ? stats.warnings.length : 0)}
              </span>
            </div>

            <div className="bg-[#252a32] rounded p-3 flex items-center justify-between">
              <div className="flex items-center gap-3">
                <div className="w-8 h-8 rounded bg-[#1e2128] border border-[#2f333d] flex items-center justify-center">
                  <i className="fas fa-network-wired text-emerald-400 text-[13px]"></i>
                </div>
                <span className="text-[#9ca3af] text-[13px]">Connection</span>
              </div>
              <span className="text-white font-semibold text-[13px]">{selectedPlayer.ping || 0}ms</span>
            </div>
          </div>
        </div>
      </div>

      {/* Skills Section - If available */}
      {stats.skills && (
        <div className="bg-[#1e2128] rounded border border-[#2f333d] p-4">
          <div className="flex items-center justify-between mb-4">
            <h3 className="text-[14px] font-medium text-white flex items-center">
              <i className="fas fa-chart-line text-[#6b7280] mr-2"></i>
              Skills
            </h3>
          </div>
          
          <div className="grid grid-cols-2 md:grid-cols-4 gap-3">
            {Object.entries(stats.skills).map(([skill, value]: [string, any]) => (
              <div key={skill} className="bg-[#252a32] rounded p-3">
                <div className="flex items-center justify-between mb-2">
                  <span className="text-[#9ca3af] text-[11px] capitalize">{skill}</span>
                  <span className="text-white font-semibold text-[13px]">{value}%</span>
                </div>
                <div className="h-1.5 bg-[#1e2128] rounded-full overflow-hidden">
                  <div 
                    className="h-full rounded-full bg-[#6b7280]"
                    style={{ width: `${value}%` }}
                  ></div>
                </div>
              </div>
            ))}
          </div>
        </div>
      )}

      {/* Warning History */}
      {stats.warnings && stats.warnings.length > 0 && (
        <div className="bg-[#1e2128] rounded border border-[#2f333d] p-4">
          <div className="flex items-center justify-between mb-4">
            <h3 className="text-[14px] font-medium text-white flex items-center">
              <i className="fas fa-history text-[#6b7280] mr-2"></i>
              Recent Warnings ({stats.warnings.length})
            </h3>
          </div>
          
          <div className="grid grid-cols-1 md:grid-cols-2 gap-3">
            {stats.warnings.slice(0, 4).map((warning: any, index: number) => (
              <div key={index} className="bg-[#252a32] rounded p-3 border border-[#2f333d]">
                <div className="flex items-start justify-between mb-2">
                  <span className="text-[11px] text-rose-400 bg-rose-500/10 px-2 py-0.5 rounded">
                    Warning
                  </span>
                </div>
                <p className="text-white text-[13px] mb-2 line-clamp-2">{warning.reason}</p>
                <div className="flex items-center justify-between text-[11px] text-[#6b7280]">
                  <span>By: {warning.admin}</span>
                  <span>{formatDate(warning.date)}</span>
                </div>
              </div>
            ))}
          </div>
          
          {stats.warnings.length > 4 && (
            <div className="mt-3 text-center">
              <span className="text-[#6b7280] text-[11px]">
                +{stats.warnings.length - 4} more warnings
              </span>
            </div>
          )}
        </div>
      )}
    </div>
  );
};

export default PlayerStats;
