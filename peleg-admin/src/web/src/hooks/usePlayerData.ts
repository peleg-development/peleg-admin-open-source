import { isNuiMessage } from '../useNuiEvent';
import { useState, useEffect } from 'react';
import { Player, PlayerMoney, PlayerJob, PlayerGang, PlayerGroup, PlayerHistory, InventoryMeta } from '../types/player';
import useNuiEvent from '../useNuiEvent';
import { getPlayerTargetPayload } from '../utils/playerTarget';

export const usePlayerData = (selectedPlayer: Player | null, isInFiveM: boolean) => {
  const [playerMoney, setPlayerMoney] = useState<PlayerMoney>({ cash: 0, bank: 0, crypto: 0 });
  const [currentPlayerJob, setCurrentPlayerJob] = useState<PlayerJob>({ name: 'unemployed', grade: 0 });
  const [currentPlayerGang, setCurrentPlayerGang] = useState<PlayerGang>({ name: 'none', grade: 0 });
  const [currentPlayerGroups, setCurrentPlayerGroups] = useState<PlayerGroup[]>([]);
  const [playerStats, setPlayerStats] = useState<any>(null);
  const [playerInventory, setPlayerInventory] = useState<any[]>([]);
  const [playerInventoryMeta, setPlayerInventoryMeta] = useState<InventoryMeta>({});
  const [playerVehicles, setPlayerVehicles] = useState<any[]>([]);
  const [playerHistory, setPlayerHistory] = useState<PlayerHistory>({
    warnings: [],
    bans: [],
    kicks: [],
    adminJail: { active: null, history: [] },
    comserve: { active: null, history: [] }
  });

  // Listen for vehicle updates from Lua
  useNuiEvent('updatePlayerVehicles', (data: any) => {
    if (data && data.vehicles && selectedPlayer && data.playerId === selectedPlayer.id) {
      setPlayerVehicles(data.vehicles);
    }
  });

  // Listen for vehicle refresh requests
  useEffect(() => {
    const handleMessage = (event: MessageEvent) => {
      if (!isNuiMessage(event)) return;
      const data = event.data;
      if (data?.action === 'refreshPlayerVehicles' && selectedPlayer && data.playerId === selectedPlayer.id) {
        fetchPlayerVehicles();
      }
    };
    
    window.addEventListener('message', handleMessage);
    return () => window.removeEventListener('message', handleMessage);
  }, [selectedPlayer]);

  // ---@param action - Fetch player money
  const fetchPlayerMoney = async () => {
    if (!selectedPlayer) return;
    const target = getPlayerTargetPayload(selectedPlayer);

    try {
      const response = await fetch('https://peleg-admin/getPlayerMoney', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({
          playerId: target.playerId,
          isOffline: target.isOffline,
          identifier: target.identifier
        })
      });
      
      const data = await response.json();
      if (data.status === 'ok' && data.money) {
        setPlayerMoney({
          cash: typeof data.money.cash === 'number' ? data.money.cash : 0,
          bank: typeof data.money.bank === 'number' ? data.money.bank : 0,
          crypto: typeof data.money.crypto === 'number' ? data.money.crypto : 0
        });
      }
    } catch (err) {
      console.error('Error fetching player money:', err);
      setPlayerMoney({ cash: 0, bank: 0, crypto: 0 });
    }
  };

  // ---@param action - Fetch player job info
  const fetchPlayerJobInfo = async () => {
    if (!selectedPlayer) return;
    const target = getPlayerTargetPayload(selectedPlayer);

    try {
      const response = await fetch('https://peleg-admin/getPlayerJobInfo', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({
          playerId: target.playerId,
          isOffline: target.isOffline,
          identifier: target.identifier
        })
      });
      
      const data = await response.json();
      if (data.status === 'ok' && data.jobInfo) {
        setCurrentPlayerJob({
          name: data.jobInfo.job?.name || 'unemployed',
          grade: data.jobInfo.job?.grade || 0
        });
        setCurrentPlayerGang({
          name: data.jobInfo.gang?.name || 'none',
          grade: data.jobInfo.gang?.grade || 0
        });
        setCurrentPlayerGroups(Array.isArray(data.jobInfo.groups) ? data.jobInfo.groups : []);
      }
    } catch (err) {
      console.error('Error fetching player job info:', err);
    }
  };

  // ---@param action - Fetch player stats (stats come from getPlayerData, not separate endpoint)
  const fetchPlayerStats = async () => {
    // Stats are already included in the getPlayerData response
    // This function is kept for compatibility but doesn't need to do anything
    // The stats will be set when the player data is updated via updatePlayerData message
  };

  // ---@param action - Fetch player inventory
  const fetchPlayerInventory = async () => {
    if (!selectedPlayer) return;
    const target = getPlayerTargetPayload(selectedPlayer);

    try {
      const response = await fetch('https://peleg-admin/getPlayerInventory', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({
          playerId: target.playerId,
          isOffline: target.isOffline,
          identifier: target.identifier
        })
      });
      
      const data = await response.json();
      if (data.status === 'ok' && data.inventory) {
        setPlayerInventory(data.inventory);
        setPlayerInventoryMeta(data.inventoryMeta || {});
      }
    } catch (err) {
      console.error('Error fetching player inventory:', err);
      setPlayerInventoryMeta({});
    }
  };

  // ---@param action - Fetch player vehicles
  const fetchPlayerVehicles = async () => {
    if (!selectedPlayer) return;
    const target = getPlayerTargetPayload(selectedPlayer);

    try {
      const response = await fetch('https://peleg-admin/getPlayerVehicles', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({
          playerId: target.playerId,
          isOffline: target.isOffline,
          identifier: target.identifier
        })
      });
      
      const data = await response.json();
      if (data.status === 'ok' && data.vehicles) {
        setPlayerVehicles(data.vehicles);
      }
    } catch (err) {
      console.error('Error fetching player vehicles:', err);
    }
  };

  // ---@param action - Fetch player history
  const fetchPlayerHistory = async () => {
    if (!selectedPlayer) return;
    const target = getPlayerTargetPayload(selectedPlayer);

    try {
      const response = await fetch('https://peleg-admin/getPlayerHistory', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({
          playerId: target.playerId,
          isOffline: target.isOffline,
          identifier: target.identifier
        })
      });
      
      const data = await response.json();
      if (data.status === 'ok') {
        // The server returns warnings, bans, kicks directly, not in a 'history' property
        const historyData = {
          warnings: data.warnings || [],
          bans: data.bans || [],
          kicks: data.kicks || [],
          adminJail: data.adminJail || { active: null, history: [] },
          comserve: data.comserve || { active: null, history: [] }
        };
        setPlayerHistory(historyData);
      }
    } catch (err) {
      console.error('Error fetching player history:', err);
    }
  };

  // Fetch all player data when selected player changes
  useEffect(() => {
    if (selectedPlayer) {
      fetchPlayerMoney();
      fetchPlayerJobInfo();
      fetchPlayerHistory();
      if (isInFiveM) {
        fetchPlayerInventory();
        fetchPlayerVehicles();
      }
    }
  }, [selectedPlayer, isInFiveM]);

  // Listen for player data updates from server
  useNuiEvent('updatePlayerData', (data: any) => {
    if (data?.player && selectedPlayer && data.player.id === selectedPlayer.id) {
      // Update player stats when player data is received
      if (data.player.stats) {
        setPlayerStats(data.player.stats);
      }
      // Update player money when player data is received
      if (data.player.money) {
        setPlayerMoney(data.player.money);
      }
      // Update player job when player data is received
      if (data.player.job) {
        setCurrentPlayerJob(data.player.job);
      }
      // Update player gang when player data is received
      if (data.player.gang) {
        setCurrentPlayerGang(data.player.gang);
      }
      if (Array.isArray(data.player.groups)) {
        setCurrentPlayerGroups(data.player.groups);
      }
    }
  });

  // Listen for refresh requests and refetch all data
  useEffect(() => {
    const handleMessage = (event: MessageEvent) => {
      if (!isNuiMessage(event)) return;
      const data = event.data;
      if (data?.action === 'refreshPlayerData' && selectedPlayer && 
          (data.playerId === selectedPlayer.id || data.identifier === selectedPlayer.identifier)) {
        // Refetch all data
        fetchPlayerMoney();
        fetchPlayerJobInfo();
        fetchPlayerHistory();
        if (isInFiveM) {
          fetchPlayerInventory();
          fetchPlayerVehicles();
        }
      }
    };
    
    window.addEventListener('message', handleMessage);
    return () => window.removeEventListener('message', handleMessage);
  }, [selectedPlayer, isInFiveM]);

  // Listen for NUI refresh events from client
  useNuiEvent('refreshPlayerData', (data: any) => {
    if (data && selectedPlayer && data.playerId === selectedPlayer.id) {
      // Refetch all data
      fetchPlayerMoney();
      fetchPlayerJobInfo();
      fetchPlayerHistory();
      if (isInFiveM) {
        fetchPlayerInventory();
        fetchPlayerVehicles();
      }
    }
  });

  // Listen for player history updates from server
  useNuiEvent('updatePlayerHistory', (data: any) => {
    if (data?.history) {
      // The client sends the history data in the correct structure already
      setPlayerHistory(data.history);
    }
  });

  return {
    playerMoney,
    currentPlayerJob,
    currentPlayerGang,
    currentPlayerGroups,
    playerStats,
    playerInventory,
    playerInventoryMeta,
    playerVehicles,
    playerHistory,
    fetchPlayerMoney,
    fetchPlayerJobInfo,
    fetchPlayerStats,
    fetchPlayerInventory,
    fetchPlayerVehicles,
    fetchPlayerHistory
  };
};
