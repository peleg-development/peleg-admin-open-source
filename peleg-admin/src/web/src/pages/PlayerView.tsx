import React, { useState, useEffect, useRef } from 'react';
import { usePlayers } from '../contexts/PlayersContext';
import { getPlayerDisplayId } from '../utils/playerDisplay';

// Add type declaration for the MainRender global object
declare global {
  interface Window {
    MainRender?: {
      renderToTarget: (canvas: HTMLCanvasElement) => void;
      stop: () => void;
      requestScreenshot: (url?: string, field?: string) => Promise<any>;
    };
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
  inventory: any[];
  vehicles: any[];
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
  };
}

const PlayerView: React.FC = () => {
  const { players, refreshPlayers } = usePlayers();
  // Ensure PlayerView loads players if opened directly
  useEffect(() => {
    if (!players || players.length === 0) {
      refreshPlayers();
    }
  }, []);
  const [selectedPlayer, setSelectedPlayer] = useState<Player | null>(null);
  const [isRendering, setIsRendering] = useState(false);
  const [searchTerm, setSearchTerm] = useState('');
  const [filteredPlayers, setFilteredPlayers] = useState<Player[]>([]);
  const canvasRef = useRef<HTMLCanvasElement>(null);
  const [rendererReady, setRendererReady] = useState(false);
  const [rendererFailed, setRendererFailed] = useState(false);
  const [showMessageModal, setShowMessageModal] = useState(false);
  const [messageText, setMessageText] = useState('');
  const [showActionsDropdown, setShowActionsDropdown] = useState(false);

  // Filter players based on search term (character-centric)
  useEffect(() => {
    if (!players) return;
    
    const filtered = players
      .filter(p => p.isOnline && p.id > 0)
      .filter(player => 
        (player.citizenid || '').toLowerCase().includes(searchTerm.toLowerCase()) ||
        player.name.toLowerCase().includes(searchTerm.toLowerCase())
      );
    setFilteredPlayers(filtered);
  }, [players, searchTerm]);

  // Check if MainRender is available
  useEffect(() => {
    let attempts = 0;
    const maxAttempts = 50; // 5 seconds max wait time
    
    const checkRenderer = () => {
      attempts++;
      if (window.MainRender) {
        setRendererReady(true);
      } else if (attempts < maxAttempts) {
        setTimeout(checkRenderer, 100);
      } else {
        console.warn('Renderer failed to load after 5 seconds');
        setRendererReady(false);
        setRendererFailed(true);
      }
    };
    
    // Start checking after a short delay to allow script to load
    setTimeout(checkRenderer, 500);
  }, []);

  // Handle player selection (render starts in effect when canvas is mounted)
  const handlePlayerSelect = (player: Player) => {
    setSelectedPlayer(player);
  };

  // Cleanup spectate when component unmounts or page changes
  useEffect(() => {
    return () => {
      // Stop spectate when leaving the page
      if (window.MainRender) {
        window.MainRender.stop();
      }
      fetch('https://peleg-admin/stopSpectate', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({})
      }).catch(() => {});
    };
  }, []);

  useEffect(() => {
    let aborted = false;
    (async () => {
      if (!selectedPlayer || !rendererReady) return;
      if (!selectedPlayer.isOnline || !selectedPlayer.id) return;

      const canvas = canvasRef.current;
      const mainRender = window.MainRender;
      if (!mainRender || !canvas) return;

      try {
        await fetch('https://peleg-admin/stopSpectate', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({})
        }).catch(() => {});

        const resp = await fetch('https://peleg-admin/spectatePlayer', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({
            playerId: selectedPlayer.id
          })
        });
        const result = await resp.json().catch(() => null);
        if (aborted) return;
        if (result && (result.status === 'ok' || result.success)) {
          mainRender.renderToTarget(canvas);
          setIsRendering(true);
        } else {
          setIsRendering(false);
        }
      } catch (error) {
        console.error('Error starting spectate:', error);
        setIsRendering(false);
      }
    })();

    return () => {
      aborted = true;
      if (window.MainRender) {
        try { window.MainRender.stop(); } catch {}
      }
      fetch('https://peleg-admin/stopSpectate', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({})
      }).catch(() => {});
    };
  }, [selectedPlayer, rendererReady]);

  // Stop rendering
  const handleStopRender = () => {
    if (window.MainRender) {
      window.MainRender.stop();
      setIsRendering(false);
      setSelectedPlayer(null);
      
      // Send message to server to stop spectating
      fetch('https://peleg-admin/stopSpectate', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json',
        },
        body: JSON.stringify({})
      }).catch(err => {
        console.error('Error stopping spectate:', err);
      });
    }
  };

  // Format playtime
  const formatPlaytime = (minutes: number) => {
    const hours = Math.floor(minutes / 60);
    const mins = minutes % 60;
    return `${hours}h ${mins}m`;
  };

  // Handle player actions
  const handlePlayerAction = async (action: string) => {
    if (!selectedPlayer) return;

    if (action === 'message') {
      setShowMessageModal(true);
      setShowActionsDropdown(false);
      return;
    }

    try {
      let response;
      if (action === 'slap') {
        response = await fetch('https://peleg-admin/slapPlayer', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: JSON.stringify({
            playerId: selectedPlayer.id
          })
        });
      } else if (action === 'revive') {
        response = await fetch('https://peleg-admin/revivePlayer', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: JSON.stringify({
            playerId: selectedPlayer.id
          })
        });
      } else if (action === 'bring') {
        response = await fetch('https://peleg-admin/bringPlayer', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: JSON.stringify({
            playerId: selectedPlayer.id
          })
        });
      } else {
        response = await fetch('https://peleg-admin/executeAction', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({
            action: action,
            targetId: selectedPlayer.id,
            data: {}
          })
        });
      }

      const result = await response.json();
      if (result.status === 'ok' || result.success) {
      } else {
        console.error(`Failed to execute ${action} action:`, result.message);
      }
    } catch (error) {
      console.error(`Error executing ${action} action:`, error);
    }
    setShowActionsDropdown(false);
  };

  // Handle sending message
  const handleSendMessage = async () => {
    if (!selectedPlayer || !messageText.trim()) return;

    try {
      const response = await fetch('https://peleg-admin/sendMessage', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({
          playerId: selectedPlayer.id,
          message: messageText.trim()
        })
      });

      const result = await response.json();
      if (result.status === 'ok') {
        setShowMessageModal(false);
        setMessageText('');
      } else {
        console.error('Failed to send message:', result.message);
      }
    } catch (error) {
      console.error('Error sending message:', error);
    }
  };

  if (!players || players.length === 0) {
    return (
      <div className="flex items-center justify-center h-full">
        <div className="text-center">
          <i className="fas fa-users text-[#6b7280] text-4xl mb-4"></i>
          <p className="text-[#9ca3af]">No players available</p>
        </div>
      </div>
    );
  }

  return (
    <div className="h-full flex flex-col">
      {/* Header - Compact like Dashboard/Players */}
      <div className="flex items-center justify-between mb-4">
        <h1 className="text-2xl font-bold text-white">Spectate</h1>
        {selectedPlayer && (
          <div className="flex items-center gap-3">
            <span className="text-[#9ca3af] text-sm">Viewing: <span className="text-white font-medium">{selectedPlayer.name}</span></span>
            
            {/* Actions Dropdown */}
            <div className="relative">
              <button
                onClick={() => setShowActionsDropdown(!showActionsDropdown)}
                className="px-3 py-2 bg-[#252a32] hover:bg-[#2f333d] text-white rounded border border-[#2f333d] transition-colors flex items-center gap-2 text-sm"
              >
                <i className="fas fa-bolt"></i>
                <span>Actions</span>
                <i className={`fas fa-chevron-down text-xs transition-transform ${showActionsDropdown ? 'rotate-180' : ''}`}></i>
              </button>
              
              {showActionsDropdown && (
                <>
                  <div 
                    className="fixed inset-0 z-40" 
                    onClick={() => setShowActionsDropdown(false)}
                  ></div>
                  <div className="absolute right-0 mt-2 w-48 bg-[#1e2128] border border-[#2f333d] rounded shadow-xl z-50 py-1">
                    <button
                      onClick={() => handlePlayerAction('revive')}
                      className="w-full px-4 py-2 text-left text-sm text-white hover:bg-[#252a32] flex items-center gap-2"
                    >
                      <i className="fas fa-heart text-emerald-400 w-4"></i>
                      Revive
                    </button>
                    <button
                      onClick={() => handlePlayerAction('bring')}
                      className="w-full px-4 py-2 text-left text-sm text-white hover:bg-[#252a32] flex items-center gap-2"
                    >
                      <i className="fas fa-arrow-right text-white w-4"></i>
                      Bring
                    </button>
                    <button
                      onClick={() => handlePlayerAction('message')}
                      className="w-full px-4 py-2 text-left text-sm text-white hover:bg-[#252a32] flex items-center gap-2"
                    >
                      <i className="fas fa-envelope text-amber-400 w-4"></i>
                      Message
                    </button>
                    <div className="border-t border-[#2f333d] my-1"></div>
                    <button
                      onClick={() => handlePlayerAction('slap')}
                      className="w-full px-4 py-2 text-left text-sm text-white hover:bg-[#252a32] flex items-center gap-2"
                    >
                      <i className="fas fa-hand-paper text-orange-400 w-4"></i>
                      Slap
                    </button>
                    <button
                      onClick={() => handlePlayerAction('kill')}
                      className="w-full px-4 py-2 text-left text-sm text-white hover:bg-[#252a32] flex items-center gap-2"
                    >
                      <i className="fas fa-skull text-rose-400 w-4"></i>
                      Kill
                    </button>
                  </div>
                </>
              )}
            </div>
            
            <button
              onClick={handleStopRender}
              className="px-3 py-2 bg-rose-500 hover:bg-rose-400 text-white rounded transition-colors flex items-center gap-2 text-sm"
            >
              <i className="fas fa-stop"></i>
              <span>Stop</span>
            </button>
          </div>
        )}
      </div>

      {/* Main Content - Better height distribution */}
      <div className="flex-1 flex gap-4 min-h-0">
        {/* Player List - Fixed width, proper scroll */}
        <div className="w-80 flex flex-col">
          <div className="bg-[#1e2128] rounded border border-[#2f333d] flex flex-col h-full">
            <div className="p-3 border-b border-[#2f333d]">
              <h3 className="text-sm font-medium text-white">Online Characters</h3>
              <p className="text-[#6b7280] text-xs">{filteredPlayers.length} characters</p>
            </div>
            
            {/* Search Bar */}
            <div className="p-3 border-b border-[#2f333d]">
              <div className="relative">
                <input
                  type="text"
                  placeholder="Search..."
                  value={searchTerm}
                  onChange={(e) => setSearchTerm(e.target.value)}
                  className="w-full px-3 py-2 pl-9 bg-[#252a32] border border-[#2f333d] rounded text-white text-sm placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049] transition-colors"
                />
                <i className="fas fa-search absolute left-3 top-1/2 transform -translate-y-1/2 text-[#6b7280] text-sm"></i>
              </div>
            </div>
            
            {/* Players List - Takes remaining height with scroll */}
            <div className="flex-1 overflow-y-auto custom-scrollbar p-2 space-y-1">
              {filteredPlayers.length === 0 ? (
                <div className="text-center py-8">
                  <i className="fas fa-users text-[#6b7280] text-2xl mb-2"></i>
                  <p className="text-[#6b7280] text-sm">No players found</p>
                </div>
              ) : (
                filteredPlayers.map((player) => (
                  <div
                    key={player.id}
                    onClick={() => handlePlayerSelect(player)}
                    className={`p-2.5 rounded border cursor-pointer transition-all ${
                      selectedPlayer?.id === player.id
                        ? 'border-white bg-white/10'
                        : 'border-[#2f333d] bg-[#252a32] hover:bg-[#2a2f38] hover:border-[#3a4049]'
                    }`}
                  >
                    <div className="flex items-center justify-between">
                      <div className="flex items-center gap-2 min-w-0">
                        <h4 className="font-medium text-white text-sm truncate">{player.name}</h4>
                        {player.citizenid && (
                          <span className="text-[#6b7280] text-xs shrink-0">[{player.citizenid}]</span>
                        )}
                      </div>
                      <span className="text-[#6b7280] text-xs shrink-0">#{getPlayerDisplayId(player)}</span>
                    </div>
                    <div className="text-[#6b7280] text-xs mt-1">{formatPlaytime(player.playtime)}</div>
                  </div>
                ))
              )}
            </div>
          </div>
        </div>

        {/* Canvas View - Takes remaining space */}
        <div className="flex-1 flex flex-col min-h-0">
          <div className="bg-[#1e2128] rounded border border-[#2f333d] flex flex-col h-full">
            <div className="flex-1 p-3 min-h-0 relative">
              {rendererFailed ? (
                <div className="flex items-center justify-center h-full">
                  <div className="text-center">
                    <i className="fas fa-exclamation-triangle text-amber-500 text-3xl mb-3"></i>
                    <p className="text-white font-medium mb-1">Renderer Failed to Load</p>
                    <p className="text-[#6b7280] text-sm mb-4">The player view feature is not available</p>
                    <button 
                      onClick={() => {
                        setRendererFailed(false);
                        setRendererReady(false);
                        setTimeout(() => {
                          const checkRenderer = () => {
                            if (window.MainRender) {
                              setRendererReady(true);
                            } else {
                              setTimeout(checkRenderer, 100);
                            }
                          };
                          checkRenderer();
                        }, 1000);
                      }}
                      className="px-4 py-2 bg-white hover:bg-gray-200 text-black rounded transition-colors text-sm"
                    >
                      Retry
                    </button>
                  </div>
                </div>
              ) : !rendererReady ? (
                <div className="flex items-center justify-center h-full">
                  <div className="text-center">
                    <div className="animate-spin text-white mb-3">
                      <i className="fas fa-circle-notch text-2xl"></i>
                    </div>
                    <p className="text-[#9ca3af] text-sm">Loading renderer...</p>
                  </div>
                </div>
              ) : !selectedPlayer ? (
                <div className="flex items-center justify-center h-full">
                  <div className="text-center">
                    <i className="fas fa-eye text-[#6b7280] text-5xl mb-4"></i>
                    <p className="text-white font-medium mb-1">No player selected</p>
                    <p className="text-[#6b7280] text-sm">Choose a player from the list to view their screen</p>
                  </div>
                </div>
              ) : (
                <div className="relative w-full h-full">
                  <canvas
                    ref={canvasRef}
                    className="w-full h-full border border-[#2f333d] rounded bg-black"
                  />
                  {isRendering && (
                    <div className="absolute top-3 right-3 bg-emerald-500/20 text-emerald-400 px-3 py-1.5 rounded-full text-xs flex items-center gap-2 border border-emerald-500/30">
                      <div className="w-2 h-2 bg-emerald-400 rounded-full animate-pulse"></div>
                      <span>Live</span>
                    </div>
                  )}
                </div>
              )}
            </div>
          </div>
        </div>
      </div>

      {/* Message Modal - Updated styling */}
      {showMessageModal && selectedPlayer && (
        <div className="fixed inset-0 z-50 flex items-center justify-center">
          <div className="fixed inset-0 bg-black/75" onClick={() => setShowMessageModal(false)}></div>
          <div className="relative bg-[#1e2128] rounded border border-[#2f333d] shadow-xl w-full max-w-md mx-4">
            {/* Header */}
            <div className="flex items-center justify-between p-4 border-b border-[#2f333d]">
              <h3 className="text-lg font-semibold text-white">Send Message</h3>
              <button
                onClick={() => setShowMessageModal(false)}
                className="w-8 h-8 flex items-center justify-center rounded text-[#9ca3af] hover:text-white hover:bg-[#252a32] transition-colors"
              >
                <i className="fas fa-times"></i>
              </button>
            </div>
            
            {/* Content */}
            <div className="p-4">
              <p className="text-[#9ca3af] text-sm mb-3">
                To: <span className="text-white font-medium">{selectedPlayer.name}</span>
              </p>
              <textarea
                value={messageText}
                onChange={(e) => setMessageText(e.target.value)}
                placeholder="Enter your message..."
                className="w-full h-28 px-3 py-2 bg-[#252a32] border border-[#2f333d] rounded text-white text-sm placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049] resize-none"
              />
            </div>
            
            {/* Footer */}
            <div className="flex items-center justify-end gap-3 p-4 border-t border-[#2f333d] bg-[#16181e]/50">
              <button
                onClick={() => setShowMessageModal(false)}
                className="px-4 py-2 bg-[#252a32] hover:bg-[#2f333d] text-white rounded transition-colors text-sm"
              >
                Cancel
              </button>
              <button
                onClick={handleSendMessage}
                disabled={!messageText.trim()}
                className="px-4 py-2 bg-white hover:bg-gray-200 disabled:bg-[#252a32] disabled:text-[#6b7280] disabled:cursor-not-allowed text-black rounded transition-colors text-sm"
              >
                Send Message
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};

export default PlayerView;
