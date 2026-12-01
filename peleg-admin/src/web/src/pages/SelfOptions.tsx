import { isNuiMessage } from '../useNuiEvent';
import React, { useState, useEffect, useRef } from 'react';
import CustomSelect, { SelectOption } from '../components/ui/CustomSelect';
import { AdminProfile } from '../types/ui';

interface VehicleOption {
  name: string;
  model: string;
  category: string;
  icon: string;
  brand?: string;
}

interface VehicleCategory {
  id: string;
  name: string;
}

interface SelfOptionsProps {
  adminProfile?: AdminProfile | null;
}

const SelfOptions: React.FC<SelfOptionsProps> = ({ adminProfile = null }) => {
  // Admin state
  const [state, setState] = useState({
    noclip: false,
    godmode: false,
    invisible: false,
    superJump: false,
    fastRun: false,
    infiniteAmmo: false,
    noRagdoll: false,
    nightVision: false,
    thermalVision: false,
    playerName: '',
    adminLevel: 'Staff',
    health: 100,
    armor: 100,
    coords: { x: 0, y: 0, z: 0 },
    heading: 0,
  });

  // Teleport coordinates state
  const [teleportCoords, setTeleportCoords] = useState({ x: '', y: '', z: '' });

  // Vehicle section state
  const [vehicleSearch, setVehicleSearch] = useState('');
  const [vehicleCategory, setVehicleCategory] = useState('all');
  const [selectedVehicle, setSelectedVehicle] = useState<string | null>(null);
  const [showVehicleSpawner, setShowVehicleSpawner] = useState(false);
  const [spawnWithUpgrades, setSpawnWithUpgrades] = useState(false);
  const [showLicensePlateModal, setShowLicensePlateModal] = useState(false);
  const [licensePlateText, setLicensePlateText] = useState('');
  const [vehicles, setVehicles] = useState<VehicleOption[]>([]);
  const [vehicleCategories, setVehicleCategories] = useState<VehicleCategory[]>([]);
  const [isLoadingVehicles, setIsLoadingVehicles] = useState(false);
  const [currentAdminProfile, setCurrentAdminProfile] = useState<AdminProfile | null>(adminProfile);
  const [avatarLoadFailed, setAvatarLoadFailed] = useState(false);
  const vehicleSearchDebounceRef = useRef<number | null>(null);

  const profileDisplayName = (currentAdminProfile?.discordUsername || currentAdminProfile?.displayName || state.playerName || 'Admin').trim();
  const profileRank = (currentAdminProfile?.group || state.adminLevel || 'Staff').trim();
  const profileAvatar = currentAdminProfile?.discordAvatar || '';
  const profileLetter = (profileDisplayName.charAt(0) || 'A').toUpperCase();

  // Filter vehicles
  const filteredVehicles = vehicles.filter(vehicle => {
    const matchesSearch = vehicle.name.toLowerCase().includes(vehicleSearch.toLowerCase()) ||
                         vehicle.model.toLowerCase().includes(vehicleSearch.toLowerCase());
    const matchesCategory = vehicleCategory === 'all' || vehicle.category === vehicleCategory;
    return matchesSearch && matchesCategory;
  });

  // Load vehicles
  const loadVehicles = (search = '') => {
    setIsLoadingVehicles(true);
    fetch('https://peleg-admin/getAllVehicles', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({ search, limit: 40 }),
    })
    .then(response => response.json())
    .then(data => {
      if (data.status === 'ok' && data.vehicles) setVehicles(data.vehicles);
    })
    .catch(console.error)
    .finally(() => setIsLoadingVehicles(false));
  };

  // Load categories
  const loadVehicleCategories = () => {
    fetch('https://peleg-admin/getVehicleCategories', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({}),
    })
    .then(response => response.json())
    .then(data => {
      if (data.status === 'ok' && data.categories) setVehicleCategories(data.categories);
    })
    .catch(console.error);
  };

  const loadCurrentAdminProfile = async () => {
    try {
      const response = await fetch('https://peleg-admin/getCurrentAdminProfile', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify({}),
      });
      const payload = await response.json();
      if (payload?.status === 'ok' && payload.profile) {
        setCurrentAdminProfile(payload.profile as AdminProfile);
      }
    } catch {}
  };

  useEffect(() => {
    loadVehicles('');
    loadVehicleCategories();
    void loadCurrentAdminProfile();
    
    // Fetch player state
    fetch('https://peleg-admin/getPlayerState', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({}),
    })
    .then(response => response.json())
    .then(data => {
      if (data?.playerState) {
        setState(prev => ({ ...prev, ...data.playerState }));
      }
    })
    .catch(console.error);
    
    const interval = setInterval(() => {
      fetch('https://peleg-admin/getPlayerState', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify({}),
      })
      .then(response => response.json())
      .then(data => {
        if (data?.playerState) {
          setState(prev => ({ ...prev, ...data.playerState }));
        }
      })
      .catch(console.error);
    }, 5000);

    const profileInterval = setInterval(() => {
      void loadCurrentAdminProfile();
    }, 30000);
    
    return () => {
      clearInterval(interval);
      clearInterval(profileInterval);
    };
  }, []);

  useEffect(() => {
    if (adminProfile) {
      setCurrentAdminProfile(adminProfile);
    }
  }, [adminProfile]);

  useEffect(() => {
    setAvatarLoadFailed(false);
  }, [profileAvatar]);

  useEffect(() => {
    if (vehicleSearchDebounceRef.current) {
      window.clearTimeout(vehicleSearchDebounceRef.current);
    }
    vehicleSearchDebounceRef.current = window.setTimeout(() => {
      loadVehicles(vehicleSearch);
    }, 200);
  }, [vehicleSearch]);

  useEffect(() => () => {
    if (vehicleSearchDebounceRef.current) {
      window.clearTimeout(vehicleSearchDebounceRef.current);
    }
  }, []);

  // Listen for updates
  useEffect(() => {
    const handleMessage = (event: MessageEvent) => {
      if (!isNuiMessage(event)) return;
      const data = event.data;
      if (data.action === 'updateVehicleList' && data.vehicles) {
        setVehicles(data.vehicles);
        setIsLoadingVehicles(false);
      }
      if (data.action === 'updateVehicleCategories' && data.categories) {
        setVehicleCategories(data.categories);
      }
      if (data.action === 'updatePlayerState' && data.playerState) {
        setState(prev => ({ ...prev, ...data.playerState }));
      }
    };
    window.addEventListener('message', handleMessage);
    return () => window.removeEventListener('message', handleMessage);
  }, []);

  const toggleOption = (option: string) => {
    const newValue = !state[option as keyof typeof state];
    setState(prev => ({ ...prev, [option]: newValue }));
    fetch('https://peleg-admin/toggle' + option.charAt(0).toUpperCase() + option.slice(1), {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({ enabled: newValue }),
    }).catch(() => setState(prev => ({ ...prev, [option]: !newValue })));
  };

  const handleTeleport = (e: React.FormEvent) => {
    e.preventDefault();
    const x = parseFloat(teleportCoords.x);
    const y = parseFloat(teleportCoords.y);
    const z = parseFloat(teleportCoords.z);
    if (isNaN(x) || isNaN(y) || isNaN(z)) return;
    
    fetch('https://peleg-admin/teleportToCoords', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({ x, y, z }),
    })
    .then(() => {
      setState(prev => ({ ...prev, coords: { x, y, z } }));
      setTeleportCoords({ x: '', y: '', z: '' });
    })
    .catch(console.error);
  };

  const teleportToWaypoint = () => {
    fetch('https://peleg-admin/teleportToWaypoint', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({}),
    }).catch(console.error);
  };

  const healSelf = () => {
    fetch('https://peleg-admin/healPlayer', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({}),
    })
    .then(() => setState(prev => ({ ...prev, health: 100, armor: 100 })))
    .catch(console.error);
  };

  const spawnVehicle = (model: string) => {
    fetch('https://peleg-admin/spawnVehicle', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({ model, withUpgrades: spawnWithUpgrades }),
    })
    .then(() => setSelectedVehicle(model))
    .catch(console.error);
  };

  const deleteVehicle = () => {
    fetch('https://peleg-admin/deleteVehicle', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({}),
    }).catch(console.error);
  };

  const repairVehicle = () => {
    fetch('https://peleg-admin/repairVehicle', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({}),
    }).catch(console.error);
  };

  const flipVehicle = () => {
    fetch('https://peleg-admin/flipVehicle', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({}),
    }).catch(console.error);
  };

  const cleanVehicle = () => {
    fetch('https://peleg-admin/cleanVehicle', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({}),
    }).catch(console.error);
  };

  const setVehicleLicensePlate = () => {
    if (!licensePlateText.trim()) return;
    fetch('https://peleg-admin/setVehicleLicensePlate', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({ plate: licensePlateText.trim() }),
    })
    .then(() => {
      setShowLicensePlateModal(false);
      setLicensePlateText('');
    })
    .catch(console.error);
  };

  const copyCoords = () => {
    const { x, y, z } = state.coords;
    navigator.clipboard.writeText(`${x.toFixed(2)}, ${y.toFixed(2)}, ${z.toFixed(2)}`).catch(console.error);
  };

  // Category options for CustomSelect
  const categoryOptions: SelectOption[] = [
    { value: 'all', label: 'All Categories', icon: 'fas fa-list' },
    ...vehicleCategories.map(cat => ({ value: cat.id, label: cat.name, icon: 'fas fa-tag' }))
  ];

  // Admin powers data - styled like Dashboard quick actions
  const adminPowers = [
    { name: 'noclip', label: 'NoClip', desc: 'Fly through walls', icon: 'fa-ghost', iconColor: '#38bdf8', bgColor: 'rgba(56,189,248,0.2)' },
    { name: 'godmode', label: 'God Mode', desc: 'Invincibility', icon: 'fa-shield-halved', iconColor: '#34d399', bgColor: 'rgba(52,211,153,0.2)' },
    { name: 'invisible', label: 'Invisible', desc: 'Hide from players', icon: 'fa-eye-slash', iconColor: '#a78bfa', bgColor: 'rgba(167,139,250,0.2)' },
    { name: 'superJump', label: 'Super Jump', desc: 'Jump higher', icon: 'fa-person-running', iconColor: '#fbbf24', bgColor: 'rgba(251,191,36,0.2)' },
    { name: 'fastRun', label: 'Fast Run', desc: 'Run faster', icon: 'fa-bolt', iconColor: '#facc15', bgColor: 'rgba(250,204,21,0.2)' },
    { name: 'infiniteAmmo', label: 'Infinite Ammo', desc: 'Unlimited ammo', icon: 'fa-gun', iconColor: '#fb7185', bgColor: 'rgba(251,113,133,0.2)' },
    { name: 'noRagdoll', label: 'No Ragdoll', desc: 'Stay on feet', icon: 'fa-person-falling', iconColor: '#22d3ee', bgColor: 'rgba(34,211,238,0.2)' },
    { name: 'nightVision', label: 'Night Vision', desc: 'See in dark', icon: 'fa-moon', iconColor: '#a3e635', bgColor: 'rgba(163,230,53,0.2)' },
    { name: 'thermalVision', label: 'Thermal Vision', desc: 'Heat vision', icon: 'fa-temperature-high', iconColor: '#fb923c', bgColor: 'rgba(251,146,60,0.2)' },
  ];

  return (
    <div className="h-full flex flex-col p-5 gap-5 overflow-y-auto custom-scrollbar">
      {/* Header */}
      <div className="flex items-center justify-between shrink-0">
        <h1 className="text-2xl font-bold text-white">Self Options</h1>
      </div>

      {/* Player Info Stats Card */}
      <div className="grid grid-cols-1 lg:grid-cols-4 gap-4 shrink-0">
        {/* Player Profile */}
        <div className="p-4 rounded-lg bg-[#1e2128] border border-[#2f333d] flex items-center gap-4" data-no-translate>
          <div className="w-12 h-12 rounded overflow-hidden bg-gradient-to-br from-white to-gray-400 flex items-center justify-center text-black font-bold text-xl shrink-0">
            {profileAvatar && !avatarLoadFailed ? (
              <img
                src={profileAvatar}
                alt={profileDisplayName}
                className="w-full h-full object-cover"
                onError={() => setAvatarLoadFailed(true)}
              />
            ) : (
              profileLetter
            )}
          </div>
          <div className="min-w-0">
            <h2 className="text-base font-semibold text-white truncate">{profileDisplayName}</h2>
            <p className="text-xs text-[#6b7280] capitalize">{profileRank}</p>
          </div>
        </div>

        {/* Health */}
        <div className="p-4 rounded-lg bg-[#1e2128] border border-[#2f333d]">
          <div className="flex items-center justify-between mb-2">
            <span className="text-[13px] text-[#6b7280]">Health</span>
            <i className="fa-solid fa-heart text-rose-500" />
          </div>
          <div className="text-2xl font-semibold text-white">{state.health}<span className="text-[#6b7280] text-base font-normal">%</span></div>
          <div className="mt-2 h-1.5 bg-[#252a32] rounded overflow-hidden">
            <div className="h-full bg-rose-500 rounded-full transition-all" style={{ width: `${state.health}%` }}></div>
          </div>
        </div>

        {/* Armor */}
        <div className="p-4 rounded-lg bg-[#1e2128] border border-[#2f333d]">
          <div className="flex items-center justify-between mb-2">
            <span className="text-[13px] text-[#6b7280]">Armor</span>
            <i className="fa-solid fa-shield text-blue-500" />
          </div>
          <div className="text-2xl font-semibold text-white">{state.armor}<span className="text-[#6b7280] text-base font-normal">%</span></div>
          <div className="mt-2 h-1.5 bg-[#252a32] rounded overflow-hidden">
            <div className="h-full bg-blue-500 rounded-full transition-all" style={{ width: `${state.armor}%` }}></div>
          </div>
        </div>

        {/* Coordinates */}
        <div className="p-4 rounded-lg bg-[#1e2128] border border-[#2f333d]">
          <div className="flex items-center justify-between mb-2">
            <span className="text-[13px] text-[#6b7280]">Coordinates</span>
            <button onClick={copyCoords} className="text-[#6b7280] hover:text-white transition-colors">
              <i className="fa-solid fa-copy" />
            </button>
          </div>
          <div className="text-xs text-[#9ca3af] font-mono truncate">
            X: {state.coords.x.toFixed(1)}<br />
            Y: {state.coords.y.toFixed(1)}<br />
            Z: {state.coords.z.toFixed(1)}
          </div>
        </div>
      </div>

      {/* Main Content Grid */}
      <div className="grid grid-cols-1 xl:grid-cols-3 gap-4 items-start">
        {/* Admin Powers - Styled like Dashboard Quick Actions */}
        <div className="xl:col-span-2 rounded-lg bg-[#1e2128] border border-[#2f333d] p-4 flex flex-col h-fit">
          <div className="flex items-center justify-between mb-4 shrink-0">
            <h3 className="text-[14px] text-[#6b7280]">Active Self Modes</h3>
            <div className="flex items-center gap-2">
              <span className="w-1.5 h-1.5 rounded-full bg-emerald-400 animate-pulse" />
              <span className="text-[12px] text-[#6b7280]">Live</span>
            </div>
          </div>
          
          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-3 gap-3">
            {adminPowers.map(({ name, label, desc, icon, iconColor, bgColor }) => {
              const enabled = state[name as keyof typeof state] as boolean;
              return (
                <button
                  key={name}
                  onClick={() => toggleOption(name)}
                  className={`flex items-center gap-3 p-3 rounded border transition-all text-left ${
                    enabled 
                      ? 'bg-white border-white' 
                      : 'bg-[#252a32] border-[#2f333d] hover:bg-[#2a2e36] hover:border-[#3a4049]'
                  }`}
                >
                  <div 
                    className="w-10 h-10 rounded flex items-center justify-center shrink-0 transition-colors"
                    style={{ backgroundColor: enabled ? 'rgba(0,0,0,0.1)' : bgColor }}
                  >
                    <i className={`fa-solid ${icon}`} style={{ color: enabled ? '#000000' : iconColor }} />
                  </div>
                  <div className="min-w-0 flex-1">
                    <div className={`text-[13px] font-medium truncate ${enabled ? 'text-black' : 'text-white'}`}>
                      {label}
                    </div>
                    <div className={`text-[11px] truncate ${enabled ? 'text-black/60' : 'text-[#6b7280]'}`}>
                      {desc}
                    </div>
                  </div>
                  {enabled && (
                    <i className="fa-solid fa-check text-black text-xs shrink-0" />
                  )}
                </button>
              );
            })}
          </div>

        </div>

        {/* Quick Actions Sidebar */}
        <div className="rounded-lg bg-[#1e2128] border border-[#2f333d] p-4 flex flex-col self-start max-h-[298px]">
          <h3 className="text-[14px] text-[#6b7280] mb-3 shrink-0">Quick Actions</h3>
          <div className="space-y-2 pr-1 overflow-y-auto custom-scrollbar">
            <button 
              onClick={healSelf}
              className="w-full flex items-center gap-3 p-3 rounded bg-[#252a32] border border-[#2f333d] hover:bg-[#2a2e36] hover:border-[#10b981]/30 transition-all text-left group"
            >
              <div className="w-9 h-9 rounded flex items-center justify-center transition-colors" style={{ backgroundColor: 'rgba(16,185,129,0.2)' }}>
                <i className="fa-solid fa-heart-pulse" style={{ color: '#10b981' }} />
              </div>
              <div>
                <div className="text-[13px] text-white">Heal Self</div>
                <div className="text-[11px] text-[#6b7280]">Restore health & armor</div>
              </div>
            </button>

            <button 
              onClick={teleportToWaypoint}
              className="w-full flex items-center gap-3 p-3 rounded bg-[#252a32] border border-[#2f333d] hover:bg-[#2a2e36] hover:border-[#0ea5e9]/30 transition-all text-left group"
            >
              <div className="w-9 h-9 rounded flex items-center justify-center transition-colors" style={{ backgroundColor: 'rgba(14,165,233,0.2)' }}>
                <i className="fa-solid fa-location-crosshairs" style={{ color: '#0ea5e9' }} />
              </div>
              <div>
                <div className="text-[13px] text-white">Teleport to Waypoint</div>
                <div className="text-[11px] text-[#6b7280]">Go to marked location</div>
              </div>
            </button>

            <button 
              onClick={repairVehicle}
              className="w-full flex items-center gap-3 p-3 rounded bg-[#252a32] border border-[#2f333d] hover:bg-[#2a2e36] hover:border-[#3b82f6]/30 transition-all text-left group"
            >
              <div className="w-9 h-9 rounded flex items-center justify-center transition-colors" style={{ backgroundColor: 'rgba(59,130,246,0.2)' }}>
                <i className="fa-solid fa-wrench" style={{ color: '#3b82f6' }} />
              </div>
              <div>
                <div className="text-[13px] text-white">Repair Vehicle</div>
                <div className="text-[11px] text-[#6b7280]">Fix current vehicle</div>
              </div>
            </button>

            <button 
              onClick={flipVehicle}
              className="w-full flex items-center gap-3 p-3 rounded bg-[#252a32] border border-[#2f333d] hover:bg-[#2a2e36] hover:border-[#f59e0b]/30 transition-all text-left group"
            >
              <div className="w-9 h-9 rounded flex items-center justify-center transition-colors" style={{ backgroundColor: 'rgba(245,158,11,0.2)' }}>
                <i className="fa-solid fa-car-on" style={{ color: '#f59e0b' }} />
              </div>
              <div>
                <div className="text-[13px] text-white">Flip Vehicle</div>
                <div className="text-[11px] text-[#6b7280]">Reset vehicle position</div>
              </div>
            </button>

            <button 
              onClick={cleanVehicle}
              className="w-full flex items-center gap-3 p-3 rounded bg-[#252a32] border border-[#2f333d] hover:bg-[#2a2e36] hover:border-[#06b6d4]/30 transition-all text-left group"
            >
              <div className="w-9 h-9 rounded flex items-center justify-center transition-colors" style={{ backgroundColor: 'rgba(6,182,212,0.2)' }}>
                <i className="fa-solid fa-soap" style={{ color: '#06b6d4' }} />
              </div>
              <div>
                <div className="text-[13px] text-white">Clean Vehicle</div>
                <div className="text-[11px] text-[#6b7280]">Remove dirt & damage</div>
              </div>
            </button>

            <button 
              onClick={deleteVehicle}
              className="w-full flex items-center gap-3 p-3 rounded bg-[#252a32] border border-[#2f333d] hover:bg-[#f43f5e]/10 hover:border-[#f43f5e]/30 transition-all text-left group"
            >
              <div className="w-9 h-9 rounded flex items-center justify-center transition-colors" style={{ backgroundColor: 'rgba(244,63,94,0.2)' }}>
                <i className="fa-solid fa-trash-can" style={{ color: '#f43f5e' }} />
              </div>
              <div>
                <div className="text-[13px] text-white">Delete Vehicle</div>
                <div className="text-[11px] text-[#6b7280]">Remove current vehicle</div>
              </div>
            </button>

            <button 
              onClick={() => setShowLicensePlateModal(true)}
              className="w-full flex items-center gap-3 p-3 rounded bg-[#252a32] border border-[#2f333d] hover:bg-[#2a2e36] hover:border-[#8b5cf6]/30 transition-all text-left group"
            >
              <div className="w-9 h-9 rounded flex items-center justify-center transition-colors" style={{ backgroundColor: 'rgba(139,92,246,0.2)' }}>
                <i className="fa-solid fa-id-card" style={{ color: '#8b5cf6' }} />
              </div>
              <div>
                <div className="text-[13px] text-white">License Plate</div>
                <div className="text-[11px] text-[#6b7280]">Change vehicle plate</div>
              </div>
            </button>
          </div>
        </div>
      </div>

      {/* Teleport Options */}
      <div className="rounded-lg bg-[#1e2128] border border-[#2f333d] p-4 shrink-0">
        <h3 className="text-[14px] text-[#6b7280] mb-3">Teleport to Coordinates</h3>
        <form onSubmit={handleTeleport} className="flex flex-col md:flex-row gap-3">
          <div className="flex-1 grid grid-cols-3 gap-3">
            <input
              type="text"
              value={teleportCoords.x}
              onChange={(e) => setTeleportCoords({ ...teleportCoords, x: e.target.value })}
              className="w-full px-3 py-2.5 bg-[#252a32] border border-[#2f333d] rounded text-white text-sm placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049]"
              placeholder="X"
            />
            <input
              type="text"
              value={teleportCoords.y}
              onChange={(e) => setTeleportCoords({ ...teleportCoords, y: e.target.value })}
              className="w-full px-3 py-2.5 bg-[#252a32] border border-[#2f333d] rounded text-white text-sm placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049]"
              placeholder="Y"
            />
            <input
              type="text"
              value={teleportCoords.z}
              onChange={(e) => setTeleportCoords({ ...teleportCoords, z: e.target.value })}
              className="w-full px-3 py-2.5 bg-[#252a32] border border-[#2f333d] rounded text-white text-sm placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049]"
              placeholder="Z"
            />
          </div>
          <button type="submit" className="px-6 py-2.5 bg-white hover:bg-gray-200 text-black rounded transition-colors text-sm font-medium flex items-center justify-center gap-2">
            <i className="fas fa-location-crosshairs"></i>
            Teleport
          </button>
        </form>
      </div>

      {/* Vehicle Spawner */}
      <div className="rounded-lg bg-[#1e2128] border border-[#2f333d] flex flex-col shrink-0">
        <div className="px-4 py-3 border-b border-[#2f333d] flex items-center justify-between">
          <h3 className="text-[14px] text-[#6b7280]">Vehicle Spawner</h3>
          <button
            onClick={() => setShowVehicleSpawner(!showVehicleSpawner)}
            className="w-8 h-8 flex items-center justify-center rounded text-[#9ca3af] hover:text-white hover:bg-[#252a32] transition-colors"
          >
            <i className={`fas ${showVehicleSpawner ? 'fa-chevron-up' : 'fa-chevron-down'}`}></i>
          </button>
        </div>
        
        {showVehicleSpawner && (
          <div className="p-4">
            <div className="flex flex-col md:flex-row gap-3 mb-3">
              <div className="flex-1 relative">
                <input
                  type="text"
                  value={vehicleSearch}
                  onChange={(e) => setVehicleSearch(e.target.value)}
                  className="w-full px-3 py-2 pl-9 bg-[#252a32] border border-[#2f333d] rounded text-white text-sm placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049]"
                  placeholder="Search vehicles..."
                />
                <i className="fas fa-search absolute left-3 top-1/2 transform -translate-y-1/2 text-[#6b7280]"></i>
              </div>
              <div className="md:w-48">
                <CustomSelect
                  options={categoryOptions}
                  value={vehicleCategory}
                  onChange={setVehicleCategory}
                  size="sm"
                />
              </div>
            </div>
            
            <label className="flex items-center gap-2 cursor-pointer mb-3">
              <input
                type="checkbox"
                checked={spawnWithUpgrades}
                onChange={() => setSpawnWithUpgrades(!spawnWithUpgrades)}
                className="sr-only"
              />
              <div className={`relative w-9 h-5 rounded-full transition-colors ${spawnWithUpgrades ? 'bg-white' : 'bg-[#252a32]'}`}>
                <div className={`absolute w-4 h-4 rounded-full bg-[#1e2128] top-0.5 transition-transform ${spawnWithUpgrades ? 'translate-x-4' : 'translate-x-0.5'}`}></div>
              </div>
              <span className="text-sm text-[#9ca3af]">Spawn with upgrades</span>
            </label>
            
            <div className="max-h-[300px] overflow-y-auto custom-scrollbar pr-1">
              {isLoadingVehicles ? (
                <div className="text-center py-8 text-[#6b7280]">
                  <i className="fas fa-spinner fa-spin text-2xl mb-2"></i>
                  <p className="text-sm">Loading vehicles...</p>
                </div>
              ) : filteredVehicles.length === 0 ? (
                <div className="text-center py-8 text-[#6b7280]">
                  <i className="fas fa-car text-2xl mb-2"></i>
                  <p className="text-sm">No vehicles found</p>
                </div>
              ) : (
                <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-2">
                  {filteredVehicles.map(vehicle => (
                    <div
                      key={vehicle.model}
                      onClick={() => spawnVehicle(vehicle.model)}
                      className={`p-2.5 rounded border cursor-pointer transition-colors ${
                        selectedVehicle === vehicle.model ? 'bg-white/10 border-white/30' : 'bg-[#252a32] border-[#2f333d] hover:border-[#3a4049]'
                      }`}
                    >
                      <div className="flex items-center gap-2">
                        <div className={`w-8 h-8 rounded flex items-center justify-center ${selectedVehicle === vehicle.model ? 'text-white' : 'text-[#6b7280]'}`}>
                          <i className={`fas ${vehicle.icon}`}></i>
                        </div>
                        <div className="flex-1 min-w-0">
                          <div className="text-sm text-white truncate">{vehicle.name}</div>
                          <div className="text-xs text-[#6b7280] truncate">{vehicle.model}</div>
                        </div>
                      </div>
                    </div>
                  ))}
                </div>
              )}
            </div>
          </div>
        )}
      </div>

      {/* License Plate Modal */}
      {showLicensePlateModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center p-4 bg-black/80">
          <div className="w-full max-w-sm rounded bg-[#1e2128] border border-[#2f333d]">
            <div className="flex items-center justify-between px-4 py-3 border-b border-[#2f333d]">
              <span className="text-[14px] text-white">Set License Plate</span>
              <button onClick={() => setShowLicensePlateModal(false)} className="w-7 h-7 rounded flex items-center justify-center text-[#6b7280] hover:text-white hover:bg-[#2a2e36] transition-colors">
                <i className="fa-solid fa-times text-xs" />
              </button>
            </div>
            <div className="p-4">
              <p className="text-[13px] text-[#6b7280] mb-3">Enter the license plate text for your vehicle.</p>
              <input
                type="text"
                value={licensePlateText}
                onChange={(e) => setLicensePlateText(e.target.value)}
                placeholder="Enter text..."
                maxLength={8}
                className="w-full px-3 py-2.5 bg-[#252a32] border border-[#2f333d] rounded text-white text-sm placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049]"
              />
            </div>
            <div className="flex justify-end gap-2 px-4 py-3 border-t border-[#2f333d]">
              <button onClick={() => setShowLicensePlateModal(false)} className="px-4 py-2 text-[13px] rounded text-[#9ca3af] hover:text-white hover:bg-[#2a2e36] transition-colors">Cancel</button>
              <button onClick={setVehicleLicensePlate} className="px-4 py-2 text-[13px] rounded bg-white hover:bg-gray-200 text-black transition-colors">Set Plate</button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};

export default SelfOptions;
