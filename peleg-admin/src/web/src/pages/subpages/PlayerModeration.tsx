import React from 'react';
import CustomSelect from '../../components/ui/CustomSelect';

type Player = any;

interface PlayerModerationProps {
  selectedPlayer: Player;
  playerIdentifiers: { [key: string]: string };
  moderationActiveTab: 'bans' | 'jail' | 'comserve' | 'warnings' | 'communication';
  onTabChange: (tab: 'bans' | 'jail' | 'comserve' | 'warnings' | 'communication') => void;
  banReason: string;
  setBanReason: (reason: string) => void;
  banDuration: string;
  setBanDuration: (duration: string) => void;
  banDurationType: 'minutes' | 'hours' | 'days' | 'permanent';
  setBanDurationType: (type: 'minutes' | 'hours' | 'days' | 'permanent') => void;
  onBanPlayer: () => void;
  jailReason: string;
  setJailReason: (reason: string) => void;
  jailDuration: string;
  setJailDuration: (duration: string) => void;
  jailDurationType: 'minutes' | 'hours' | 'days' | 'permanent';
  setJailDurationType: (type: 'minutes' | 'hours' | 'days' | 'permanent') => void;
  onJailPlayer: () => void;
  isJailed: boolean;
  comserveReason: string;
  setComserveReason: (reason: string) => void;
  comserveTasks: string;
  setComserveTasks: (tasks: string) => void;
  comserveApplyClothing: boolean;
  setComserveApplyClothing: (value: boolean) => void;
  onComservePlayer: () => void;
  warningReason: string;
  setWarningReason: (reason: string) => void;
  warningDuration: string;
  setWarningDuration: (duration: string) => void;
  warningDurationType: 'minutes' | 'hours' | 'days' | 'permanent';
  setWarningDurationType: (type: 'minutes' | 'hours' | 'days' | 'permanent') => void;
  onWarnPlayer: () => void;
  messageText: string;
  setMessageText: (text: string) => void;
  onSendMessage: () => void;
}

