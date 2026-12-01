import React, { useState, useEffect } from 'react';
import { useNavigate, useLocation } from 'react-router-dom';
import useNuiEvent from '../useNuiEvent';
import WarningsHistoryModal from '../components/ui/WarningsHistoryModal';
import PlayerManagementModal from '../components/ui/PlayerManagementModal';
import CustomSelect from '../components/ui/CustomSelect';
import CustomModal from '../components/ui/CustomModal';
import { usePlayers } from '../contexts/PlayersContext';
import { getPlayerDisplayId, getPlayerSortId } from '../utils/playerDisplay';
import { getPlayerTargetPayload } from '../utils/playerTarget';

// Add type declaration for the FiveM window object
declare global {
  interface Window {
    invokeNative?: (action: string, data: string) => void;
  }
}

interface Player {
  id: number;
  displayId?: string | number;
  name: string;
  identifier: string;
  ping: number;
  health: number;
  armor: number;
  playtime: number; // in minutes
  warns: number;
  reports?: number; // Only for admins (answered reports)
  frozen: boolean;
  citizenid: string;
  cid?: string; // Legacy field for compatibility
  trustScore?: number; // Trust score from server
  // Additional FiveM player data
  job: string | {
    label: string;
    grade_name: string;
    name: string;
    grade: number;
  };
  cash: number;
  bank: number;
  dirty_money: number;
  money: {
    cash: number;
    bank: number;
    crypto: number;
  };
  isOnline: boolean;
  license: string;
  inventory: InventoryItem[];  // Explicitly required
  vehicles: Vehicle[];  // Explicitly required
  permissionGroup?: string;
  adminJail?: {
    endsAt: number;
    reason: string;
    admin: string;
    date: string;
  };
  stats: {
    hunger: number;
    thirst: number;
    stress: number;
    accountAge: number;
    lastJoined: string;
    warnings?: Array<{
      reason: string;
      admin: string;
      date?: string;
    }>;
    skills: {
      strength: number;
      stamina: number;
      shooting: number;
      driving: number;
      crafting: number;
      stealth: number;
      flying: number;
      swimming: number;
    }
  },
  identifiers: {
    steam?: string;
    discord?: string;
    license: string;
    ip?: string;
    xbox?: string;
    live?: string;
    fivem?: string;
  }
}

// Mock inventory item structure
interface InventoryItem {
  id: string;
  name: string;
  count: number;
  weight: number;
  type: string;
  image?: string;
  description?: string;
}

// Mock vehicle structure
interface Vehicle {
  id: number;
  model: string;
  plate: string;
  stored: boolean;
  garage?: string;
  damage?: number;
  fuel?: number;
  lastUsed?: string;
  stats: {
    speed: number;
    fuel: number;
    health: number;
  }
}

// Function to generate mock player data (only used when real data is unavailable)
function generateMockPlayers(count: number = 20): Player[] {
  return Array.from({ length: count }, (_, i) => ({
    id: i + 1,
    name: `Player ${i + 1}`,
    identifier: `steam:${Math.random().toString(36).substring(2, 15)}`,
    ping: Math.floor(Math.random() * 150),
    health: Math.floor(Math.random() * 100),
    armor: Math.floor(Math.random() * 100),
    playtime: Math.floor(Math.random() * 600),
    warns: Math.floor(Math.random() * 3),
    reports: undefined, // Only admins have reports count (answered reports)
    frozen: Math.random() > 0.8,
    citizenid: `ABC${Math.floor(Math.random() * 10000)}DEF`,
    job: Math.random() > 0.5
      ? {
          label: "Police Officer",
          grade_name: "Officer",
          name: "police",
          grade: 1,
        }
      : "Unemployed",
    cash: Math.floor(Math.random() * 100000),
    bank: Math.floor(Math.random() * 1000000),
    dirty_money: Math.floor(Math.random() * 50000),
    money: {
      cash: Math.floor(Math.random() * 100000),
      bank: Math.floor(Math.random() * 1000000),
      crypto: Math.floor(Math.random() * 100000)
    },
    isOnline: Math.random() < 0.5,
    license: `license:${Math.random().toString(36).substring(2, 15)}`,
    stats: {
      hunger: Math.floor(Math.random() * 100) + 1,
      thirst: Math.floor(Math.random() * 100) + 1,
      stress: Math.floor(Math.random() * 100) + 1,
      accountAge: Math.floor(Math.random() * 365) + 1,
      lastJoined: `${Math.floor(Math.random() * 24)} hours ago`,
      skills: {
        strength: Math.floor(Math.random() * 100) + 1,
        stamina: Math.floor(Math.random() * 100) + 1,
        shooting: Math.floor(Math.random() * 100) + 1,
        driving: Math.floor(Math.random() * 100) + 1,
        crafting: Math.floor(Math.random() * 100) + 1,
        stealth: Math.floor(Math.random() * 100) + 1,
        flying: Math.floor(Math.random() * 100) + 1,
        swimming: Math.floor(Math.random() * 100) + 1
      }
    },
    identifiers: {
      steam: `steam:${Math.random().toString(36).substring(2, 15)}`,
      license: `license:${Math.random().toString(36).substring(2, 15)}`,
      discord: `discord:${Math.random().toString(36).substring(2, 15)}`,
      ip: `ip:${Math.random().toString(36).substring(2, 15)}`,
      xbox: `xbox:${Math.random().toString(36).substring(2, 15)}`,
      live: `live:${Math.random().toString(36).substring(2, 15)}`,
      fivem: `fivem:${Math.random().toString(36).substring(2, 15)}`
    },
    inventory: Array.from({ length: Math.floor(Math.random() * 15) + 5 }, (_, j) => ({
      id: `item_${j}`,
      name: ['Bandage', 'Lockpick', 'Water', 'Bread', 'Phone', 'Radio', 'Armor', 'Weapon_Pistol', 'Ammo_Pistol', 'Money', 'Drugs', 'Burger'][Math.floor(Math.random() * 12)],
      count: Math.floor(Math.random() * 20) + 1,
      weight: Math.random() * 2,
      type: ['item', 'weapon', 'consumable'][Math.floor(Math.random() * 3)],
      description: 'Item description...'
    })),
    vehicles: Array.from({ length: Math.floor(Math.random() * 5) + 1 }, (_, j) => ({
      id: j + 1,
      model: ['Adder', 'Sultan', 'Zentorno', 'T20', 'Kuruma', 'Sanchez', 'Buffalo', 'Dominator', 'Police'][Math.floor(Math.random() * 9)],
      plate: `${String.fromCharCode(65 + Math.floor(Math.random() * 26))}${String.fromCharCode(65 + Math.floor(Math.random() * 26))}${String.fromCharCode(65 + Math.floor(Math.random() * 26))} ${Math.floor(Math.random() * 10)}${Math.floor(Math.random() * 10)}${Math.floor(Math.random() * 10)}`,
      stored: Math.random() > 0.3,
      garage: ['A', 'B', 'C', 'D', 'Police', 'Sandy', 'Paleto'][Math.floor(Math.random() * 7)],
      damage: Math.floor(Math.random() * 100),
      fuel: Math.floor(Math.random() * 100),
      lastUsed: `${Math.floor(Math.random() * 30) + 1} days ago`,
      stats: {
        speed: Math.floor(Math.random() * 100) + 100,
        fuel: Math.floor(Math.random() * 100),
        health: Math.floor(Math.random() * 100)
      }
    }))
  }));
}

// (Removed legacy useOpenFromLogs hook in favor of search prefill from Logs)




const formatPlaytime = (minutes: number): string => {
  const hours = Math.floor(minutes / 60);
  const days = Math.floor(hours / 24);
  
  if (days > 0) {
    return `${days}d ${hours % 24}h`;
  }
  
  if (hours > 0) {
    return `${hours}h ${minutes % 60}m`;
  }
  
  return `${minutes}m`;
};

const formatCurrency = (amount: number): string => {
  return new Intl.NumberFormat('en-US', {
    style: 'currency',
    currency: 'USD',
    minimumFractionDigits: 0,
    maximumFractionDigits: 0
  }).format(amount);
};

const getInitials = (name: string): string => {
  const parts = name.split(/[\s_]/);
  if (parts.length > 1) {
    return `${parts[0][0]}${parts[1][0]}`.toUpperCase();
  }
  return name.substring(0, 2).toUpperCase();
};

// Helper function to safely access player data and provide defaults
const safePlayer = (player: Player | null): Player | null => {
  if (!player) return null;
  
  return {
    ...player,
    // Convert server field names to frontend field names
    trustScore: (player as any).trust_score ?? player.trustScore ?? 100,
    citizenid: (player as any).citizenid || player.citizenid || player.cid || '',
    // Ensure all arrays have fallbacks
    inventory: Array.isArray(player.inventory) ? player.inventory : [],
    vehicles: Array.isArray(player.vehicles) ? player.vehicles : [],
    // Handle job field which might be string or object
    job: player.job || 'Unemployed',
    stats: {
      hunger: player.stats?.hunger || 0,
      thirst: player.stats?.thirst || 0,
      stress: player.stats?.stress || 0,
      accountAge: player.stats?.accountAge || 0,
      lastJoined: player.stats?.lastJoined || '',
      skills: {
        strength: player.stats?.skills?.strength || 0,
        stamina: player.stats?.skills?.stamina || 0,
        shooting: player.stats?.skills?.shooting || 0,
        driving: player.stats?.skills?.driving || 0,
        crafting: player.stats?.skills?.crafting || 0,
        stealth: player.stats?.skills?.stealth || 0,
        flying: player.stats?.skills?.flying || 0,
        swimming: player.stats?.skills?.swimming || 0,
      }
    },
    identifiers: {
      steam: player.identifiers?.steam || '',
      discord: player.identifiers?.discord || '',
      license: player.identifiers?.license || '',
      ip: player.identifiers?.ip || '',
      xbox: player.identifiers?.xbox || '',
      live: player.identifiers?.live || '',
      fivem: player.identifiers?.fivem || ''
    }
  };
};

// Helper function to format job data
const formatJob = (job: string | { label: string; grade_name: string; name: string; grade: number }): string => {
  if (typeof job === 'string') {
    return job;
  }
  return job.label ? `${job.label} (${job.grade_name})` : job.name;
};

const getSelectedPlayerTarget = (player: Player | null) => {
  if (!player) {
    return { playerId: undefined, identifier: undefined, isOffline: false };
  }

  return getPlayerTargetPayload(player as Parameters<typeof getPlayerTargetPayload>[0]);
};

