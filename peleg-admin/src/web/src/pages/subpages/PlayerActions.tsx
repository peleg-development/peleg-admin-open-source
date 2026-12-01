import React from 'react';

interface PlayerActionsProps {
  selectedPlayer: any;
  onTeleportToPlayer: () => void;
  onBringPlayer: () => void;
  onHealPlayer: () => void;
  onSpectatePlayer: () => void;
  onFreezePlayer: () => void;
  onCuff: (action: 'cuff' | 'uncuff') => void;
  onScreenshot: () => void;
  onKill: () => void;
  onSpawnVehicle: () => void;
  onBurn: () => void;
  onSlap: () => void;
  onOpenClothing: () => void;
  onGiveFood: () => void;
  onGiveWater: () => void;
  onExplode: () => void;
  onDeleteVehicle: () => void;
  onDeleteCharacter: () => void;
}

const PlayerActions: React.FC<PlayerActionsProps> = ({
  selectedPlayer,
  onTeleportToPlayer,
  onBringPlayer,
  onHealPlayer,
  onSpectatePlayer,
  onFreezePlayer,
  onCuff,
  onScreenshot,
  onKill,
  onSpawnVehicle,
  onBurn,
  onSlap,
  onOpenClothing,
  onGiveFood,
  onGiveWater,
  onExplode,
  onDeleteVehicle,
  onDeleteCharacter
}) => {
  const isFrozen = Boolean(selectedPlayer?.frozen);
  const isOnline = selectedPlayer?.isOnline !== false;

  // Simple button component
  const ActionBtn = ({ 
    onClick, 
    icon, 
    label, 
    desc,
    variant = 'default',
    disabled = false 
  }: { 
    onClick: () => void; 
    icon: string; 
    label: string;
    desc?: string;
    variant?: 'default' | 'primary' | 'danger' | 'success' | 'warning';
    disabled?: boolean;
  }) => {
    const variants = {
      default: 'bg-[#252a32] hover:bg-[#2f333d] text-white',
      primary: 'bg-[#3b82f6] hover:bg-[#60a5fa] text-white',
      danger: 'bg-[#ef4444] hover:bg-[#f87171] text-white',
      success: 'bg-[#10b981] hover:bg-[#34d399] text-white',
      warning: 'bg-[#f59e0b] hover:bg-[#fbbf24] text-white',
    };
    
    return (
      <button
        onClick={onClick}
        disabled={disabled}
        className={`w-full p-3 rounded text-left transition-all disabled:opacity-50 disabled:cursor-not-allowed group ${variants[variant]}`}
      >
        <div className="flex items-center gap-3">
          <div className={`w-8 h-8 rounded flex items-center justify-center ${variant === 'default' ? 'bg-[#1e2128] group-hover:bg-[#252a32]' : 'bg-white/20'}`}>
            <i className={`fa-solid ${icon}`}></i>
          </div>
          <div className="flex-1 min-w-0">
            <div className="font-medium text-sm">{label}</div>
            {desc && <div className="text-[11px] opacity-70 truncate">{desc}</div>}
          </div>
        </div>
      </button>
    );
  };

  // Section header
  const Section = ({ title, icon, children }: { title: string; icon: string; children: React.ReactNode }) => (
    <div className="bg-[#1e2128] border border-[#2f333d] rounded p-4">
      <div className="flex items-center gap-2 mb-3 pb-3 border-b border-[#2f333d]">
        <i className={`fa-solid ${icon} text-[#6b7280]`}></i>
        <h3 className="font-medium text-white">{title}</h3>
      </div>
      <div className="space-y-2">
        {children}
      </div>
    </div>
  );

  return (
    <div className="h-full overflow-y-auto custom-scrollbar pr-1 space-y-4">
      {/* Status Bar */}
      <div className="flex items-center gap-3 p-3 bg-[#1e2128] border border-[#2f333d] rounded">
        <div className={`w-2 h-2 rounded-full ${isOnline ? 'bg-emerald-500' : 'bg-gray-500'}`}></div>
        <span className="text-sm text-[#9ca3af]">
          Player is <span className={isOnline ? 'text-emerald-400' : 'text-gray-400'}>{isOnline ? 'Online' : 'Offline'}</span>
          {isFrozen && <span className="ml-2 text-blue-400">(Frozen)</span>}
        </span>
      </div>

      <div className="grid grid-cols-1 lg:grid-cols-2 gap-4">
        {/* Essential Actions */}
        <Section title="Quick Actions" icon="fa-bolt">
          <div className="grid grid-cols-2 gap-2">
            <ActionBtn 
              onClick={onTeleportToPlayer} 
              icon="fa-location-arrow" 
              label="Go To" 
              desc="Teleport to player"
              variant="primary"
            />
            <ActionBtn 
              onClick={onBringPlayer} 
              icon="fa-user-plus" 
              label="Bring" 
              desc="Bring player to you"
              variant="primary"
            />
            <ActionBtn 
              onClick={onHealPlayer} 
              icon="fa-heart" 
              label="Heal" 
              desc="Restore health"
              variant="success"
            />
            <ActionBtn 
              onClick={onSpectatePlayer} 
              icon="fa-eye" 
              label="Spectate" 
              desc="Watch player"
              variant="default"
            />
            <ActionBtn 
              onClick={onFreezePlayer} 
              icon={isFrozen ? "fa-snowflake" : "fa-lock"} 
              label={isFrozen ? "Unfreeze" : "Freeze"} 
              desc={isFrozen ? "Unfreeze player" : "Freeze player in place"}
              variant={isFrozen ? "warning" : "default"}
            />
            <ActionBtn 
              onClick={onScreenshot} 
              icon="fa-camera" 
              label="Screenshot" 
              desc="Capture screen"
              variant="default"
            />
          </div>
        </Section>

        {/* Vehicle */}
        <Section title="Vehicle" icon="fa-car">
          <div className="space-y-2">
            <ActionBtn 
              onClick={onSpawnVehicle} 
              icon="fa-car" 
              label="Spawn Vehicle" 
              desc="Spawn a vehicle for player"
              variant="success"
            />
            <ActionBtn 
              onClick={onDeleteVehicle} 
              icon="fa-trash" 
              label="Delete Vehicle" 
              desc="Remove their current vehicle"
              variant="danger"
            />
          </div>
        </Section>

        {/* Player Care */}
        <Section title="Player Care" icon="fa-hand-holding-heart">
          <div className="grid grid-cols-2 gap-2">
            <ActionBtn 
              onClick={() => { onGiveFood(); onGiveWater(); }} 
              icon="fa-utensils" 
              label="Food & Water" 
              desc="Give essentials"
              variant="success"
            />
            <ActionBtn 
              onClick={onOpenClothing} 
              icon="fa-tshirt" 
              label="Clothing" 
              desc="Open wardrobe"
            />
          </div>
        </Section>

        {/* Cuff Controls */}
        <Section title="Cuffs" icon="fa-handcuffs">
          <div className="grid grid-cols-2 gap-2">
            <ActionBtn 
              onClick={() => onCuff('cuff')} 
              icon="fa-handcuffs" 
              label="Cuff" 
              desc="Restrain player"
            />
            <ActionBtn 
              onClick={() => onCuff('uncuff')} 
              icon="fa-hand-holding" 
              label="Uncuff" 
              desc="Release player"
              variant="success"
            />
          </div>
        </Section>

        {/* Fun / Troll */}
        <Section title="Fun / Effects" icon="fa-face-smile">
          <div className="grid grid-cols-2 gap-2">
            <ActionBtn 
              onClick={onSlap} 
              icon="fa-hand-middle-finger" 
              label="Slap" 
              desc="Push player"
            />
            <ActionBtn 
              onClick={onBurn} 
              icon="fa-fire" 
              label="Burn" 
              desc="Set on fire"
              variant="warning"
            />
            <ActionBtn 
              onClick={onExplode} 
              icon="fa-bomb" 
              label="Explode" 
              desc="Big boom"
              variant="danger"
            />
            <ActionBtn 
              onClick={onKill} 
              icon="fa-skull" 
              label="Kill" 
              desc="Instant death"
              variant="danger"
            />
          </div>
        </Section>

        {/* Danger Zone */}
        <Section title="Danger Zone" icon="fa-triangle-exclamation">
          <div className="space-y-2">
            <ActionBtn 
              onClick={onDeleteCharacter} 
              icon="fa-user-slash" 
              label="Delete Character" 
              desc="PERMANENT - Removes player data"
              variant="danger"
            />
          </div>
          <p className="mt-3 text-[11px] text-[#6b7280]">
            <i className="fa-solid fa-info-circle mr-1"></i>
            These actions cannot be undone. Use with caution.
          </p>
        </Section>
      </div>
    </div>
  );
};

export default PlayerActions;