const PlayerModeration: React.FC<PlayerModerationProps> = ({
  selectedPlayer,
  playerIdentifiers,
  moderationActiveTab,
  onTabChange,
  banReason,
  setBanReason,
  banDuration,
  setBanDuration,
  banDurationType,
  setBanDurationType,
  onBanPlayer,
  jailReason,
  setJailReason,
  jailDuration,
  setJailDuration,
  jailDurationType,
  setJailDurationType,
  onJailPlayer,
  isJailed,
  comserveReason,
  setComserveReason,
  comserveTasks,
  setComserveTasks,
  comserveApplyClothing,
  setComserveApplyClothing,
  onComservePlayer,
  warningReason,
  setWarningReason,
  warningDuration,
  setWarningDuration,
  warningDurationType,
  setWarningDurationType,
  onWarnPlayer,
  messageText,
  setMessageText,
  onSendMessage
}) => {
  const trustScore = selectedPlayer?.trustScore ?? (selectedPlayer as any)?.trust_score ?? 0;
  const isComserveActive = !!(selectedPlayer as any)?.comserve?.active && ((selectedPlayer as any)?.comserve?.remaining ?? 0) > 0;
  const canSubmitComserve = !!selectedPlayer?.isOnline && (isComserveActive || !!comserveReason.trim());

  const truncateText = (text: string | undefined, maxLength: number = 12): string => {
    if (!text) return '—';
    if (text.length <= maxLength) return text;
    return text.substring(0, maxLength - 3) + '...';
  };

  // Shared UI classes - Dashboard Theme
  const card = 'bg-[#1e2128] rounded border border-[#2f333d]';
  const inner = 'bg-[#252a32]';
  const label = 'block text-[#9ca3af] text-[13px] font-medium mb-2';
  const inputBase = `${inner} w-full border border-[#2f333d] rounded py-2 px-3 text-white text-[13px] placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049]`;
  const areaBase = `${inner} w-full border border-[#2f333d] rounded py-2 px-3 text-white text-[13px] placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049] resize-none`;

  const copy = (value: unknown) => {
    const text = String(value ?? '');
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
      textArea.style.top = '-9999px';
      document.body.appendChild(textArea);
      textArea.focus();
      textArea.select();
      document.execCommand('copy');
      document.body.removeChild(textArea);
    } catch (err) {
      console.warn('Failed to copy text:', err);
    }
  };

  const tabs = [
    { key: 'bans', label: 'Bans', icon: 'fa-ban' },
    { key: 'jail', label: 'Jail', icon: 'fa-lock' },
    { key: 'comserve', label: 'Comserve', icon: 'fa-broom' },
    { key: 'warnings', label: 'Warnings', icon: 'fa-triangle-exclamation' },
    { key: 'communication', label: 'Messages', icon: 'fa-comment' }
  ] as const;

  return (
    <div className="h-full overflow-y-auto custom-scrollbar pr-1 space-y-4">
      {/* Quick Info Bar */}
      <div className={`${card} p-4`}>
        <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-3">
          {/* Name */}
          <div className={`${inner} rounded p-3`}>
            <div className="text-[#6b7280] text-[11px] mb-1">Name</div>
            <div className="flex items-center justify-between gap-2">
              <span className="text-white text-[13px] font-medium truncate" title={selectedPlayer?.name}>{selectedPlayer?.name ?? '—'}</span>
              <button onClick={() => copy(selectedPlayer?.name)} className="text-[#6b7280] hover:text-white text-[11px]">Copy</button>
            </div>
          </div>
          {/* CID */}
          <div className={`${inner} rounded p-3`}>
            <div className="text-[#6b7280] text-[11px] mb-1">CID</div>
            <div className="flex items-center justify-between gap-2">
              <span className="text-white text-[13px] font-medium truncate" title={String(selectedPlayer?.citizenid ?? '')}>{selectedPlayer?.citizenid ?? '—'}</span>
              <button onClick={() => copy(selectedPlayer?.citizenid)} className="text-[#6b7280] hover:text-white text-[11px]">Copy</button>
            </div>
          </div>
          {/* Steam */}
          <div className={`${inner} rounded p-3`}>
            <div className="text-[#6b7280] text-[11px] mb-1">Steam</div>
            <div className="flex items-center justify-between gap-2">
              <span className="text-white text-[13px] font-medium truncate" title={selectedPlayer?.identifiers?.steam || playerIdentifiers?.steam || selectedPlayer?.steam}>{truncateText(selectedPlayer?.identifiers?.steam || playerIdentifiers?.steam || selectedPlayer?.steam)}</span>
              <button onClick={() => copy(selectedPlayer?.identifiers?.steam || playerIdentifiers?.steam || selectedPlayer?.steam)} className="text-[#6b7280] hover:text-white text-[11px]">Copy</button>
            </div>
          </div>
          {/* License */}
          <div className={`${inner} rounded p-3`}>
            <div className="text-[#6b7280] text-[11px] mb-1">License</div>
            <div className="flex items-center justify-between gap-2">
              <span className="text-white text-[13px] font-medium truncate" title={selectedPlayer?.identifiers?.license || playerIdentifiers?.license || selectedPlayer?.license}>{truncateText(selectedPlayer?.identifiers?.license || playerIdentifiers?.license || selectedPlayer?.license)}</span>
              <button onClick={() => copy(selectedPlayer?.identifiers?.license || playerIdentifiers?.license || selectedPlayer?.license)} className="text-[#6b7280] hover:text-white text-[11px]">Copy</button>
            </div>
          </div>
          {/* Discord */}
          <div className={`${inner} rounded p-3`}>
            <div className="text-[#6b7280] text-[11px] mb-1">Discord</div>
            <div className="flex items-center justify-between gap-2">
              <span className="text-white text-[13px] font-medium truncate" title={selectedPlayer?.identifiers?.discord || playerIdentifiers?.discord || selectedPlayer?.discord}>{truncateText(selectedPlayer?.identifiers?.discord || playerIdentifiers?.discord || selectedPlayer?.discord)}</span>
              <button onClick={() => copy(selectedPlayer?.identifiers?.discord || playerIdentifiers?.discord || selectedPlayer?.discord)} className="text-[#6b7280] hover:text-white text-[11px]">Copy</button>
            </div>
          </div>
          {/* Ping */}
          <div className={`${inner} rounded p-3`}>
            <div className="text-[#6b7280] text-[11px] mb-1">Ping</div>
            <div className="flex items-center justify-between gap-2">
              <span className="text-white text-[13px] font-medium">{selectedPlayer?.ping ?? '—'}<span className="text-[#6b7280] text-[11px] ml-1">ms</span></span>
              <span className={`text-[11px] px-2 py-0.5 rounded ${selectedPlayer?.ping <= 90 ? 'bg-emerald-500/10 text-emerald-400' : selectedPlayer?.ping <= 140 ? 'bg-amber-500/10 text-amber-400' : 'bg-rose-500/10 text-rose-400'}`}>
                {selectedPlayer?.ping <= 90 ? 'Good' : selectedPlayer?.ping <= 140 ? 'Fair' : 'Poor'}
              </span>
            </div>
          </div>
        </div>
      </div>

      {/* Tab Selector */}
      <div className={`${card} p-2`}>
        <div className="flex flex-wrap gap-2">
          {tabs.map(t => (
            <button
              key={t.key}
              className={`flex-1 sm:flex-none px-4 py-2 rounded text-[13px] font-medium border transition-colors ${
                moderationActiveTab === t.key
                  ? 'bg-[#252a32] border-[#3a4049] text-white'
                  : 'bg-[#1e2128] border-[#2f333d] text-[#9ca3af] hover:text-white hover:bg-[#252a32]'
              }`}
              onClick={() => onTabChange(t.key)}
            >
              <i className={`fa-solid ${t.icon} mr-2 text-[#6b7280]`}></i>
              {t.label}
            </button>
          ))}
        </div>
      </div>

      {/* Content Grid */}
      <div className="grid grid-cols-12 gap-4">
        {/* LEFT: Main Card per tab */}
        <div className="col-span-12 lg:col-span-8 space-y-4">
          {moderationActiveTab === 'bans' && (
            <div className={`${card} p-4`}>
              <div className="flex items-center justify-between mb-4">
                <h3 className="text-[14px] text-white font-medium flex items-center">
                  <i className="fa-solid fa-ban mr-2 text-[#6b7280]"></i>
                  Ban Player
                </h3>
              </div>

              <div className="space-y-4">
                <div>
                  <label className={label}>Ban Reason</label>
                  <input
                    type="text"
                    className={inputBase}
                    placeholder="Enter ban reason..."
                    value={banReason}
                    onChange={(e) => setBanReason(e.target.value)}
                  />
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                  <div>
                    <label className={label}>Duration</label>
                    <input
                      type="number"
                      min="1"
                      className={inputBase}
                      value={banDuration}
                      onChange={(e) => setBanDuration(e.target.value)}
                      disabled={banDurationType === 'permanent'}
                    />
                  </div>
                  <div>
                    <label className={label}>Duration Type</label>
                    <CustomSelect
                      options={[
                        { value: 'minutes', label: 'Minutes', icon: 'fas fa-clock' },
                        { value: 'hours', label: 'Hours', icon: 'fas fa-clock' },
                        { value: 'days', label: 'Days', icon: 'fas fa-calendar-day' },
                        { value: 'permanent', label: 'Permanent', icon: 'fas fa-infinity' }
                      ]}
                      value={banDurationType}
                      onChange={(value) => setBanDurationType(value as 'minutes' | 'hours' | 'days' | 'permanent')}
                      placeholder="Select type..."
                      searchable={false}
                      size="md"
                      variant="filled"
                    />
                  </div>
                </div>

                <button
                  onClick={onBanPlayer}
                  disabled={!banReason.trim()}
                  className="w-full px-4 py-2 rounded bg-rose-500 hover:bg-rose-400 text-white transition-colors disabled:opacity-50 disabled:cursor-not-allowed text-[13px] font-medium flex items-center justify-center"
                >
                  <i className="fa-solid fa-ban mr-2"></i>
                  Ban Player
                </button>
              </div>
            </div>
          )}

          {moderationActiveTab === 'jail' && (
            <div className={`${card} p-4`}>
              <div className="flex items-center justify-between mb-4">
                <h3 className="text-[14px] text-white font-medium flex items-center">
                  <i className="fa-solid fa-lock mr-2 text-[#6b7280]"></i>
                  Admin Jail
                </h3>
              </div>

              <div className="space-y-4">
                <div>
                  <label className={label}>Jail Reason</label>
                  <input
                    type="text"
                    className={inputBase}
                    placeholder="Enter jail reason..."
                    value={jailReason}
                    onChange={(e) => setJailReason(e.target.value)}
                  />
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                  <div>
                    <label className={label}>Duration</label>
                    <input
                      type="number"
                      min="1"
                      className={inputBase}
                      value={jailDuration}
                      onChange={(e) => setJailDuration(e.target.value)}
                    />
                  </div>
                  <div>
                    <label className={label}>Duration Type</label>
                    <CustomSelect
                      options={[
                        { value: 'minutes', label: 'Minutes', icon: 'fas fa-clock' },
                        { value: 'hours', label: 'Hours', icon: 'fas fa-clock' },
                        { value: 'days', label: 'Days', icon: 'fas fa-calendar-day' },
                      ]}
                      value={jailDurationType}
                      onChange={(value) => setJailDurationType(value as 'minutes' | 'hours' | 'days' | 'permanent')}
                      placeholder="Select type..."
                      searchable={false}
                      size="md"
                      variant="filled"
                    />
                  </div>
                </div>

                <button
                  onClick={onJailPlayer}
                  disabled={!jailReason.trim()}
                  className={`w-full px-4 py-2 rounded text-white transition-colors disabled:opacity-50 disabled:cursor-not-allowed text-[13px] font-medium flex items-center justify-center ${
                    isJailed ? 'bg-amber-500 hover:bg-amber-400' : 'bg-amber-600 hover:bg-amber-500'
                  }`}
                >
                  <i className="fa-solid fa-lock mr-2"></i>
                  {isJailed ? 'Remove Admin Jail' : 'Admin Jail'}
                </button>
              </div>
            </div>
          )}

          {moderationActiveTab === 'comserve' && (
            <div className={`${card} p-4`}>
              <div className="flex items-center justify-between mb-4">
                <h3 className="text-[14px] text-white font-medium flex items-center">
                  <i className="fa-solid fa-broom mr-2 text-[#6b7280]"></i>
                  Comserve
                </h3>
              </div>

              <div className="space-y-4">
                <div>
                  <label className={label}>Reason</label>
                  <input
                    type="text"
                    className={inputBase}
                    placeholder={isComserveActive ? 'Optional removal reason...' : 'Enter comserve reason...'}
                    value={comserveReason}
                    onChange={(e) => setComserveReason(e.target.value)}
                  />
                </div>

                {!isComserveActive && (
                  <div className="space-y-3">
                    <div>
                      <label className={label}>Task Count</label>
                      <input
                        type="number"
                        min="1"
                        className={inputBase}
                        value={comserveTasks}
                        onChange={(e) => setComserveTasks(e.target.value)}
                      />
                    </div>

                    <label className="flex items-center justify-between gap-4 rounded border border-[#2f333d] bg-[#16181e] px-3 py-2 text-[13px] text-white">
                      <span className="flex items-center gap-2">
                        <i className="fa-solid fa-shirt text-[#6b7280]"></i>
                        Set Comserve Clothing
                      </span>
                      <input
                        type="checkbox"
                        checked={comserveApplyClothing}
                        onChange={(e) => setComserveApplyClothing(e.target.checked)}
                        className="h-4 w-4 accent-cyan-500"
                      />
                    </label>
                  </div>
                )}

                {!!(selectedPlayer as any)?.comserve?.active && (
                  <div className="rounded border border-cyan-500/20 bg-cyan-500/10 p-3 text-[13px] text-cyan-200">
                    Active: {(selectedPlayer as any).comserve.remaining ?? 0}/{(selectedPlayer as any).comserve.total ?? 0} tasks remaining
                    {(selectedPlayer as any).comserve.applyClothing ? ' | Clothing enabled' : ''}
                  </div>
                )}

                <button
                  onClick={onComservePlayer}
                  disabled={!canSubmitComserve}
                  className={`w-full px-4 py-2 rounded text-white transition-colors disabled:opacity-50 disabled:cursor-not-allowed text-[13px] font-medium flex items-center justify-center ${
                    isComserveActive
                      ? 'bg-rose-500 hover:bg-rose-400'
                      : 'bg-cyan-600 hover:bg-cyan-500'
                  }`}
                >
                  <i className="fa-solid fa-broom mr-2"></i>
                  {!selectedPlayer?.isOnline
                    ? 'Player Must Be Online'
                    : isComserveActive
                      ? 'Remove Comserve'
                      : 'Assign Comserve'}
                </button>
              </div>
            </div>
          )}

          {moderationActiveTab === 'warnings' && (
            <div className={`${card} p-4`}>
              <div className="flex items-center justify-between mb-4">
                <h3 className="text-[14px] text-white font-medium flex items-center">
                  <i className="fa-solid fa-triangle-exclamation mr-2 text-[#6b7280]"></i>
                  Issue Warning
                </h3>
              </div>

              <div className="space-y-4">
                <div>
                  <label className={label}>Warning Reason</label>
                  <input
                    type="text"
                    className={inputBase}
                    placeholder="Enter warning reason..."
                    value={warningReason}
                    onChange={(e) => setWarningReason(e.target.value)}
                  />
                </div>

                <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                  <div>
                    <label className={label}>Duration</label>
                    <input
                      type="number"
                      min="1"
                      className={inputBase}
                      value={warningDuration}
                      onChange={(e) => setWarningDuration(e.target.value)}
                      disabled={warningDurationType === 'permanent'}
                    />
                  </div>
                  <div>
                    <label className={label}>Duration Type</label>
                    <CustomSelect
                      options={[
                        { value: 'minutes', label: 'Minutes', icon: 'fas fa-clock' },
                        { value: 'hours', label: 'Hours', icon: 'fas fa-clock' },
                        { value: 'days', label: 'Days', icon: 'fas fa-calendar-day' },
                        { value: 'permanent', label: 'Permanent', icon: 'fas fa-infinity' }
                      ]}
                      value={warningDurationType}
                      onChange={(value) => setWarningDurationType(value as 'minutes' | 'hours' | 'days' | 'permanent')}
                      placeholder="Select type..."
                      searchable={false}
                      size="md"
                      variant="filled"
                    />
                  </div>
                </div>

                <button
                  onClick={onWarnPlayer}
                  disabled={!warningReason.trim()}
                  className="w-full px-4 py-2 rounded bg-amber-500 hover:bg-amber-400 text-white transition-colors disabled:opacity-50 disabled:cursor-not-allowed text-[13px] font-medium flex items-center justify-center"
                >
                  <i className="fa-solid fa-triangle-exclamation mr-2"></i>
                  Issue Warning
                </button>
              </div>
            </div>
          )}

          {moderationActiveTab === 'communication' && (
            <div className={`${card} p-4`}>
              <div className="flex items-center justify-between mb-4">
                <h3 className="text-[14px] text-white font-medium flex items-center">
                  <i className="fa-solid fa-comment mr-2 text-[#6b7280]"></i>
                  Send Message
                </h3>
              </div>

              <div className="space-y-4">
                <div>
                  <label className={label}>Message</label>
                  <textarea
                    rows={3}
                    className={areaBase}
                    placeholder="Enter your message..."
                    value={messageText}
                    onChange={(e) => setMessageText(e.target.value)}
                  />
                </div>

                <button
                  onClick={onSendMessage}
                  disabled={!messageText.trim()}
                  className="w-full px-4 py-2 rounded bg-white hover:bg-gray-200 text-black transition-colors disabled:opacity-50 disabled:cursor-not-allowed text-[13px] font-medium flex items-center justify-center"
                >
                  <i className="fa-solid fa-comment mr-2"></i>
                  Send Message
                </button>
              </div>
            </div>
          )}
        </div>

        {/* RIGHT: Contextual Info */}
        <div className="col-span-12 lg:col-span-4 space-y-4">
          {/* Trust Score */}
          <div className={`${card} p-4`}>
            <div className="flex items-center justify-between mb-3">
              <h4 className="text-white font-medium text-[14px] flex items-center">
                <i className="fa-solid fa-shield-check mr-2 text-[#6b7280]"></i>
                Trust Score
              </h4>
              <span className={`text-[11px] px-2 py-0.5 rounded border ${
                trustScore >= 80 ? 'bg-emerald-500/10 text-emerald-400 border-emerald-500/20' :
                trustScore >= 50 ? 'bg-amber-500/10 text-amber-400 border-amber-500/20' :
                'bg-rose-500/10 text-rose-400 border-rose-500/20'
              }`}>
                {selectedPlayer?.trustScore ?? (selectedPlayer as any)?.trust_score ?? '—'}
              </span>
            </div>
            <div className="space-y-2 text-[13px]">
              <div className="flex items-center justify-between">
                <span className="text-[#6b7280]">Reports</span>
                <span className="text-white">{selectedPlayer?.reports ?? '—'}</span>
              </div>
              <div className="flex items-center justify-between">
                <span className="text-[#6b7280]">Kicks</span>
                <span className="text-white">{selectedPlayer?.kicks ?? '—'}</span>
              </div>
              <div className="flex items-center justify-between">
                <span className="text-[#6b7280]">Playtime</span>
                <span className="text-white">{selectedPlayer?.playtime ?? '—'}<span className="text-[#6b7280] text-[11px] ml-1">hrs</span></span>
              </div>
            </div>
          </div>

          {/* Guidance */}
          <div className={`${card} p-4`}>
            <h4 className="text-white font-medium text-[14px] mb-3 flex items-center">
              <i className="fa-solid fa-info-circle mr-2 text-[#6b7280]"></i>
              Moderation Tips
            </h4>
            <ul className="text-[13px] text-[#9ca3af] space-y-2 list-disc list-inside">
              <li>Prefer warnings or jail for first-time minor infractions.</li>
              <li>Always include clear, specific reasons.</li>
              <li>Escalate progressively; document each step.</li>
            </ul>
          </div>
        </div>
      </div>
    </div>
  );
};

export default PlayerModeration;
