import { useState } from 'react';
import { Player, MoneyActionType, MoneyType } from '../types/player';
import { getPlayerTargetPayload } from '../utils/playerTarget';

interface PlayerManagementRefreshers {
  refreshPlayerMoney?: () => Promise<void> | void;
  refreshPlayerJobInfo?: () => Promise<void> | void;
}

export const usePlayerManagement = (
  selectedPlayer: Player | null,
  refreshers: PlayerManagementRefreshers = {}
) => {
  const [itemName, setItemName] = useState('');
  const [itemAmount, setItemAmount] = useState(1);
  const [moneyActionType, setMoneyActionType] = useState<MoneyActionType>('give');
  const [moneyType, setMoneyType] = useState<MoneyType>('cash');
  const [moneyAmount, setMoneyAmount] = useState('');
  const [selectedJob, setSelectedJob] = useState('');
  const [selectedJobGrade, setSelectedJobGrade] = useState(0);
  const [selectedGang, setSelectedGang] = useState('');
  const [selectedGangGrade, setSelectedGangGrade] = useState(0);
  const [selectedGroup, setSelectedGroup] = useState('');

  // ---@param action - Give item to player
  const handleGiveItem = async () => {
    if (!selectedPlayer || !itemName.trim() || itemAmount <= 0) return;

    try {
      const response = await fetch('https://peleg-admin/giveItem', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({
          playerId: selectedPlayer.id,
          itemName: itemName.trim(),
          amount: itemAmount,
          metadata: {}
        })
      });
      
      const data = await response.json();
      if (data.status === 'ok') {
        setItemName('');
        setItemAmount(1);
      }
    } catch (err) {
      console.error('Error giving item:', err);
    }
  };

  // ---@param action - Handle money action (give or set)
  const handleMoneyAction = async () => {
    if (!selectedPlayer || !moneyAmount || parseFloat(moneyAmount) <= 0) return;

    const amount = parseFloat(moneyAmount);
    const endpoint = moneyActionType === 'give' ? 'giveMoney' : 'setMoney';
    const target = getPlayerTargetPayload(selectedPlayer);

    try {
      const response = await fetch(`https://peleg-admin/${endpoint}`, {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({
          playerId: target.playerId,
          isOffline: target.isOffline,
          identifier: target.identifier,
          moneyType: moneyType,
          amount: amount
        })
      });
      
      const data = await response.json();
      if (data.status === 'ok') {
        setMoneyAmount('');
        await refreshers.refreshPlayerMoney?.();
      }
    } catch (err) {
      console.error('Error with money action:', err);
    }
  };

  // ---@param action - Set player job
  const handleSetJob = async () => {
    const jobName = selectedJob.trim();
    if (!selectedPlayer || !jobName) return;
    const target = getPlayerTargetPayload(selectedPlayer);

    try {
      const response = await fetch('https://peleg-admin/setJob', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({
          playerId: target.playerId,
          isOffline: target.isOffline,
          identifier: target.identifier,
          jobName,
          grade: selectedJobGrade
        })
      });
      
      const data = await response.json();
      if (data.status === 'ok') {
        setSelectedJob('');
        setSelectedJobGrade(0);
        await refreshers.refreshPlayerJobInfo?.();
      }
    } catch (err) {
      console.error('Error setting job:', err);
    }
  };

  // ---@param action - Set player gang
  const handleSetGang = async () => {
    const gangName = selectedGang.trim();
    if (!selectedPlayer || !gangName) return;
    const target = getPlayerTargetPayload(selectedPlayer);

    try {
      const response = await fetch('https://peleg-admin/setGang', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({
          playerId: target.playerId,
          isOffline: target.isOffline,
          identifier: target.identifier,
          gangName,
          grade: selectedGangGrade
        })
      });
      
      const data = await response.json();
      if (data.status === 'ok') {
        setSelectedGang('');
        setSelectedGangGrade(0);
        await refreshers.refreshPlayerJobInfo?.();
      }
    } catch (err) {
      console.error('Error setting gang:', err);
    }
  };

  const handleAddGroup = async () => {
    if (!selectedPlayer || !selectedGroup) return;
    const target = getPlayerTargetPayload(selectedPlayer);

    try {
      const response = await fetch('https://peleg-admin/addGroup', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({
          playerId: target.playerId,
          isOffline: target.isOffline,
          identifier: target.identifier,
          groupName: selectedGroup
        })
      });

      const data = await response.json();
      if (data.status === 'ok') {
        setSelectedGroup('');
        await refreshers.refreshPlayerJobInfo?.();
      }
    } catch (err) {
      console.error('Error adding vRP group:', err);
    }
  };

  const handleRemoveGroup = async (groupName: string) => {
    if (!selectedPlayer || !groupName) return;
    const target = getPlayerTargetPayload(selectedPlayer);

    try {
      const response = await fetch('https://peleg-admin/removeGroup', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({
          playerId: target.playerId,
          isOffline: target.isOffline,
          identifier: target.identifier,
          groupName
        })
      });

      const data = await response.json();
      if (data.status === 'ok') {
        await refreshers.refreshPlayerJobInfo?.();
      }
    } catch (err) {
      console.error('Error removing vRP group:', err);
    }
  };

  return {
    // State
    itemName,
    setItemName,
    itemAmount,
    setItemAmount,
    moneyActionType,
    setMoneyActionType,
    moneyType,
    setMoneyType,
    moneyAmount,
    setMoneyAmount,
    selectedJob,
    setSelectedJob,
    selectedJobGrade,
    setSelectedJobGrade,
    selectedGang,
    setSelectedGang,
    selectedGangGrade,
    setSelectedGangGrade,
    selectedGroup,
    setSelectedGroup,
    
    // Actions
    handleGiveItem,
    handleMoneyAction,
    handleSetJob,
    handleSetGang,
    handleAddGroup,
    handleRemoveGroup
  };
};
