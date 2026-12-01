import { useState } from 'react';
import { Player } from '../types/player';

export const usePlayerActions = (selectedPlayer: Player | null, handlePlayerAction: any) => {
  const [isLoading, setIsLoading] = useState(false);

  // ---@param action - The action to perform
  const handleTeleportToPlayer = () => {
    if (selectedPlayer) {
      handlePlayerAction('teleportToPlayer', selectedPlayer.id);
    }
  };

  // ---@param action - The action to perform
  const handleBringPlayer = () => {
    if (selectedPlayer) {
      handlePlayerAction('bringPlayer', selectedPlayer.id);
    }
  };

  // ---@param action - The action to perform
  const handleHealPlayer = () => {
    if (selectedPlayer) {
      handlePlayerAction('healPlayer', selectedPlayer.id);
    }
  };

  // ---@param action - The action to perform
  const handleSpectatePlayer = () => {
    if (selectedPlayer) {
      handlePlayerAction('spectatePlayer', selectedPlayer.id);
    }
  };

  // ---@param action - The action to perform
  const handleFreezePlayer = () => {
    if (selectedPlayer) {
      handlePlayerAction('freezePlayer', selectedPlayer.id);
    }
  };

  // ---@param action - The action to perform
  const handleCuff = (action: 'cuff' | 'uncuff') => {
    if (selectedPlayer) {
      handlePlayerAction(action, selectedPlayer.id);
    }
  };

  // ---@param action - The action to perform
  const handleScreenshot = () => {
    if (selectedPlayer) {
      handlePlayerAction('screenshot', selectedPlayer.id);
    }
  };

  // ---@param action - The action to perform
  const handleKill = () => {
    if (selectedPlayer) {
      handlePlayerAction('kill', selectedPlayer.id);
    }
  };

  // ---@param vehicle - The vehicle to delete
  const handleDeleteVehicle = async (vehicle: any) => {
    if (!selectedPlayer) return;
    
    setIsLoading(true);
    try {
      await fetch('https://peleg-admin/deleteVehicle', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({
          playerId: selectedPlayer.id,
          vehicleId: vehicle.id
        })
      });
    } catch (err) {
      console.error('Error deleting vehicle:', err);
    } finally {
      setIsLoading(false);
    }
  };

  const handleDeleteVehicleCurrent = async () => {
    if (!selectedPlayer) return;
    setIsLoading(true);
    try {
      await fetch('https://peleg-admin/deleteCurrentVehicle', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({
          playerId: selectedPlayer.id
        })
      });
    } catch (err) {
      console.error('Error deleting current vehicle:', err);
    } finally {
      setIsLoading(false);
    }
  };

  const handleSpawnVehicle = async (model: string) => {
    if (!selectedPlayer) return;
    
    setIsLoading(true);
    try {
      await fetch('https://peleg-admin/spawnVehicleForPlayerLive', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({
          playerId: selectedPlayer.id,
          model: model
        })
      });
    } catch (err) {
      console.error('Error spawning vehicle:', err);
    } finally {
      setIsLoading(false);
    }
  };

  const postSimple = async (endpoint: string) => {
    if (!selectedPlayer) return;
    try {
      await fetch(`https://peleg-admin/${endpoint}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify({ playerId: selectedPlayer.id })
      });
    } catch (err) {
      console.error(`Error calling ${endpoint}:`, err);
    }
  };

  const handleBurn = () => postSimple('burnPlayer');
  const handleExplode = () => postSimple('explodePlayer');
  const handleSlap = () => postSimple('slapPlayer');
  const handleOpenClothing = () => postSimple('openClothing');
  const handleGiveFood = () => postSimple('giveFood');
  const handleGiveWater = () => postSimple('giveWater');
  const handleDeleteCharacter = () => postSimple('deleteCharacter');

  return {
    isLoading,
    handleTeleportToPlayer,
    handleBringPlayer,
    handleHealPlayer,
    handleSpectatePlayer,
    handleFreezePlayer,
    handleCuff,
    handleScreenshot,
    handleKill,
    handleDeleteVehicle,
    handleDeleteVehicleCurrent,
    handleSpawnVehicle,
    handleBurn,
    handleExplode,
    handleSlap,
    handleOpenClothing,
    handleGiveFood,
    handleGiveWater,
    handleDeleteCharacter
  };
};
