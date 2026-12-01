import React, { createContext, useContext, useState, ReactNode } from 'react';
import useNuiEvent from '../useNuiEvent';

interface Player {
  id: number;
  name: string;
  identifier: string;
  ping: number;
  health: number;
  armor: number;
  playtime: number;
  warns: number;
  reports?: number;
  frozen: boolean;
  citizenid: string;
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
  inventory: InventoryItem[];
  vehicles: Vehicle[];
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
  };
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

interface InventoryItem {
  id: string;
  name: string;
  count: number;
  weight: number;
  type: string;
  image?: string;
  description?: string;
}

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

interface PlayersContextType {
  players: Player[];
  setPlayers: (players: Player[] | ((prev: Player[]) => Player[])) => void;
  selectedPlayer: Player | null;
  setSelectedPlayer: (player: Player | null | ((prev: Player | null) => Player | null)) => void;
  handlePlayerAction: (action: string, playerId: number, data?: any) => void;
  refreshPlayers: () => void;
}

const PlayersContext = createContext<PlayersContextType | undefined>(undefined);

export const usePlayers = () => {
  const context = useContext(PlayersContext);
  if (context === undefined) {
    throw new Error('usePlayers must be used within a PlayersProvider');
  }
  return context;
};

interface PlayersProviderProps {
  children: ReactNode;
}

