import { useState } from 'react';
import { Player, DurationType } from '../types/player';

export const usePlayerModeration = (selectedPlayer: Player | null, handlePlayerAction: any) => {
  const [banReason, setBanReason] = useState('');
  const [banDuration, setBanDuration] = useState('');
  const [banDurationType, setBanDurationType] = useState<DurationType>('days');
  const [jailReason, setJailReason] = useState('');
  const [jailDuration, setJailDuration] = useState('1');
  const [jailDurationType, setJailDurationType] = useState<DurationType>('hours');
  const [comserveReason, setComserveReason] = useState('');
  const [comserveTasks, setComserveTasks] = useState('10');
  const [comserveApplyClothing, setComserveApplyClothing] = useState(false);
  const [warningReason, setWarningReason] = useState('');
  const [warningDuration, setWarningDuration] = useState('1');
  const [warningDurationType, setWarningDurationType] = useState<DurationType>('days');
  const [messageText, setMessageText] = useState('');

  // ---@param action - Handle ban player
  const handleBanPlayer = () => {
    if (!selectedPlayer || !banReason.trim()) return;

    const duration = banDurationType === 'permanent' ? 0 : parseInt(banDuration);
    handlePlayerAction('banPlayer', selectedPlayer.id, { 
      reason: banReason.trim(), 
      duration: duration,
      durationType: banDurationType
    });
    setBanReason('');
    setBanDuration('1');
    setBanDurationType('days');
  };

  // ---@param action - Handle jail player
  const handleJailPlayer = () => {
    if (!selectedPlayer || !jailReason.trim()) return;

    const duration = jailDurationType === 'permanent' ? 0 : parseInt(jailDuration);
    const isCurrentlyJailed = !!(selectedPlayer as any)?.adminJail && !!(selectedPlayer as any).adminJail.endsAt && (Date.now()/1000) < (selectedPlayer as any).adminJail.endsAt;
    
    handlePlayerAction('jailPlayer', selectedPlayer.id, { 
      action: isCurrentlyJailed ? 'unjail' : 'jail',
      reason: isCurrentlyJailed ? 'Removed from admin jail' : jailReason.trim(),
      duration: isCurrentlyJailed ? 0 : duration
    });
    setJailReason('');
    setJailDuration('1');
  };

  // ---@param action - Handle warn player
  const handleWarnPlayer = () => {
    if (!selectedPlayer || !warningReason.trim()) return;

    const duration = warningDurationType === 'permanent' ? 0 : parseInt(warningDuration);
    handlePlayerAction('warnPlayer', selectedPlayer.id, { 
      reason: warningReason.trim(), 
      duration: duration,
      durationType: warningDurationType
    });
    setWarningReason('');
    setWarningDuration('1');
    setWarningDurationType('days');
  };

  const handleComservePlayer = () => {
    if (!selectedPlayer) return;

    const activeComserve = (selectedPlayer as any)?.comserve;
    const hasActiveComserve = !!activeComserve?.active && (Number(activeComserve?.remaining) || 0) > 0;

    if (hasActiveComserve) {
      handlePlayerAction('removeComservePlayer', selectedPlayer.id, {
        reason: comserveReason.trim() || 'Removed by staff'
      });
      setComserveReason('');
      setComserveApplyClothing(false);
      return;
    }

    if (!comserveReason.trim()) return;

    const tasks = Math.max(1, parseInt(comserveTasks, 10) || 1);
    handlePlayerAction('comservePlayer', selectedPlayer.id, {
      reason: comserveReason.trim(),
      tasks,
      applyClothing: comserveApplyClothing
    });
    setComserveReason('');
    setComserveTasks('10');
    setComserveApplyClothing(false);
  };

  // ---@param action - Handle send message
  const handleSendMessage = () => {
    if (!selectedPlayer || !messageText.trim()) return;

    handlePlayerAction('sendMessage', selectedPlayer.id, { 
      message: messageText.trim() 
    });
    setMessageText('');
  };

  return {
    // State
    banReason,
    setBanReason,
    banDuration,
    setBanDuration,
    banDurationType,
    setBanDurationType,
    jailReason,
    setJailReason,
    jailDuration,
    setJailDuration,
    jailDurationType,
    setJailDurationType,
    comserveReason,
    setComserveReason,
    comserveTasks,
    setComserveTasks,
    comserveApplyClothing,
    setComserveApplyClothing,
    warningReason,
    setWarningReason,
    warningDuration,
    setWarningDuration,
    warningDurationType,
    setWarningDurationType,
    messageText,
    setMessageText,
    
    // Actions
    handleBanPlayer,
    handleJailPlayer,
    handleComservePlayer,
    handleWarnPlayer,
    handleSendMessage
  };
};