const Players: React.FC = () => {
  const navigate = useNavigate();
  const location = useLocation();
  const { players, setPlayers, selectedPlayer, setSelectedPlayer, handlePlayerAction } = usePlayers();
  const [searchTerm, setSearchTerm] = useState('');
  const [isLoading, setIsLoading] = useState(true);
  const [sortConfig, setSortConfig] = useState<{
    key: keyof Player;
    direction: 'ascending' | 'descending';
  }>({ key: 'id', direction: 'ascending' });
  
  // Modal states (keeping only the ones still used)
  const [showBanModal, setShowBanModal] = useState(false);
  const [showWarnModal, setShowWarnModal] = useState(false);
  const [showJailModal, setShowJailModal] = useState(false);
  const [jailDuration, setJailDuration] = useState('1');
  const [jailDurationType, setJailDurationType] = useState<'minutes' | 'hours' | 'days' | 'permanent'>('hours');
  const [jailReason, setJailReason] = useState('');
  const [isJailed, setIsJailed] = useState(false);
  const [showMessageModal, setShowMessageModal] = useState(false);
  const [showInventoryModal, setShowInventoryModal] = useState(false);
  const [showVehiclesModal, setShowVehiclesModal] = useState(false);
  const [showStatsModal, setShowStatsModal] = useState(false);
  const [showSpawnVehicleModal, setShowSpawnVehicleModal] = useState(false);
  const [showConfirmDeleteVehicleModal, setShowConfirmDeleteVehicleModal] = useState(false);
  const [vehicleToDelete, setVehicleToDelete] = useState<Vehicle | null>(null);
  const [vehicleModel, setVehicleModel] = useState('');
  const [showConfirmImpoundModal, setShowConfirmImpoundModal] = useState(false);
  const [vehicleToImpound, setVehicleToImpound] = useState<null | { model: string, plate: string }>(null);
  const [showHistoryModal, setShowHistoryModal] = useState(false);
  const [showPlayerManagementModal, setShowPlayerManagementModal] = useState(false);
  const [playerHistory, setPlayerHistory] = useState<{
    warnings: any[];
    bans: any[];
    kicks: any[];
    adminJail?: {
      active?: any;
      history?: any[];
    };
    comserve?: {
      active?: any;
      history?: any[];
    };
  }>({
    warnings: [],
    bans: [],
    kicks: [],
    adminJail: { active: null, history: [] },
    comserve: { active: null, history: [] }
  });

  const handleRemoveWarning = (warningIndex: number) => {
    if (!selectedPlayer) return;

    fetch('https://peleg-admin/removeWarning', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json; charset=UTF-8',
      },
      body: JSON.stringify({
        playerId: selectedPlayer.id,
        warningIndex: warningIndex
      })
    }).then(() => {
      // Refresh player history after removing warning
      if (showHistoryModal) {
        fetch('https://peleg-admin/getPlayerHistory', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: JSON.stringify({
            playerId: selectedPlayer.id
          })
        }).catch(err => {
          console.error('Error refreshing history after removing warning:', err);
        });
      }
    }).catch(err => {
      console.error('Error removing warning:', err);
    });
  };

  // Handle search term from console navigation
  useEffect(() => {
    if (location.state?.searchTerm) {
      setSearchTerm(location.state.searchTerm);
    }
  }, [location.state]);

  // (Removed legacy deep-link helpers; we now only prefill search from Logs)

  // Prefill search from Logs
  useEffect(() => {
    const handler = () => {
      try {
        const query = sessionStorage.getItem('pendingPlayerSearch') || '';
        if (query) {
          setSearchTerm(query);
          sessionStorage.removeItem('pendingPlayerSearch');
        }
      } catch {}
    };
    // @ts-ignore
    window.addEventListener('prefillPlayersSearchFromLogs', handler as any);
    return () => {
      // @ts-ignore
      window.removeEventListener('prefillPlayersSearchFromLogs', handler as any);
    };
  }, []);

  const handleRemoveBan = (banIndex: number) => {
    if (!selectedPlayer) return;

    fetch('https://peleg-admin/removeBan', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json; charset=UTF-8',
      },
      body: JSON.stringify({
        playerId: selectedPlayer.id,
        banIndex: banIndex
      })
    }).then(() => {
      // Refresh player history after removing ban
      if (showHistoryModal) {
        fetch('https://peleg-admin/getPlayerHistory', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: JSON.stringify({
            playerId: selectedPlayer.id
          })
        }).catch(err => {
          console.error('Error refreshing history after removing ban:', err);
        });
      }
    }).catch(err => {
      console.error('Error removing ban:', err);
    });
  };
  
  // Form values
  const [banReason, setBanReason] = useState('');
  const [banDuration, setBanDuration] = useState('');
  const [banDurationType, setBanDurationType] = useState<'hours' | 'days' | 'weeks' | 'months' | 'permanent'>('days');
  const [warnReason, setWarnReason] = useState('');
  const [warnDuration, setWarnDuration] = useState('');
  const [warnDurationType, setWarnDurationType] = useState<'minutes' | 'hours' | 'days' | 'permanent'>('hours');
  const [playerMessage, setPlayerMessage] = useState('');
  
  // Server info state
  const [maxPlayers, setMaxPlayers] = useState(64);
  
  // ESC key handler for modals
  useEffect(() => {
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        // Check if any modals are open
        const hasOpenModals = showBanModal || showWarnModal || 
                             showMessageModal || showInventoryModal || showVehiclesModal || 
                             showStatsModal || showSpawnVehicleModal || 
                             showConfirmDeleteVehicleModal;
        
        if (hasOpenModals) {
          // Prevent the default behavior and stop propagation
          e.preventDefault();
          e.stopPropagation();
          
          // Close modals in a specific order
          if (showBanModal) {
            setShowBanModal(false);
          } else if (showWarnModal) {
            setShowWarnModal(false);
          } else if (showMessageModal) {
            setShowMessageModal(false);
          } else if (showInventoryModal) {
            setShowInventoryModal(false);
          } else if (showVehiclesModal) {
            setShowVehiclesModal(false);
          } else if (showStatsModal) {
            setShowStatsModal(false);
          } else if (showSpawnVehicleModal) {
            setShowSpawnVehicleModal(false);
          } else if (showConfirmDeleteVehicleModal) {
            setShowConfirmDeleteVehicleModal(false);
          }
        }
        // If no modals are open, let the default ESC behavior happen (close NUI)
      }
    };

    window.addEventListener('keydown', handleKeyDown);
    return () => {
      window.removeEventListener('keydown', handleKeyDown);
    };
  }, [
    showBanModal, 
    showWarnModal, 
    showMessageModal, 
    showInventoryModal, 
    showVehiclesModal, 
    showStatsModal, 
    showSpawnVehicleModal,
    showConfirmDeleteVehicleModal
  ]);
  
  // Close all modals
  const closeAllModals = () => {
    // Player management is now handled by navigation
    setShowBanModal(false);
    setShowWarnModal(false);
    setShowMessageModal(false);
    setShowInventoryModal(false);
    setShowVehiclesModal(false);
    setShowStatsModal(false);
    setShowSpawnVehicleModal(false);
    setShowConfirmDeleteVehicleModal(false);
  };

  // Interface for player data sent from the server
  interface PlayerResponse {
    players?: Player[];
    serverInfo?: {
      maxPlayers?: number;
      players?: number;
      uptime?: string;
    };
  }

  interface InventoryResponse {
    inventory?: InventoryItem[];
    playerId?: number;
    playerName?: string;
  }

  interface VehicleResponse {
    playerId?: number;
    playerName?: string;
    vehicles?: Vehicle[];
  }

  // NUI Event Listeners
  useNuiEvent<PlayerResponse>('updatePlayerList', (data) => {
    // Make sure players is an array before setting state
    if (Array.isArray(data?.players)) {
      setPlayers(data.players);
    } else {
      console.error('Received invalid players data:', data);
      // Fall back to empty array to prevent errors
      setPlayers([]);
    }
    setIsLoading(false);
  });

  // Handle player data update from server
  useNuiEvent<{player: Player}>('updatePlayerData', (data) => {
    if (data?.player) {
      // Debug: Log the received player data
      
      // Update the selected player with the complete data
      setSelectedPlayer(safePlayer(data.player));
      setIsJailed(!!(data.player as any).adminJail && !!(data.player as any).adminJail.endsAt && (Date.now()/1000) < (data.player as any).adminJail.endsAt);
      // If coming from Logs deep-link, open the main player modal (not management)
      const pendingRaw = sessionStorage.getItem('pendingLogOpen');
      if (pendingRaw) {
        try {
          const pending = JSON.parse(pendingRaw);
          if (pending && pending.forwarded) {
            sessionStorage.removeItem('pendingLogOpen');
          }
        } catch {}
      }
      // Player management is now handled by navigation to PlayerManagement page
    }
  });

  useNuiEvent<InventoryResponse>('updatePlayerInventory', (data) => {
    // Check all required properties exist
    if (selectedPlayer && data?.playerId === selectedPlayer.id) {
      setSelectedPlayer((prev: Player | null) => {
        if (!prev) return null;
        
        // Ensure inventory is properly handled
        const inventory = Array.isArray(data?.inventory) ? data.inventory : [];
        
        return safePlayer({
          ...prev,
          inventory
        });
      });
    }
  });

  useNuiEvent<VehicleResponse>('updatePlayerVehicles', (data) => {
    // Check all required properties exist
    if (selectedPlayer && data?.playerId === selectedPlayer.id) {
      setSelectedPlayer((prev: Player | null) => {
        if (!prev) return null;
        
        // Ensure vehicles is properly handled
        const vehicles = Array.isArray(data?.vehicles) ? data.vehicles : [];
        
        return safePlayer({
          ...prev,
          vehicles: vehicles
        });
      });
      
      // Automatically open vehicles modal if it's not already open
      if (!showVehiclesModal) {
        setShowVehiclesModal(true);
      }
    }
  });

  useNuiEvent<PlayerResponse>('updateServerInfo', (data) => {
    if (data?.serverInfo && typeof data.serverInfo.maxPlayers === 'number') {
      setMaxPlayers(data.serverInfo.maxPlayers);
    }
  });

  useEffect(() => {
    if (typeof window.invokeNative !== 'function') return;

    fetch('https://peleg-admin/refreshServerStats', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json; charset=UTF-8',
      },
      body: JSON.stringify({})
    }).catch(err => {
      console.error('Error fetching server stats:', err);
    });
  }, []);

  useNuiEvent<any>('updatePlayerHistory', (data) => {
    if (data?.history) {
      setPlayerHistory(data.history);
    }
  });

  useNuiEvent<any>('refreshPlayerHistory', (data) => {
    if (data?.playerId && selectedPlayer && data.playerId === selectedPlayer.id) {
      // Fetch updated history
      fetch('https://peleg-admin/getPlayerHistory', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({
          playerId: selectedPlayer.id
        })
      }).catch(err => {
        console.error('Error refreshing player history:', err);
      });
    }
  });

  // Fetch players data
  useEffect(() => {
    const fetchPlayers = (search = "", showLoading = true) => {
      if (showLoading) {
        setIsLoading(true);
      }
      
      // Check if we're in FiveM environment
      if (typeof window.invokeNative === 'function') {
        // Request player data from Lua backend
        fetch('https://peleg-admin/refreshOnlinePlayers', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: JSON.stringify({ search: search })
        }).catch(err => {
          console.error('Error fetching players:', err);
          // Fallback to mock data if fetch fails
          setTimeout(() => {
            setPlayers(generateMockPlayers(32));
            if (showLoading) {
              setIsLoading(false);
            }
          }, 500);
        });
      } else {
        // For development outside FiveM
        setTimeout(() => {
          setPlayers(generateMockPlayers(32));
          if (showLoading) {
            setIsLoading(false);
          }
        }, 500);
      }
    };

    // Initial load with loading animation
    fetchPlayers(searchTerm, true);
    
    // Poll for updates only if not searching (without loading animation)
    let interval: NodeJS.Timeout | undefined;
    if (!searchTerm) {
      interval = setInterval(() => fetchPlayers(searchTerm, false), 10000);
    }
    
    return () => {
      if (interval) clearInterval(interval);
    };
  }, [searchTerm]);

  // Refresh player data manually
  const handleRefreshPlayers = () => {
    setIsLoading(true);
    if (typeof window.invokeNative === 'function') {
      fetch('https://peleg-admin/refreshOnlinePlayers', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({})
      }).catch(err => {
        console.error('Error refreshing players:', err);
        setIsLoading(false);
      });

      fetch('https://peleg-admin/refreshServerStats', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({})
      }).catch(err => {
        console.error('Error refreshing server stats:', err);
      });
    } else {
      setTimeout(() => {
        setPlayers(generateMockPlayers(32));
        setIsLoading(false);
      }, 500);
    }
  };

  // Sort players
  const sortedPlayers = players && players.length > 0
    ? [...players].sort((a, b) => {
        if (!a || !b) return 0;

        const getComparableValue = (player: Player) => {
          if (sortConfig.key === 'id') {
            return getPlayerSortId(player);
          }

          const value = (player as any)[sortConfig.key];
          return typeof value === 'string' ? value.toLowerCase() : value;
        };

        const aValue = getComparableValue(a);
        const bValue = getComparableValue(b);
        
        // Handle undefined values for optional properties like reports
        if (aValue === undefined && bValue === undefined) return 0;
        if (aValue === undefined) return sortConfig.direction === 'ascending' ? -1 : 1;
        if (bValue === undefined) return sortConfig.direction === 'ascending' ? 1 : -1;
        
        if (aValue < bValue) {
          return sortConfig.direction === 'ascending' ? -1 : 1;
        }
        if (aValue > bValue) {
          return sortConfig.direction === 'ascending' ? 1 : -1;
        }
        return 0;
      })
    : [];

  // Use sorted players directly since filtering is now done server-side
  const filteredPlayers = sortedPlayers;

  // Request sort
  const requestSort = (key: keyof Player) => {
    let direction: 'ascending' | 'descending' = 'ascending';
    if (sortConfig.key === key && sortConfig.direction === 'ascending') {
      direction = 'descending';
    }
    setSortConfig({ key, direction });
  };

  // Helper function to format player data for display
  const formatPlayerData = (player: Player) => {
    const isOffline = player.isOnline === false;
    
    return {
      ...player,
      // For offline players, show "-" for ping and health
      ping: isOffline ? "-" : (player.ping || 0),
      health: isOffline ? "-" : (player.health || 100),
      // Display the framework-facing ID for offline entries instead of the internal synthetic key.
      id: getPlayerDisplayId(player),
      // Ensure money values are properly formatted
      cash: isNaN(player.cash) ? 0 : (player.cash || 0),
      bank: isNaN(player.bank) ? 0 : (player.bank || 0),
      dirty_money: isNaN(player.dirty_money) ? 0 : (player.dirty_money || 0),
      money: {
        cash: isNaN(player.money?.cash) ? 0 : (player.money?.cash || 0),
        bank: isNaN(player.money?.bank) ? 0 : (player.money?.bank || 0),
        crypto: isNaN(player.money?.crypto) ? 0 : (player.money?.crypto || 0)
      }
    };
  };

  // Handle player selection - navigate to player management page
  const handlePlayerClick = (player: Player) => {
    // Ensure player has required arrays initialized
    const safePlayerData = {
      ...player,
      inventory: Array.isArray(player.inventory) ? player.inventory : [],
      vehicles: Array.isArray(player.vehicles) ? player.vehicles : []
    };
    setSelectedPlayer(safePlayer(safePlayerData));
    
    // Navigate to player management page
    navigate(`/players/${player.id}`);
    
    const target = getSelectedPlayerTarget(player);
    
    fetch('https://peleg-admin/getPlayerData', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json; charset=UTF-8',
      },
      body: JSON.stringify({
        playerId: target.isOffline ? undefined : target.playerId,
        identifier: target.identifier
      })
    }).catch(err => {
      console.error('Error fetching player data:', err);
    });
  };

  const selectedPlayerDisplayId = selectedPlayer ? getPlayerDisplayId(selectedPlayer) : 'N/A';

  // Player actions that communicate with Lua backend


  const handleBanPlayer = () => {
    if (!selectedPlayer) return;

    // Convert duration to hours for server
    let durationHours = 0;
    if (banDurationType !== 'permanent') {
      const duration = parseInt(banDuration) || 1;
      switch (banDurationType) {
        case 'hours':
          durationHours = duration;
          break;
        case 'days':
          durationHours = duration * 24;
          break;
        case 'weeks':
          durationHours = duration * 24 * 7;
          break;
        case 'months':
          durationHours = duration * 24 * 30;
          break;
      }
    }

    const identifier = selectedPlayer.identifiers?.license
      || selectedPlayer.license
      || selectedPlayer.citizenid
      || (selectedPlayer as any).identifier;

    fetch('https://peleg-admin/banPlayer', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json; charset=UTF-8',
      },
      body: JSON.stringify({
        identifier,
        playerId: selectedPlayer.id,
        reason: banReason,
        duration: durationHours,
        identifiers: selectedPlayer.identifiers || {}
      })
    }).catch(err => {
      console.error('Error banning player:', err);
    });

    closeAllModals();
    setBanReason('');
    setBanDuration('');
  };

  const handleWarnPlayer = () => {
    if (!selectedPlayer) return;

    fetch('https://peleg-admin/warnPlayer', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json; charset=UTF-8',
      },
      body: JSON.stringify({
        playerId: selectedPlayer.id,
        reason: warnReason,
        duration: warnDurationType === 'permanent' ? 0 : parseInt(warnDuration),
        durationType: warnDurationType
      })
    }).then(() => {
      // Refresh player history after warning
      if (showHistoryModal) {
        fetch('https://peleg-admin/getPlayerHistory', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: JSON.stringify({
            playerId: selectedPlayer.id
          })
        }).catch(err => {
          console.error('Error refreshing history after warning:', err);
        });
      }
    }).catch(err => {
      console.error('Error warning player:', err);
    });

    closeAllModals();
    setWarnReason('');
    setWarnDuration('');
  };

  const handleSendMessage = () => {
    if (!selectedPlayer) return;

    fetch('https://peleg-admin/sendMessage', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json; charset=UTF-8',
      },
      body: JSON.stringify({
        playerId: selectedPlayer.id,
        message: playerMessage
      })
    }).catch(err => {
      console.error('Error sending message:', err);
    });

    closeAllModals();
    setPlayerMessage('');
  };



  // removed unused handleOpenInventory (replaced by openPlayerInventory)



  const getPingColorClass = (ping: number | string) => {
    if (ping === "-") return 'text-[#6b7280]';
    const pingNum = typeof ping === 'string' ? parseInt(ping) : ping;
    if (pingNum < 50) return 'text-emerald-400';
    if (pingNum < 100) return 'text-amber-400';
    return 'text-rose-400';
  };






  // Add these handler functions for vehicle operations
  const handleGiveVehicleKeys = (vehicle: Vehicle) => {
    if (!selectedPlayer) return;
    
    fetch('https://peleg-admin/giveVehicleKeys', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json; charset=UTF-8',
      },
      body: JSON.stringify({
        playerId: selectedPlayer.id,
        vehiclePlate: vehicle.plate
      })
    }).catch(err => {
      console.error('Error giving vehicle keys:', err);
    });
  };
  
  const handleDeleteVehicle = (vehicle: Vehicle) => {
    // Set the vehicle to delete and show confirmation modal
    setVehicleToDelete(vehicle);
    setShowConfirmDeleteVehicleModal(true);
  };
  
  const confirmDeleteVehicle = async () => {
    if (!selectedPlayer || !vehicleToDelete) return;
    const target = getSelectedPlayerTarget(selectedPlayer);

    setShowConfirmDeleteVehicleModal(false);
    setVehicleToDelete(null);

    try {
      const response = await fetch('https://peleg-admin/deletePlayerVehicle', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({
          playerId: target.playerId,
          plate: vehicleToDelete.plate,
          isOffline: target.isOffline,
          identifier: target.identifier
        })
      });

      const data = await response.json();
      if (data.status !== 'ok') {
        return;
      }

      setSelectedPlayer((prevPlayer: Player | null) => {
        if (!prevPlayer) return null;
        return {
          ...prevPlayer,
          vehicles: prevPlayer.vehicles.filter((v: Vehicle) => v.id !== vehicleToDelete.id)
        };
      });
    } catch (err) {
      console.error('Error deleting vehicle:', err);
    }
  };
  
  const handleSpawnVehicle = async () => {
    if (!selectedPlayer || !vehicleModel.trim()) return;
    const target = getSelectedPlayerTarget(selectedPlayer);
    
    try {
      const response = await fetch('https://peleg-admin/addPlayerVehicle', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({
          playerId: target.playerId,
          isOffline: target.isOffline,
          identifier: target.identifier,
          model: vehicleModel.trim()
        })
      });

      const data = await response.json();
      if (data.status !== 'ok') {
        return;
      }

      const generatedPlate = typeof data.plate === 'string' && data.plate.trim() !== ''
        ? data.plate.trim()
        : `TEMP${Math.floor(Math.random() * 10000).toString().padStart(4, '0')}`;
      setSelectedPlayer((prevPlayer: Player | null) => {
        if (!prevPlayer) return null;

        const newVehicle = {
          id: Date.now(),
          model: vehicleModel.trim(),
          plate: generatedPlate,
          stored: true,
          garage: 'Unknown',
          stats: {
            speed: 0,
            fuel: 100,
            health: 100
          }
        };

        return {
          ...prevPlayer,
          vehicles: [...prevPlayer.vehicles, newVehicle]
        };
      });

      setVehicleModel('');
      setShowSpawnVehicleModal(false);
    } catch (err) {
      console.error('Error spawning vehicle:', err);
    }
  };

  const handleImpoundVehicle = () => {
    if (!selectedPlayer) return;
    
    // Set generic values for the impound confirmation
    setVehicleToImpound({
      model: "Current Vehicle",
      plate: "Unknown"
    });
    setShowConfirmImpoundModal(true);
  };
  
  const confirmImpoundVehicle = () => {
    if (!selectedPlayer) return;
    
    // Send request to delete/impound the current vehicle
    fetch('https://peleg-admin/deleteVehicle', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json; charset=UTF-8',
      },
      body: JSON.stringify({
        playerId: selectedPlayer.id,
        vehicleId: 0, // Not used for current vehicle
        vehiclePlate: vehicleToImpound?.plate || '',
        deleteEntity: true // Add this flag for deleteEntity
      })
    }).catch(err => {
      console.error('Error impounding vehicle:', err);
    });
    
    // We don't update the UI here since we're deleting the current vehicle,
    // not one from the player's inventory list
    
    // Close the confirmation modal
    setShowConfirmImpoundModal(false);
    setVehicleToImpound(null);
  };

  // Register NUI event handler for player data refresh
  useNuiEvent('refreshPlayerData', (data: Player) => {
    // Find the player in the list and update it
    setPlayers((prevPlayers: Player[]) => {
      const updatedPlayers = [...prevPlayers];
      const playerIndex = updatedPlayers.findIndex(p => p.id === data.id);
      
      if (playerIndex !== -1) {
        // Ensure warnings data is preserved
        if (data.stats?.warnings) {
          updatedPlayers[playerIndex] = {
            ...updatedPlayers[playerIndex],
            ...data,
            stats: {
              ...data.stats,
              warnings: data.stats.warnings
            }
          };
        } else {
          updatedPlayers[playerIndex] = {
            ...updatedPlayers[playerIndex],
            ...data
          };
        }
      }
      
      return updatedPlayers;
    });
    
    // If this is the currently selected player, update that too
    if (selectedPlayer && selectedPlayer.id === data.id) {
      // Ensure warnings data is preserved
      if (data.stats?.warnings) {
        setSelectedPlayer({
          ...selectedPlayer,
          ...data,
          stats: {
            ...data.stats,
            warnings: data.stats.warnings
          }
        });
      } else {
        setSelectedPlayer({
          ...selectedPlayer,
          ...data
        });
      }
    }
  });

  return (
    <div className="p-4 h-full flex flex-col overflow-y-auto custom-scrollbar">
      <div className="flex flex-col sm:flex-row justify-between items-start sm:items-center mb-4 gap-3">
        <div>
          <h2 className="text-lg font-semibold text-white">Player Management</h2>
          <p className="text-xs text-[#6b7280] mt-0.5">View and manage server players</p>
        </div>
        
        <div className="flex flex-col sm:flex-row gap-2">
          <div className="relative">
            <input
              type="text"
              className="py-1.5 pl-9 pr-4 w-full sm:w-64 rounded bg-[#252a32] border border-[#2f333d] focus:border-[#3a4049] transition-all text-[13px] text-white placeholder:text-[#6b7280] outline-none"
              placeholder="Search players (min 3 chars)..."
              value={searchTerm}
              onChange={(e) => setSearchTerm(e.target.value)}
            />
            <i className="fa-solid fa-search absolute left-3 top-2 text-[#6b7280] text-xs"></i>
            {searchTerm.length > 0 && searchTerm.length < 3 && (
              <div className="absolute top-full left-0 mt-1 text-[10px] text-amber-500">
                Minimum 3 characters required
              </div>
            )}
          </div>
          
          <button 
            className="bg-white hover:bg-[#d1d5db] text-[#1e2128] px-3 py-1.5 rounded text-[13px] font-medium flex items-center transition-colors"
            onClick={handleRefreshPlayers}
          >
            <i className="fa-solid fa-rotate mr-1.5 text-xs"></i>
            Refresh
          </button>
        </div>
      </div>
      
      {isLoading ? (
        <div className="flex justify-center py-20">
          <div className="flex flex-col items-center gap-3">
            <div className="animate-spin text-white">
              <i className="fas fa-circle-notch text-2xl"></i>
            </div>
            <p className="text-[#6b7280] text-sm">Loading players...</p>
          </div>
        </div>
      ) : (
        <>
          {/* Player Count Stats */}
          <div className="grid grid-cols-2 md:grid-cols-4 gap-3 mb-4">
            <div className="p-3 rounded border border-[#2f333d] bg-[#1e2128]">
              <div className="flex items-center">
                <div className="w-9 h-9 rounded bg-emerald-500/20 flex items-center justify-center mr-3">
                  <i className="fa-solid fa-users text-emerald-400 text-sm"></i>
                </div>
                <div>
                  <h3 className="text-[#6b7280] text-[11px] font-medium uppercase">Online</h3>
                  <div className="flex items-baseline">
                    <span className="text-white text-lg font-semibold mr-1">{players.filter(p => p.isOnline !== false).length}</span>
                    <span className="text-[#6b7280] text-xs">/ {maxPlayers}</span>
                  </div>
                </div>
              </div>
            </div>
            
            <div className="p-3 rounded border border-[#2f333d] bg-[#1e2128]">
              <div className="flex items-center">
                <div className="w-9 h-9 rounded bg-amber-500 flex items-center justify-center mr-3">
                  <i className="fa-solid fa-bolt text-white text-sm"></i>
                </div>
                <div>
                  <h3 className="text-[#6b7280] text-[11px] font-medium uppercase">High Ping</h3>
                  <div className="flex items-baseline">
                    <span className="text-white text-lg font-semibold">{players.filter(p => p.ping > 100).length}</span>
                  </div>
                </div>
              </div>
            </div>
            
            <div className="p-3 rounded border border-[#2f333d] bg-[#1e2128]">
              <div className="flex items-center">
                <div className="w-9 h-9 rounded bg-rose-500 flex items-center justify-center mr-3">
                  <i className="fa-solid fa-triangle-exclamation text-white text-sm"></i>
                </div>
                <div>
                  <h3 className="text-[#6b7280] text-[11px] font-medium uppercase">Warned</h3>
                  <div className="flex items-baseline">
                    <span className="text-white text-lg font-semibold">{players.filter(p => p.warns > 0).length}</span>
                  </div>
                </div>
              </div>
            </div>
            
            <div className="p-3 rounded border border-[#2f333d] bg-[#1e2128]">
              <div className="flex items-center">
                <div className="w-9 h-9 rounded bg-emerald-500 flex items-center justify-center mr-3">
                  <i className="fa-solid fa-clock text-white text-sm"></i>
                </div>
                <div>
                  <h3 className="text-[#6b7280] text-[11px] font-medium uppercase">Avg Playtime</h3>
                  <div className="flex items-baseline">
                    <span className="text-white text-base font-semibold">
                      {formatPlaytime(Math.floor(players.reduce((acc, p) => acc + p.playtime, 0) / Math.max(1, players.length)))}
                    </span>
                  </div>
                </div>
              </div>
            </div>
          </div>
          
          {/* Search Status Message */}
          {searchTerm && searchTerm.length >= 3 && (
            <div className="mb-3 p-2.5 bg-[#252a32] border border-[#2f333d] rounded">
              <div className="flex items-center justify-between">
                <div className="flex items-center">
                  <i className="fa-solid fa-search text-white mr-2 text-xs"></i>
                  <span className="text-[#9ca3af] text-[13px]">
                    Searching for: <span className="text-white font-medium">"{searchTerm}"</span>
                  </span>
                </div>
                <button
                  className="text-white hover:text-[#d1d5db] text-[13px]"
                  onClick={() => setSearchTerm('')}
                >
                  <i className="fa-solid fa-xmark mr-1"></i>
                  Clear
                </button>
              </div>
            </div>
          )}
          
          {/* Search Guidance Message */}
          {searchTerm && searchTerm.length > 0 && searchTerm.length < 3 && (
            <div className="mb-3 p-2.5 bg-[#252a32] border border-amber-500/30 rounded">
              <div className="flex items-center">
                <i className="fa-solid fa-info-circle text-amber-500 mr-2 text-xs"></i>
                <span className="text-amber-300 text-[13px]">
                  Type at least 3 characters to search
                </span>
              </div>
            </div>
          )}
          
          {filteredPlayers.length > 0 ? (
            <>
              {/* Table View */}
              <div className="rounded border border-[#2f333d] bg-[#1e2128] overflow-hidden flex-1 flex flex-col">
                <div className="overflow-auto flex-1 custom-scrollbar">
                  <table className="min-w-full">
                    <thead className="bg-[#1e2128] border-b border-[#2f333d]">
                      <tr>
                        <th 
                          className="px-4 py-2.5 text-left text-[11px] font-medium text-[#6b7280] uppercase tracking-wider cursor-pointer hover:text-[#9ca3af]"
                          onClick={() => requestSort('id')}
                        >
                          <div className="flex items-center gap-1">
                            <span>ID</span>
                            {sortConfig.key === 'id' && (
                              <i className={`fa-solid fa-${sortConfig.direction === 'ascending' ? 'arrow-down-short-wide' : 'arrow-down-wide-short'} text-[10px]`}></i>
                            )}
                          </div>
                        </th>
                        <th 
                          className="px-4 py-2.5 text-left text-[11px] font-medium text-[#6b7280] uppercase tracking-wider cursor-pointer hover:text-[#9ca3af]"
                          onClick={() => requestSort('name')}
                        >
                          <div className="flex items-center gap-1">
                            <span>Player</span>
                            {sortConfig.key === 'name' && (
                              <i className={`fa-solid fa-${sortConfig.direction === 'ascending' ? 'arrow-down-short-wide' : 'arrow-down-wide-short'} text-[10px]`}></i>
                            )}
                          </div>
                        </th>
                        <th 
                          className="px-4 py-2.5 text-left text-[11px] font-medium text-[#6b7280] uppercase tracking-wider cursor-pointer hover:text-[#9ca3af]"
                          onClick={() => requestSort('ping')}
                        >
                          <div className="flex items-center gap-1">
                            <span>Ping</span>
                            {sortConfig.key === 'ping' && (
                              <i className={`fa-solid fa-${sortConfig.direction === 'ascending' ? 'arrow-down-short-wide' : 'arrow-down-wide-short'} text-[10px]`}></i>
                            )}
                          </div>
                        </th>
                        <th 
                          className="px-4 py-2.5 text-left text-[11px] font-medium text-[#6b7280] uppercase tracking-wider cursor-pointer hover:text-[#9ca3af]"
                          onClick={() => requestSort('health')}
                        >
                          <div className="flex items-center gap-1">
                            <span>Health</span>
                            {sortConfig.key === 'health' && (
                              <i className={`fa-solid fa-${sortConfig.direction === 'ascending' ? 'arrow-down-short-wide' : 'arrow-down-wide-short'} text-[10px]`}></i>
                            )}
                          </div>
                        </th>
                        <th 
                          className="px-4 py-2.5 text-left text-[11px] font-medium text-[#6b7280] uppercase tracking-wider cursor-pointer hover:text-[#9ca3af]"
                          onClick={() => requestSort('playtime')}
                        >
                          <div className="flex items-center gap-1">
                            <span>Playtime</span>
                            {sortConfig.key === 'playtime' && (
                              <i className={`fa-solid fa-${sortConfig.direction === 'ascending' ? 'arrow-down-short-wide' : 'arrow-down-wide-short'} text-[10px]`}></i>
                            )}
                          </div>
                        </th>
                        <th className="px-4 py-2.5 text-center text-[11px] font-medium text-[#6b7280] uppercase tracking-wider">
                          Actions
                        </th>
                      </tr>
                    </thead>
                    <tbody className="divide-y divide-[#2f333d]">
                      {filteredPlayers.map((player) => (
                        <tr key={player.id} className="hover:bg-[#2a2e36] transition-colors">
                          <td className="px-4 py-2.5 whitespace-nowrap">
                            <div className="text-[13px] text-[#9ca3af]">{formatPlayerData(player).id}</div>
                          </td>
                          <td className="px-4 py-2.5 whitespace-nowrap">
                            <div className="flex items-center">
                              <div className="flex-shrink-0 h-8 w-8 rounded bg-[#252a32] flex items-center justify-center text-white font-medium text-xs">
                                {getInitials(player.name)}
                              </div>
                              <div className="ml-3">
                                <div className="text-[13px] font-medium text-white">{player.name}</div>
                                <div className="text-[11px] text-[#6b7280] truncate max-w-[140px]">
                                  {player.identifier}
                                </div>
                              </div>
                              {player.warns > 0 && (
                                <div className="ml-2">
                                  <span className="px-1.5 py-0.5 text-[10px] rounded bg-amber-500/10 text-amber-400 border border-amber-500/20">
                                    {player.warns}
                                  </span>
                                </div>
                              )}
                              {player.reports && player.reports > 0 && (
                                <div className="ml-2">
                                  <span className="px-1.5 py-0.5 text-[10px] rounded bg-[#252a32] text-[#9ca3af] border border-[#3a4049]">
                                    {player.reports}
                                  </span>
                                </div>
                              )}
                            </div>
                          </td>
                          <td className="px-4 py-2.5 whitespace-nowrap">
                            <div className="flex items-center">
                              <div className={`text-[13px] font-medium ${getPingColorClass(formatPlayerData(player).ping)}`}>
                                {formatPlayerData(player).ping === "-" ? "-" : `${formatPlayerData(player).ping} ms`}
                              </div>
                              {formatPlayerData(player).ping !== "-" && (
                                <div className="ml-2">
                                  <i className={`fa-solid fa-signal-bars text-[10px] ${getPingColorClass(formatPlayerData(player).ping)}`}></i>
                                </div>
                              )}
                            </div>
                          </td>
                          <td className="px-4 py-2.5 whitespace-nowrap">
                            <div className="flex items-center">
                              {formatPlayerData(player).health === "-" ? (
                                <span className="text-[13px] text-[#6b7280]">-</span>
                              ) : (
                                <>
                                  <div className="w-14 bg-[#252a32] rounded-full h-2">
                                    <div 
                                      className={`h-2 rounded-full ${
                                        (formatPlayerData(player).health as number) > 75 ? 'bg-emerald-500' : 
                                        (formatPlayerData(player).health as number) > 25 ? 'bg-amber-500' : 
                                        'bg-rose-500'
                                      }`} 
                                      style={{ width: `${Math.round(formatPlayerData(player).health as number)}%` }}
                                    ></div>
                                  </div>
                                </>
                              )}
                            </div>
                          </td>
                          <td className="px-4 py-2.5 whitespace-nowrap">
                            <div className="text-[13px] text-[#9ca3af]">
                              <i className="fa-regular fa-clock mr-1.5 text-[#6b7280]"></i>
                              {formatPlaytime(player.playtime)}
                            </div>
                          </td>
                          <td className="px-4 py-2.5 whitespace-nowrap">
                            <div className="flex items-center justify-center">
                              <button 
                                onClick={() => handlePlayerClick(player)}
                                className="p-1.5 bg-[#252a32] hover:bg-[#2a2e36] rounded text-[#9ca3af] hover:text-white transition-colors"
                                title="Player Actions"
                              >
                                <i className="fa-solid fa-ellipsis w-4 h-4 flex items-center justify-center"></i>
                              </button>
                            </div>
                          </td>
                        </tr>
                      ))}
                    </tbody>
                  </table>
                </div>
              </div>
            </>
          ) : (
            <div className="rounded border border-[#2f333d] bg-[#1e2128] p-8 text-center">
              <div className="flex flex-col items-center">
                <div className="w-14 h-14 rounded-full bg-[#252a32] flex items-center justify-center mb-3">
                  <i className="fa-solid fa-magnifying-glass text-[#6b7280] text-xl"></i>
                </div>
                <h3 className="text-base font-medium text-white mb-1">No players found</h3>
                <p className="text-[#6b7280] text-sm">
                  {searchTerm && searchTerm.length >= 3 
                    ? `No players found matching "${searchTerm}"`
                    : "No players match your search criteria"
                  }
                </p>
                {searchTerm && (
                  <button
                    className="mt-3 text-white hover:text-[#d1d5db] text-sm flex items-center"
                    onClick={() => setSearchTerm('')}
                  >
                    <i className="fa-solid fa-xmark mr-1.5"></i>
                    Clear search
                  </button>
                )}
              </div>
            </div>
          )}
        </>
      )}

      {/* Admin Jail Modal */}
      {selectedPlayer && (
        <CustomModal
          isOpen={showJailModal}
          onClose={() => setShowJailModal(false)}
          title={`Admin Jail ${selectedPlayer.name}`}
        >
          <div className="p-4 space-y-3">
            {!isJailed && (
              <div className="grid grid-cols-2 gap-3">
                <div>
                  <label className="block text-[#6b7280] text-[13px] font-medium mb-1.5">Duration</label>
                  <div className="flex gap-2">
                    <input
                      type="number"
                      min="0"
                      className="w-full bg-[#252a32] border border-[#2f333d] rounded py-1.5 px-2.5 text-white text-[13px] outline-none focus:border-[#3a4049]"
                      value={jailDuration}
                      onChange={(e) => setJailDuration(e.target.value)}
                      placeholder="Duration"
                      disabled={jailDurationType === 'permanent'}
                    />
                    <CustomSelect
                      options={[
                        { value: 'minutes', label: 'Minutes', icon: 'fas fa-clock' },
                        { value: 'hours', label: 'Hours', icon: 'fas fa-hourglass-half' },
                        { value: 'days', label: 'Days', icon: 'fas fa-calendar-day' },
                        { value: 'permanent', label: 'Permanent', icon: 'fas fa-infinity' }
                      ]}
                      value={jailDurationType}
                      onChange={(value) => setJailDurationType(value as 'minutes' | 'hours' | 'days' | 'permanent')}
                      placeholder="Select..."
                      size="sm"
                      variant="filled"
                    />
                  </div>
                </div>
                <div className="col-span-1">
                  <label className="block text-[#6b7280] text-[13px] font-medium mb-1.5">Reason</label>
                  <input
                    type="text"
                    className="w-full bg-[#252a32] border border-[#2f333d] rounded py-1.5 px-2.5 text-white text-[13px] outline-none focus:border-[#3a4049]"
                    value={jailReason}
                    onChange={(e) => setJailReason(e.target.value)}
                    placeholder="Enter reason"
                  />
                </div>
              </div>
            )}

            <div className="flex justify-end gap-2 pt-3 border-t border-[#2f333d]">
              <button
                className="px-3 py-1.5 bg-[#252a32] hover:bg-[#2a2e36] text-white rounded text-[13px] transition-colors"
                onClick={() => setShowJailModal(false)}
              >
                Cancel
              </button>
              {!isJailed && (
                <button
                  className="px-3 py-1.5 bg-amber-500 hover:bg-amber-400 text-[#1e2128] rounded text-[13px] transition-colors"
                  onClick={() => {
                    if (!selectedPlayer) return;
                    const durationHours = (() => {
                      if (jailDurationType === 'permanent') return 0;
                      const value = parseInt(jailDuration) || 1;
                      switch (jailDurationType) {
                        case 'minutes':
                          return value / 60;
                        case 'hours':
                          return value;
                        case 'days':
                          return value * 24;
                      }
                    })();
                    fetch('https://peleg-admin/adminJail', {
                      method: 'POST',
                      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
                      body: JSON.stringify({
                        playerId: selectedPlayer.id,
                        hours: durationHours,
                        reason: jailReason || 'No reason'
                      })
                    }).catch(console.error);
                    setShowJailModal(false);
                  }}
                  disabled={jailDurationType !== 'permanent' && !jailDuration}
                >
                  Jail Player
                </button>
              )}
              {isJailed && (
                <button
                  className="px-3 py-1.5 bg-emerald-500 hover:bg-emerald-400 text-[#1e2128] rounded text-[13px] transition-colors"
                  onClick={() => {
                    if (!selectedPlayer) return;
                    fetch('https://peleg-admin/adminUnjail', {
                      method: 'POST',
                      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
                      body: JSON.stringify({ playerId: selectedPlayer.id })
                    }).catch(console.error);
                    setShowJailModal(false);
                  }}
                >
                  Remove Jail
                </button>
              )}
            </div>
          </div>
        </CustomModal>
      )}

      
      {/* Ban Player Modal */}
      {selectedPlayer && (
        <CustomModal
          isOpen={showBanModal}
          onClose={() => setShowBanModal(false)}
          title={`Ban Player: ${selectedPlayer.name}`}
        >
          <div className="p-4">
            <div className="bg-rose-500/10 text-rose-400 rounded p-3 border border-rose-500/20 mb-4">
              <div className="flex items-start">
                <i className="fa-solid fa-triangle-exclamation text-rose-400 mt-0.5 mr-2"></i>
                <div>
                  <div className="font-medium text-rose-300 mb-0.5 text-[13px]">Warning</div>
                  <p className="text-[12px] text-[#9ca3af]">This action will prevent the player from connecting to the server.</p>
                </div>
              </div>
            </div>
          
            <div className="mb-3">
              <label htmlFor="banDuration" className="block text-[13px] font-medium text-white mb-1.5">
                Ban Duration
              </label>
              <div className="flex items-center gap-2">
                <input
                  id="banDuration"
                  type="number"
                  min="0"
                  className="w-full bg-[#252a32] border border-[#2f333d] rounded py-1.5 px-2.5 text-white text-[13px] outline-none focus:border-[#3a4049] placeholder:text-[#6b7280]"
                  placeholder="Duration"
                  value={banDuration}
                  onChange={(e) => setBanDuration(e.target.value)}
                />
                <CustomSelect
                  options={[
                    { value: 'hours', label: 'Hours', icon: 'fas fa-clock' },
                    { value: 'days', label: 'Days', icon: 'fas fa-calendar-day' },
                    { value: 'weeks', label: 'Weeks', icon: 'fas fa-calendar-week' },
                    { value: 'months', label: 'Months', icon: 'fas fa-calendar-alt' },
                    { value: 'permanent', label: 'Permanent', icon: 'fas fa-infinity' }
                  ]}
                  value={banDurationType}
                  onChange={(value) => setBanDurationType(value as 'hours' | 'days' | 'weeks' | 'months' | 'permanent')}
                  placeholder="Select..."
                  size="sm"
                  variant="filled"
                />
              </div>
            </div>
          
            <div className="mb-4">
              <label htmlFor="banReason" className="block text-[13px] font-medium text-white mb-1.5">
                Reason for Ban
              </label>
              <textarea
                id="banReason"
                className="w-full bg-[#252a32] border border-[#2f333d] rounded py-1.5 px-2.5 text-white text-[13px] outline-none focus:border-[#3a4049] placeholder:text-[#6b7280] resize-none h-16"
                placeholder="Enter reason..."
                value={banReason}
                onChange={(e) => setBanReason(e.target.value)}
              />
            </div>
            <div className="flex justify-end gap-2">
              <button 
                className="px-3 py-1.5 bg-[#252a32] hover:bg-[#2a2e36] text-white rounded text-[13px] transition-colors"
                onClick={() => setShowBanModal(false)}
              >
                Cancel
              </button>
              <button 
                className="px-3 py-1.5 bg-rose-500 hover:bg-rose-400 text-white rounded text-[13px] transition-colors disabled:opacity-50 disabled:cursor-not-allowed flex items-center"
                onClick={handleBanPlayer}
                disabled={!banReason.trim() || (banDurationType !== 'permanent' && !banDuration)}
              >
                <i className="fa-solid fa-gavel mr-1.5"></i>
                Ban Player
              </button>
            </div>
          </div>
        </CustomModal>
      )}
      
      {/* Warn Player Modal */}
      {selectedPlayer && (
        <CustomModal
          isOpen={showWarnModal}
          onClose={() => setShowWarnModal(false)}
          title={`Warn Player: ${selectedPlayer.name}`}
        >
          <div className="p-4">
            <div className="bg-amber-500/10 text-amber-500 rounded p-3 border border-amber-500/20 mb-4">
              <div className="flex items-start">
                <i className="fa-solid fa-triangle-exclamation text-amber-400 mt-0.5 mr-2"></i>
                <div>
                  <div className="font-medium text-amber-300 mb-0.5 text-[13px]">Information</div>
                  <p className="text-[12px] text-[#9ca3af]">Current warnings: <span className="font-medium text-white">{selectedPlayer.warns}</span></p>
                </div>
              </div>
            </div>
          
            <div className="mb-3">
              <label htmlFor="warnReason" className="block text-[13px] font-medium text-white mb-1.5">
                Reason for Warning
              </label>
              <textarea
                id="warnReason"
                className="w-full bg-[#252a32] border border-[#2f333d] rounded py-1.5 px-2.5 text-white text-[13px] outline-none focus:border-[#3a4049] placeholder:text-[#6b7280] resize-none h-16"
                placeholder="Enter reason..."
                value={warnReason}
                onChange={(e) => setWarnReason(e.target.value)}
              />
            </div>
          
            <div className="mb-4">
              <label className="block text-[13px] font-medium text-white mb-1.5">
                Warning Duration
              </label>
              <div className="flex gap-2">
                <input
                  type="number"
                  className="flex-1 bg-[#252a32] border border-[#2f333d] rounded py-1.5 px-2.5 text-white text-[13px] outline-none focus:border-[#3a4049] placeholder:text-[#6b7280]"
                  placeholder="Duration"
                  value={warnDuration}
                  onChange={(e) => setWarnDuration(e.target.value)}
                  min="1"
                />
                <CustomSelect
                  options={[
                    { value: 'minutes', label: 'Minutes', icon: 'fas fa-clock' },
                    { value: 'hours', label: 'Hours', icon: 'fas fa-hourglass-half' },
                    { value: 'days', label: 'Days', icon: 'fas fa-calendar-day' },
                    { value: 'permanent', label: 'Permanent', icon: 'fas fa-infinity' }
                  ]}
                  value={warnDurationType}
                  onChange={(value) => setWarnDurationType(value as 'minutes' | 'hours' | 'days' | 'permanent')}
                  placeholder="Select..."
                  size="sm"
                  variant="filled"
                />
              </div>
            </div>
            <div className="flex justify-end gap-2">
              <button 
                className="px-3 py-1.5 bg-[#252a32] hover:bg-[#2a2e36] text-white rounded text-[13px] transition-colors"
                onClick={() => setShowWarnModal(false)}
              >
                Cancel
              </button>
              <button 
                className="px-3 py-1.5 bg-amber-500 hover:bg-amber-400 text-[#1e2128] rounded text-[13px] transition-colors disabled:opacity-50 disabled:cursor-not-allowed flex items-center"
                onClick={handleWarnPlayer}
                disabled={!warnReason.trim() || (warnDurationType !== 'permanent' && !warnDuration)}
              >
                <i className="fa-solid fa-triangle-exclamation mr-1.5"></i>
                Warn Player
              </button>
            </div>
          </div>
        </CustomModal>
      )}
      
      {/* Message Player Modal */}
      {selectedPlayer && (
        <CustomModal
          isOpen={showMessageModal}
          onClose={() => setShowMessageModal(false)}
          title={`Message Player: ${selectedPlayer.name}`}
        >
          <div className="p-4">
            <div className="bg-[#252a32] text-white rounded p-3 border border-[#2f333d] mb-4">
              <div className="flex items-start">
                <i className="fa-solid fa-message text-white mt-0.5 mr-2"></i>
                <div>
                  <div className="font-medium text-[#9ca3af] mb-0.5 text-[13px]">Information</div>
                  <p className="text-[12px] text-[#9ca3af]">This message will be sent directly to the player in-game.</p>
                </div>
              </div>
            </div>
          
            <div className="mb-4">
              <label htmlFor="playerMessage" className="block text-[13px] font-medium text-white mb-1.5">
                Message Content
              </label>
              <textarea
                id="playerMessage"
                className="w-full bg-[#252a32] border border-[#2f333d] rounded py-1.5 px-2.5 text-white text-[13px] outline-none focus:border-[#3a4049] placeholder:text-[#6b7280] resize-none h-20"
                placeholder="Enter your message..."
                value={playerMessage}
                onChange={(e) => setPlayerMessage(e.target.value)}
              />
            </div>
            <div className="flex justify-end gap-2">
              <button 
                className="px-3 py-1.5 bg-[#252a32] hover:bg-[#2a2e36] text-white rounded text-[13px] transition-colors"
                onClick={() => setShowMessageModal(false)}
              >
                Cancel
              </button>
              <button 
                className="px-3 py-1.5 bg-white hover:bg-[#d1d5db] text-[#1e2128] rounded text-[13px] transition-colors disabled:opacity-50 disabled:cursor-not-allowed flex items-center"
                onClick={handleSendMessage}
                disabled={!playerMessage.trim()}
              >
                <i className="fa-solid fa-paper-plane mr-1.5"></i>
                Send Message
              </button>
            </div>
          </div>
        </CustomModal>
      )}

      {/* Inventory Modal */}
      {selectedPlayer && (
        <CustomModal
          isOpen={showInventoryModal}
          onClose={() => setShowInventoryModal(false)}
          title={`Inventory: ${selectedPlayer.name}`}
        >
          <div className="p-4">
            <div className="grid grid-cols-3 gap-4">
              <div className="col-span-2">
                <div className="rounded p-3 border border-[#2f333d] bg-[#1e2128] h-full">
                  <div className="flex justify-between items-center mb-2">
                    <div className="text-[13px] font-medium text-white">Player Inventory</div>
                    <span className="px-1.5 py-0.5 rounded bg-white/10 text-white text-[10px] border border-white/20">
                      {(selectedPlayer.inventory || []).length || 0} items
                    </span>
                  </div>

                  {selectedPlayer.inventory && selectedPlayer.inventory.length > 0 ? (
                    <div className="grid grid-cols-1 md:grid-cols-2 gap-2 max-h-[400px] overflow-y-auto custom-scrollbar pr-1">
                      {selectedPlayer.inventory.map((item) => (
                        item && (
                          <div key={item.id} className="bg-[#252a32] rounded p-2 border border-[#2f333d] flex items-center">
                            <div className="h-7 w-7 rounded bg-[#1e2128] flex items-center justify-center text-[#6b7280] mr-2 flex-shrink-0">
                              <i className={`fa-solid ${
                                item.type === 'weapon' ? 'fa-gun' : 
                                item.type === 'consumable' ? 'fa-burger' : 'fa-box'
                              } text-xs`}></i>
                            </div>
                            <div className="flex-1 min-w-0">
                              <div className="flex justify-between items-center gap-1">
                                <div className="text-[12px] font-medium text-white truncate">{item.name}</div>
                                <div className="flex-shrink-0 text-[10px] font-medium bg-white/10 text-white px-1 py-0.5 rounded border border-white/20">
                                  x{item.count}
                                </div>
                              </div>
                              <div className="text-[10px] text-[#6b7280] mt-0.5 flex items-center">
                                <span className="mr-1.5 px-1 py-0 rounded bg-[#1e2128] text-[9px] uppercase">{item.type}</span>
                                <span>{(item.weight || 0).toFixed(1)} kg</span>
                              </div>
                            </div>
                            <button className="w-6 h-6 flex items-center justify-center rounded text-[#6b7280] hover:text-rose-400 hover:bg-rose-500/10 transition-colors ml-1">
                              <i className="fa-solid fa-trash-can text-[10px]"></i>
                            </button>
                          </div>
                        )
                      ))}
                    </div>
                  ) : (
                    <div className="text-center py-16 text-[#6b7280]">
                      <i className="fa-solid fa-box-open text-3xl mb-2"></i>
                      <p className="text-sm">No items in inventory</p>
                    </div>
                  )}
                </div>
              </div>
              
              <div>
                <div className="rounded p-3 border border-[#2f333d] bg-[#1e2128] mb-3">
                  <div className="text-[13px] font-medium text-white mb-2">Player Info</div>
                  
                  <div className="space-y-2">
                    <div className="flex items-center">
                      <div className="h-8 w-8 rounded bg-white flex items-center justify-center text-[#1e2128] font-bold text-xs mr-2.5">
                        {getInitials(selectedPlayer.name)}
                      </div>
                      <div className="min-w-0">
                        <div className="text-white font-medium text-[13px] truncate">{selectedPlayer.name}</div>
                        <div className="text-[10px] text-[#6b7280]">ID: {selectedPlayerDisplayId}</div>
                      </div>
                    </div>
                    
                    <div className="pt-1">
                      <div className="text-[10px] text-[#6b7280] mb-0.5">Job</div>
                      <div className="text-[12px] text-white font-medium truncate">{formatJob(selectedPlayer.job)}</div>
                    </div>
                    
                    <div className="grid grid-cols-2 gap-2 pt-1">
                      <div>
                        <div className="text-[10px] text-[#6b7280] mb-0.5">Cash</div>
                        <div className="text-[12px] text-white font-medium">{formatCurrency(selectedPlayer.cash)}</div>
                      </div>
                      <div>
                        <div className="text-[10px] text-[#6b7280] mb-0.5">Bank</div>
                        <div className="text-[12px] text-white font-medium">{formatCurrency(selectedPlayer.bank)}</div>
                      </div>
                    </div>
                  </div>
                </div>
                
                <div className="flex gap-2">
                  <button
                    className="flex-1 px-3 py-1.5 bg-[#252a32] hover:bg-[#2a2e36] text-white rounded transition-colors text-[12px]"
                    onClick={() => setShowInventoryModal(false)}
                  >
                    Back
                  </button>
                  <button
                    className="flex-1 px-3 py-1.5 bg-white hover:bg-[#d1d5db] text-[#1e2128] rounded transition-colors flex items-center justify-center text-[12px]"
                    onClick={() => {
                      if (!selectedPlayer) return;
                      fetch('https://peleg-admin/openPlayerInventory', {
                        method: 'POST',
                        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
                        body: JSON.stringify({ playerId: selectedPlayer.id })
                      }).catch(console.error);
                    }}
                  >
                    <i className="fa-solid fa-suitcase mr-1.5 text-[10px]"></i>
                    Open
                  </button>
                </div>
              </div>
            </div>
          </div>
        </CustomModal>
      )}

      {/* Vehicles Modal */}
      {selectedPlayer && (
        <CustomModal
          isOpen={showVehiclesModal}
          onClose={() => setShowVehiclesModal(false)}
          title={`Vehicles: ${selectedPlayer.name}`}
        >
          <div className="p-4">
            <div className="grid grid-cols-3 gap-4">
              <div className="col-span-2">
                <div className="rounded p-3 border border-[#2f333d] bg-[#1e2128] h-full">
                  <div className="flex justify-between items-center mb-2">
                    <div className="text-[13px] font-medium text-white">Owned Vehicles</div>
                    <div className="flex items-center gap-2">
                      <button
                        className="px-2 py-1 bg-white hover:bg-[#d1d5db] text-[#1e2128] text-[11px] rounded transition-colors"
                        onClick={() => setShowSpawnVehicleModal(true)}
                      >
                        <i className="fa-solid fa-plus mr-1"></i> Add
                      </button>
                      <span className="px-1.5 py-0.5 rounded bg-white/10 text-white text-[10px] border border-white/20">
                        {(selectedPlayer.vehicles || []).length || 0}
                      </span>
                    </div>
                  </div>

                  {selectedPlayer.vehicles && selectedPlayer.vehicles.length > 0 ? (
                    <div className="grid grid-cols-1 gap-2 max-h-[400px] overflow-y-auto custom-scrollbar pr-1">
                      {selectedPlayer.vehicles.map((vehicle) => (
                        <div key={vehicle.id} className="bg-[#252a32] rounded p-2.5 border border-[#2f333d]">
                          <div className="flex items-center">
                            <div className="h-8 w-8 rounded bg-[#1e2128] flex items-center justify-center text-[#6b7280] mr-2.5 flex-shrink-0">
                              <i className="fa-solid fa-car text-xs"></i>
                            </div>
                            <div className="flex-1 min-w-0">
                              <div className="flex justify-between items-center gap-2">
                                <div className="min-w-0">
                                  <div className="text-white font-medium text-[13px] truncate">{vehicle.model}</div>
                                  <div className="flex items-center mt-0.5">
                                    <div className="text-[10px] text-[#6b7280] mr-2">Plate: {vehicle.plate}</div>
                                    {vehicle.garage && (
                                      <div className="text-[10px] text-[#6b7280]">Garage: {vehicle.garage}</div>
                                    )}
                                  </div>
                                </div>
                                <span className={`text-[10px] px-1.5 py-0.5 rounded border ${
                                  vehicle.stored 
                                    ? 'bg-blue-500/10 text-blue-400 border-blue-500/20' 
                                    : 'bg-green-500/10 text-green-400 border-green-500/20'
                                }`}>
                                  {vehicle.stored ? 'Garaged' : 'Out'}
                                </span>
                              </div>
                              
                              <div className="mt-2 flex gap-2">
                                <div className="flex-1 bg-[#1e2128] rounded px-2 py-1">
                                  <div className="flex items-center text-[10px] text-[#9ca3af]">
                                    <i className="fa-solid fa-gauge-simple-high mr-1.5 text-[#6b7280] w-3 text-center"></i>
                                    <span>{vehicle.stats.speed} mph</span>
                                  </div>
                                </div>
                                <div className="flex-1 bg-[#1e2128] rounded px-2 py-1">
                                  <div className="flex items-center text-[10px] text-[#9ca3af]">
                                    <i className="fa-solid fa-gas-pump mr-1.5 text-[#6b7280] w-3 text-center"></i>
                                    <span>{vehicle.stats.fuel}%</span>
                                  </div>
                                </div>
                                <div className="flex-1 bg-[#1e2128] rounded px-2 py-1">
                                  <div className="flex items-center text-[10px] text-[#9ca3af]">
                                    <i className="fa-solid fa-heart mr-1.5 text-[#6b7280] w-3 text-center"></i>
                                    <span>{vehicle.stats.health}%</span>
                                  </div>
                                </div>
                              </div>
                            </div>
                            
                            <div className="flex flex-col gap-1 ml-2 flex-shrink-0">
                              <button 
                                className="w-6 h-6 flex items-center justify-center rounded text-[#6b7280] hover:text-white hover:bg-[#252a32] transition-colors" 
                                title="Locate"
                              >
                                <i className="fa-solid fa-location-dot text-[10px]"></i>
                              </button>
                              <button 
                                className="w-6 h-6 flex items-center justify-center rounded text-[#6b7280] hover:text-white hover:bg-[#252a32] transition-colors" 
                                title="Give Keys"
                                onClick={() => handleGiveVehicleKeys(vehicle)}
                              >
                                <i className="fa-solid fa-key text-[10px]"></i>
                              </button>
                              <button 
                                className="w-6 h-6 flex items-center justify-center rounded text-[#6b7280] hover:text-rose-400 hover:bg-rose-500/10 transition-colors" 
                                title="Delete"
                                onClick={() => handleDeleteVehicle(vehicle)}
                              >
                                <i className="fa-solid fa-trash-can text-[10px]"></i>
                              </button>
                            </div>
                          </div>
                        </div>
                      ))}
                    </div>
                  ) : (
                    <div className="text-center py-16 text-[#6b7280]">
                      <i className="fa-solid fa-car text-3xl mb-2"></i>
                      <p className="text-sm">No vehicles owned</p>
                    </div>
                  )}
                </div>
              </div>
              
              <div>
                <div className="rounded p-3 border border-[#2f333d] bg-[#1e2128] mb-3">
                  <div className="text-[13px] font-medium text-white mb-2">Player Info</div>
                  
                  <div className="space-y-2">
                    <div className="flex items-center">
                      <div className="h-8 w-8 rounded bg-white flex items-center justify-center text-[#1e2128] font-bold text-xs mr-2.5">
                        {getInitials(selectedPlayer.name)}
                      </div>
                      <div className="min-w-0">
                        <div className="text-white font-medium text-[13px] truncate">{selectedPlayer.name}</div>
                        <div className="text-[10px] text-[#6b7280]">ID: {selectedPlayerDisplayId}</div>
                      </div>
                    </div>
                    
                    <div className="pt-1">
                      <div className="text-[10px] text-[#6b7280] mb-0.5">Job</div>
                      <div className="text-[12px] text-white font-medium truncate">{formatJob(selectedPlayer.job)}</div>
                    </div>
                    
                    <div className="grid grid-cols-2 gap-2 pt-1">
                      <div>
                        <div className="text-[10px] text-[#6b7280] mb-0.5">Cash</div>
                        <div className="text-[12px] text-white font-medium">{formatCurrency(selectedPlayer.cash)}</div>
                      </div>
                      <div>
                        <div className="text-[10px] text-[#6b7280] mb-0.5">Bank</div>
                        <div className="text-[12px] text-white font-medium">{formatCurrency(selectedPlayer.bank)}</div>
                      </div>
                    </div>
                  </div>
                </div>
                
                <div className="rounded p-3 border border-[#2f333d] bg-[#1e2128] mb-3">
                  <div className="text-[13px] font-medium text-white mb-2">Vehicle Actions</div>
                  
                  <button className="w-full px-3 py-1.5 bg-rose-500 hover:bg-rose-400 text-white rounded transition-colors flex items-center justify-center text-[11px]"
                    onClick={handleImpoundVehicle}>
                    <i className="fa-solid fa-trash-can mr-1.5"></i>
                    Delete Current
                  </button>
                </div>
                
                <button
                  className="w-full px-3 py-1.5 bg-[#252a32] hover:bg-[#2a2e36] text-white rounded transition-colors text-[11px]"
                  onClick={() => setShowVehiclesModal(false)}
                >
                  <i className="fa-solid fa-arrow-left mr-1.5"></i>
                  Back
                </button>
              </div>
            </div>
          </div>
        </CustomModal>
      )}

      {/* Stats Modal */}
      {selectedPlayer && (
        <CustomModal
          isOpen={showStatsModal}
          onClose={() => setShowStatsModal(false)}
          title={`Statistics: ${selectedPlayer.name}`}
        >
          <div className="p-4">
            <div className="grid grid-cols-3 gap-4">
              <div className="col-span-2">
                <div className="grid grid-cols-2 gap-4 mb-4">
                  <div className="rounded p-3 border border-[#2f333d] bg-[#1e2128]">
                    <div className="text-[13px] font-medium text-white mb-2">Character Stats</div>
                    
                    <div className="space-y-2">
                      {['health', 'armor', 'hunger', 'thirst', 'stress'].map((stat) => {
                        const value = (selectedPlayer as any)[stat] || selectedPlayer.stats[stat as keyof typeof selectedPlayer.stats] || 0;
                        const colors: Record<string, string> = {
                          health: 'from-red-500 to-red-600',
                          armor: 'from-blue-500 to-blue-600',
                          hunger: 'from-amber-500 to-amber-600',
                          thirst: 'from-cyan-500 to-cyan-600',
                          stress: 'from-purple-500 to-purple-600'
                        };
                        return (
                          <div key={stat}>
                            <div className="flex justify-between items-center mb-0.5">
                              <span className="text-[11px] text-[#9ca3af] capitalize">{stat}</span>
                              <span className="text-[11px] text-[#6b7280]">{Math.round(value)}%</span>
                            </div>
                            <div className="h-1.5 bg-[#252a32] rounded-full overflow-hidden">
                              <div 
                                className={`h-full bg-gradient-to-r ${colors[stat]} rounded-full`} 
                                style={{ width: `${Math.round(value)}%` }}
                              ></div>
                            </div>
                          </div>
                        );
                      })}
                    </div>
                  </div>
                  
                  <div className="rounded p-3 border border-[#2f333d] bg-[#1e2128]">
                    <div className="text-[13px] font-medium text-white mb-2">Account Details</div>
                    
                    <div className="space-y-1.5">
                      {[
                        { icon: 'fa-calendar-days', label: 'Account Age', value: `${selectedPlayer.stats.accountAge} days` },
                        { icon: 'fa-clock', label: 'Play Time', value: formatPlaytime(selectedPlayer.playtime) },
                        { icon: 'fa-arrow-right-to-bracket', label: 'Last Joined', value: selectedPlayer.stats.lastJoined },
                        { icon: 'fa-triangle-exclamation', label: 'Warns', value: `${selectedPlayer.warns || 0} warning(s)` }
                      ].map((item) => (
                        <div key={item.label} className="flex justify-between items-center bg-[#252a32] px-2 py-1.5 rounded">
                          <div className="text-[11px] text-[#6b7280] flex items-center">
                            <i className={`fa-solid ${item.icon} w-4 mr-1 text-[#6b7280] text-[10px]`}></i>
                            {item.label}
                          </div>
                          <div className="text-[11px] text-white">{item.value}</div>
                        </div>
                      ))}
                    </div>
                  </div>
                </div>
                
                <div className="rounded p-3 border border-[#2f333d] bg-[#1e2128]">
                  <div className="text-[13px] font-medium text-white mb-2">Identifiers</div>
                  
                  <div className="space-y-1.5 max-h-[200px] overflow-y-auto custom-scrollbar pr-1">
                    {[
                      { icon: 'fa-brands fa-steam', color: 'text-blue-400', label: 'Steam', key: 'steam' },
                      { icon: 'fa-brands fa-discord', color: 'text-indigo-400', label: 'Discord', key: 'discord' },
                      { icon: 'fa-solid fa-id-card', color: 'text-orange-400', label: 'License', key: 'license' },
                      { icon: 'fa-solid fa-network-wired', color: 'text-green-400', label: 'IP Address', key: 'ip' },
                      { icon: 'fa-brands fa-xbox', color: 'text-green-400', label: 'Xbox', key: 'xbox' },
                      { icon: 'fa-brands fa-windows', color: 'text-blue-400', label: 'Live', key: 'live' },
                      { icon: 'fa-solid fa-gamepad', color: 'text-purple-400', label: 'FiveM', key: 'fivem' }
                    ].map(({ icon, color, label, key }) => {
                      const value = selectedPlayer.identifiers[key as keyof typeof selectedPlayer.identifiers];
                      return (
                        <div key={key} className="bg-[#252a32] px-2 py-1.5 rounded flex items-center justify-between">
                          <div className="flex items-center">
                            <div className={`w-6 h-6 rounded bg-[#1e2128] flex items-center justify-center ${color} mr-2`}>
                              <i className={`${icon} text-[10px]`}></i>
                            </div>
                            <div className="text-[11px] font-medium text-white">{label}</div>
                          </div>
                          <div className="flex items-center gap-1.5 max-w-[60%]">
                            <div className="font-mono text-[10px] text-[#6b7280] truncate" title={value}>
                              {value || <span className="italic">Unknown</span>}
                            </div>
                            {value && (
                              <button
                                className="px-1 py-0.5 rounded bg-[#252a32] hover:bg-[#2a2e36] text-[#6b7280] hover:text-white text-[9px]"
                                onClick={() => window.postMessage({ action: 'copyToClipboard', data: value }, '*')}
                              >
                                <i className="fa-solid fa-copy"></i>
                              </button>
                            )}
                          </div>
                        </div>
                      );
                    })}
                  </div>
                </div>
              </div>
              
              <div>
                <div className="rounded p-3 border border-[#2f333d] bg-[#1e2128] mb-3">
                  <div className="text-[13px] font-medium text-white mb-2">Player Info</div>
                  
                  <div className="space-y-2">
                    <div className="flex items-center">
                      <div className="h-8 w-8 rounded bg-white flex items-center justify-center text-[#1e2128] font-bold text-xs mr-2.5">
                        {getInitials(selectedPlayer.name)}
                      </div>
                      <div className="min-w-0">
                        <div className="text-white font-medium text-[13px] truncate">{selectedPlayer.name}</div>
                        <div className="text-[10px] text-[#6b7280]">ID: {selectedPlayerDisplayId}</div>
                      </div>
                    </div>
                    
                    <div className="pt-1">
                      <div className="text-[10px] text-[#6b7280] mb-0.5">Job</div>
                      <div className="text-[12px] text-white font-medium truncate">{formatJob(selectedPlayer.job)}</div>
                    </div>
                    
                    <div className="grid grid-cols-2 gap-2 pt-1">
                      <div>
                        <div className="text-[10px] text-[#6b7280] mb-0.5">Cash</div>
                        <div className="text-[12px] text-white font-medium">{formatCurrency(selectedPlayer.cash)}</div>
                      </div>
                      <div>
                        <div className="text-[10px] text-[#6b7280] mb-0.5">Bank</div>
                        <div className="text-[12px] text-white font-medium">{formatCurrency(selectedPlayer.bank)}</div>
                      </div>
                    </div>
                  </div>
                </div>
                
                <div className="rounded p-3 border border-[#2f333d] bg-[#1e2128] mb-3">
                  <div className="text-[13px] font-medium text-white mb-2">Player Actions</div>
                  
                  <div className="grid grid-cols-1 gap-1.5">
                    {[
                      { icon: 'fa-heart-pulse', color: 'bg-emerald-500 text-[#1e2128]', label: 'Heal', action: () => handlePlayerAction('healPlayer', selectedPlayer.id) },
                      { icon: 'fa-shield', color: 'bg-white text-[#1e2128]', label: 'Armor', action: () => fetch('https://peleg-admin/giveArmor', { method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }, body: JSON.stringify({ playerId: selectedPlayer.id }) }).catch(console.error) },
                      { icon: 'fa-face-smile', color: 'bg-amber-500 text-[#1e2128]', label: 'Reset Stress', action: () => fetch('https://peleg-admin/resetStress', { method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }, body: JSON.stringify({ playerId: selectedPlayer.id }) }).catch(console.error) }
                    ].map(({ icon, color, label, action }) => (
                      <button 
                        key={label}
                        className={`w-full px-3 py-1.5 ${color} hover:opacity-80 rounded transition-colors flex items-center justify-center text-[11px]`}
                        onClick={action}
                      >
                        <i className={`fa-solid ${icon} mr-1.5 text-[10px]`}></i>
                        {label}
                      </button>
                    ))}
                  </div>
                </div>
                
                <div className="rounded p-3 border border-[#2f333d] bg-[#1e2128] mb-3">
                  <div className="text-[13px] font-medium text-white mb-2">Teleport</div>
                  
                  <div className="grid grid-cols-1 gap-1.5">
                    <button 
                      className="w-full px-3 py-1.5 bg-[#252a32] hover:bg-[#2a2e36] text-white rounded transition-colors flex items-center justify-center text-[11px]"
                      onClick={() => handlePlayerAction('teleportToPlayer', selectedPlayer.id)}
                    >
                      <i className="fa-solid fa-location-crosshairs mr-1.5 text-[10px]"></i>
                      Go To
                    </button>
                    <button 
                      className="w-full px-3 py-1.5 bg-[#252a32] hover:bg-[#2a2e36] text-white rounded transition-colors flex items-center justify-center text-[11px]"
                      onClick={() => handlePlayerAction('bringPlayer', selectedPlayer.id)}
                    >
                      <i className="fa-solid fa-person-walking-arrow-loop-left mr-1.5 text-[10px]"></i>
                      Bring Here
                    </button>
                  </div>
                </div>
                
                <button
                  className="w-full px-3 py-1.5 bg-[#252a32] hover:bg-[#2a2e36] text-white rounded transition-colors text-[11px]"
                  onClick={() => setShowStatsModal(false)}
                >
                  <i className="fa-solid fa-arrow-left mr-1.5"></i>
                  Back
                </button>
              </div>
            </div>
          </div>
        </CustomModal>
      )}

      {/* Spawn Vehicle Modal */}
      {selectedPlayer !== null && (
        <CustomModal
          isOpen={showSpawnVehicleModal}
          onClose={() => setShowSpawnVehicleModal(false)}
          title={`Add Vehicle to ${selectedPlayer.name}`}
        >
          <div className="p-4">
            <div className="mb-3">
              <label className="block text-white text-[13px] font-medium mb-1.5">Vehicle Model Name</label>
              <input
                type="text"
                className="w-full py-1.5 px-3 bg-[#252a32] border border-[#2f333d] rounded text-white text-[13px] outline-none focus:border-[#3a4049] placeholder:text-[#6b7280]"
                placeholder="e.g. adder, t20"
                value={vehicleModel}
                onChange={(e) => setVehicleModel(e.target.value)}
              />
              <p className="mt-1.5 text-[11px] text-[#6b7280]">
                Enter the vehicle spawn name used in game files.
              </p>
            </div>
            
            <div className="flex justify-end gap-2">
              <button
                className="px-3 py-1.5 bg-[#252a32] hover:bg-[#2a2e36] text-white rounded transition-colors text-[13px]"
                onClick={() => setShowSpawnVehicleModal(false)}
              >
                Cancel
              </button>
              <button
                className="px-3 py-1.5 bg-white hover:bg-[#d1d5db] text-[#1e2128] rounded transition-colors text-[13px]"
                onClick={handleSpawnVehicle}
                disabled={!vehicleModel.trim()}
              >
                Add Vehicle
              </button>
            </div>
          </div>
        </CustomModal>
      )}
      
      {/* Confirm Delete Vehicle Modal */}
      {selectedPlayer !== null && vehicleToDelete !== null && (
        <CustomModal
          isOpen={showConfirmDeleteVehicleModal}
          onClose={() => setShowConfirmDeleteVehicleModal(false)}
          title="Confirm Vehicle Deletion"
        >
          <div className="p-4">
            <div className="flex items-center text-amber-500 mb-4">
              <i className="fa-solid fa-triangle-exclamation text-xl mr-2"></i>
              <span className="text-base font-medium">Warning</span>
            </div>
            <p className="text-white mb-3 text-sm">
              Delete <span className="font-semibold">{vehicleToDelete.model}</span> with plate <span className="font-semibold">{vehicleToDelete.plate}</span>?
            </p>
            <p className="text-[#6b7280] text-xs mb-4">
              This action cannot be undone. The vehicle will be permanently removed.
            </p>
            
            <div className="flex justify-end gap-2">
              <button
                className="px-3 py-1.5 bg-[#252a32] hover:bg-[#2a2e36] text-white rounded transition-colors text-[13px]"
                onClick={() => {
                  setShowConfirmDeleteVehicleModal(false);
                  setVehicleToDelete(null);
                }}
              >
                Cancel
              </button>
              <button
                className="px-3 py-1.5 bg-red-500/20 hover:bg-red-500/30 text-red-400 rounded transition-colors text-[13px]"
                onClick={confirmDeleteVehicle}
              >
                Delete Vehicle
              </button>
            </div>
          </div>
        </CustomModal>
      )}

      {/* Impound Vehicle Confirmation Modal */}
      {selectedPlayer !== null && vehicleToImpound !== null && (
        <CustomModal
          isOpen={showConfirmImpoundModal}
          onClose={() => setShowConfirmImpoundModal(false)}
          title="Confirm Vehicle Deletion"
        >
          <div className="p-4">
            <div className="flex items-center text-amber-500 mb-4">
              <i className="fa-solid fa-triangle-exclamation text-xl mr-2"></i>
              <span className="text-base font-medium">Warning</span>
            </div>
            <p className="text-white mb-3 text-sm">
              Delete the current vehicle?
            </p>
            <p className="text-[#6b7280] text-xs mb-4">
              This action cannot be undone.
            </p>
            
            <div className="flex justify-end gap-2">
              <button
                className="px-3 py-1.5 bg-[#252a32] hover:bg-[#2a2e36] text-white rounded transition-colors text-[13px]"
                onClick={() => {
                  setShowConfirmImpoundModal(false);
                  setVehicleToImpound(null);
                }}
              >
                Cancel
              </button>
              <button
                className="px-3 py-1.5 bg-red-500/20 hover:bg-red-500/30 text-red-400 rounded transition-colors text-[13px]"
                onClick={confirmImpoundVehicle}
              >
                Delete Vehicle
              </button>
            </div>
          </div>
        </CustomModal>
      )}

      {/* History Modal */}
      {selectedPlayer && (
        <WarningsHistoryModal
          isOpen={showHistoryModal}
          onClose={() => setShowHistoryModal(false)}
          playerName={selectedPlayer.name}
          warnings={playerHistory.warnings || []}
          bans={playerHistory.bans || []}
          onRemoveWarning={handleRemoveWarning}
          onRemoveBan={handleRemoveBan}
          adminJail={playerHistory.adminJail}
          comserve={playerHistory.comserve}
        />
      )}

      {/* Player Management Modal */}
      {selectedPlayer && (
        <PlayerManagementModal
          isOpen={showPlayerManagementModal}
          onClose={() => setShowPlayerManagementModal(false)}
          playerName={selectedPlayer.name}
          playerId={selectedPlayer.id}
          playerDisplayId={selectedPlayerDisplayId}
          isOffline={!selectedPlayer.isOnline}
          identifier={selectedPlayer.citizenid || selectedPlayer.license || selectedPlayer.identifier || selectedPlayer.identifiers?.license}
          permissionGroupName={selectedPlayer.permissionGroup}
        />
      )}
    </div>
  );
};

export default Players;