export const PlayersProvider: React.FC<PlayersProviderProps> = ({ children }) => {
  const [players, setPlayers] = useState<Player[]>([]);
  const [selectedPlayer, setSelectedPlayer] = useState<Player | null>(null);

  // ---@param action - The action to perform
  // ---@param playerId - The ID of the player
  // ---@param data - Additional data for the action
  const handlePlayerAction = (action: string, playerId: number, data?: any) => {
    const player = players.find(p => p.id === playerId);
    if (!player) return;

    switch (action) {
      case 'viewInventory':
        fetch('https://peleg-admin/viewInventory', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: JSON.stringify({
            playerId: player.id,
            identifier: player.citizenid || player.license || player.identifier
          })
        }).catch(err => {
          console.error('Error viewing inventory:', err);
        });
        break;

      case 'viewVehicles':
        fetch('https://peleg-admin/viewVehicles', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: JSON.stringify({
            playerId: player.id,
            identifier: player.citizenid || player.license || player.identifier
          })
        }).catch(err => {
          console.error('Error viewing vehicles:', err);
        });
        break;

      case 'viewStats':
        fetch('https://peleg-admin/viewStats', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: JSON.stringify({
            playerId: player.id,
            identifier: player.citizenid || player.license || player.identifier
          })
        }).catch(err => {
          console.error('Error viewing stats:', err);
        });
        break;

      case 'teleportToPlayer':
        fetch('https://peleg-admin/teleportToPlayer', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: JSON.stringify({
            playerId: player.id
          })
        }).catch(err => {
          console.error('Error teleporting to player:', err);
        });
        break;

      case 'bringPlayer':
        fetch('https://peleg-admin/bringPlayer', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: JSON.stringify({
            playerId: player.id
          })
        }).catch(err => {
          console.error('Error bringing player:', err);
        });
        break;

      case 'healPlayer':
        fetch('https://peleg-admin/healPlayer', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: JSON.stringify({
            playerId: player.id
          })
        }).catch(err => {
          console.error('Error healing player:', err);
        });
        break;

      case 'spectatePlayer':
        fetch('https://peleg-admin/spectatePlayer', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: JSON.stringify({
            playerId: player.id
          })
        }).catch(err => {
          console.error('Error spectating player:', err);
        });
        break;

      case 'freezePlayer':
        fetch('https://peleg-admin/freezePlayer', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: JSON.stringify({
            playerId: player.id
          })
        }).catch(err => {
          console.error('Error freezing player:', err);
        });
        break;

      case 'cuff':
      case 'uncuff':
        fetch('https://peleg-admin/cuffPlayer', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: JSON.stringify({
            playerId: player.id,
            action: action
          })
        }).catch(err => {
          console.error('Error cuffing/uncuffing player:', err);
        });
        break;

      case 'screenshot':
        {
          const renderer = (window as any).MainRender;
          const postNotification = (message: string, type: 'success' | 'error' | 'info' | 'warning' = 'info') => {
            window.postMessage({ action: 'notification', type, message }, '*');
          };
          const copyToClipboard = (url: string) => {
            window.postMessage({ action: 'copyToClipboard', data: url }, '*');
          };
          const requestServerScreenshot = () => {
            fetch('https://peleg-admin/screenshotPlayer', {
              method: 'POST',
              headers: {
                'Content-Type': 'application/json; charset=UTF-8',
              },
              body: JSON.stringify({
                playerId: player.id
              })
            }).catch(err => {
              console.error('Error taking screenshot:', err);
            });
          };

          if (renderer?.requestScreenshot) {
            renderer.requestScreenshot()
              .then((url: string | false) => {
                if (typeof url === 'string' && url.length > 0) {
                  copyToClipboard(url);
                  postNotification('Screenshot captured and copied to clipboard.', 'success');
                  return;
                }
                requestServerScreenshot();
              })
              .catch(() => requestServerScreenshot());
            break;
          }

          requestServerScreenshot();
        }
        break;

      case 'kill':
        fetch('https://peleg-admin/killPlayer', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: JSON.stringify({
            playerId: player.id
          })
        }).catch(err => {
          console.error('Error killing player:', err);
        });
        break;

      case 'banPlayer': {
        const identifier =
          player.identifiers?.license ||
          player.license ||
          player.citizenid ||
          (player as any).identifier ||
          data?.identifier;

        const durationType: string | undefined = data?.durationType;
        const durationInput = data?.duration || 0;

        let durationHours = 0;
        if (durationType && durationType !== 'permanent') {
          switch (durationType) {
            case 'minutes':
              durationHours = durationInput / 60;
              break;
            case 'hours':
              durationHours = durationInput;
              break;
            case 'days':
              durationHours = durationInput * 24;
              break;
            default:
              durationHours = durationInput;
          }
        }

        fetch('https://peleg-admin/banPlayer', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: JSON.stringify({
            identifier,
            playerId: player.id,
            reason: data?.reason || '',
            duration: durationHours,
            identifiers: player.identifiers || {}
          })
        }).catch(err => {
          console.error('Error banning player:', err);
        });
        break;
      }

      case 'warnPlayer':
        fetch('https://peleg-admin/warnPlayer', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: JSON.stringify({
            playerId: player.id,
            reason: data?.reason || '',
            duration: data?.duration || 0,
            durationType: data?.durationType || 'permanent'
          })
        }).catch(err => {
          console.error('Error warning player:', err);
        });
        break;

      case 'sendMessage':
        fetch('https://peleg-admin/sendMessage', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: JSON.stringify({
            playerId: player.id,
            message: data?.message || ''
          })
        }).catch(err => {
          console.error('Error sending message:', err);
        });
        break;

      case 'jailPlayer':
        fetch('https://peleg-admin/jailPlayer', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: JSON.stringify({
            playerId: player.id,
            reason: data?.reason || '',
            duration: data?.duration || 0,
            action: data?.action || 'jail'
          })
        }).catch(err => {
          console.error('Error jailing player:', err);
        });
        break;

      case 'comservePlayer':
        fetch('https://peleg-admin/comservePlayer', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: JSON.stringify({
            playerId: player.id,
            reason: data?.reason || '',
            tasks: data?.tasks || 1,
            applyClothing: data?.applyClothing === true
          })
        }).catch(err => {
          console.error('Error assigning comserve:', err);
        });
        break;

      case 'removeComservePlayer':
        fetch('https://peleg-admin/removeComservePlayer', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: JSON.stringify({
            playerId: player.id,
            reason: data?.reason || 'Removed by staff'
          })
        }).catch(err => {
          console.error('Error removing comserve:', err);
        });
        break;

      default:
        console.warn(`Unknown player action: ${action}`);
    }
  };

  // ---@param action - Refresh the players list
  const refreshPlayers = () => {
    fetch('https://peleg-admin/refreshOnlinePlayers', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json; charset=UTF-8',
      },
      body: JSON.stringify({})
    }).catch(err => {
      console.error('Error refreshing players:', err);
    });
  };

  // Load players on mount
  React.useEffect(() => {
    refreshPlayers();
  }, []);

  // Listen for player data updates
  useNuiEvent('updatePlayers', (data: Player[]) => {
    setPlayers(data);
  });
  useNuiEvent<any>('updatePlayerList', (data) => {
    if (Array.isArray(data?.players)) setPlayers(data.players);
  });
  useNuiEvent<any>('setPlayers', (data) => {
    if (Array.isArray(data?.players)) setPlayers(data.players);
  });

  // Listen for individual player updates
  useNuiEvent('updatePlayer', (data: Player) => {
    setPlayers(prev => prev.map(p => p.id === data.id ? data : p));
  });

  const value: PlayersContextType = {
    players,
    setPlayers,
    selectedPlayer,
    setSelectedPlayer,
    handlePlayerAction,
    refreshPlayers
  };

  return (
    <PlayersContext.Provider value={value}>
      {children}
    </PlayersContext.Provider>
  );
};
