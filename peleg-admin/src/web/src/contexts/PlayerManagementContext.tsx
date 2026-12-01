import { isNuiMessage } from '../useNuiEvent';
import React, { createContext, useContext, useState, useEffect } from 'react';
import { useParams, useNavigate } from 'react-router-dom';
import { usePlayers } from './PlayersContext';
import { usePlayerData } from '../hooks/usePlayerData';
import { usePlayerActions } from '../hooks/usePlayerActions';
import { usePlayerManagement } from '../hooks/usePlayerManagement';
import { usePlayerModeration } from '../hooks/usePlayerModeration';
import { useJobsAndGangs } from '../hooks/useJobsAndGangs';
import { Player, ActiveSection, ManageTab, ModerationTab, HistoryCategory } from '../types/player';

interface PlayerManagementContextType {
  // Player data
  selectedPlayer: Player | null;
  players: Player[];
  isInFiveM: boolean;
  
  // Navigation
  activeSection: ActiveSection;
  setActiveSection: (section: ActiveSection) => void;
  
  // Player data hooks
  playerData: ReturnType<typeof usePlayerData>;
  playerActions: ReturnType<typeof usePlayerActions>;
  playerManagement: ReturnType<typeof usePlayerManagement>;
  playerModeration: ReturnType<typeof usePlayerModeration>;
  jobsAndGangs: ReturnType<typeof useJobsAndGangs>;
  
  // UI state
  playerSelectorOpen: boolean;
  setPlayerSelectorOpen: (open: boolean) => void;
  showSpawnVehicleModal: boolean;
  setShowSpawnVehicleModal: (show: boolean) => void;
  showConfirmDeleteVehicleModal: boolean;
  setShowConfirmDeleteVehicleModal: (show: boolean) => void;
  showConfirmDeleteCharacterModal: boolean;
  setShowConfirmDeleteCharacterModal: (show: boolean) => void;
  vehicleToDelete: any;
  setVehicleToDelete: (vehicle: any) => void;
  vehicleModel: string;
  setVehicleModel: (model: string) => void;
  
  // Tab states
  manageActiveTab: ManageTab;
  setManageActiveTab: (tab: ManageTab) => void;
  moderationActiveTab: ModerationTab;
  setModerationActiveTab: (tab: ModerationTab) => void;
  historyCategory: HistoryCategory;
  setHistoryCategory: (category: HistoryCategory) => void;
  
  // Actions
  handlePlayerSwitch: (newPlayerId: string) => void;
  getInitials: (name: string) => string;
}

const PlayerManagementContext = createContext<PlayerManagementContextType | undefined>(undefined);

export const usePlayerManagementContext = () => {
  const context = useContext(PlayerManagementContext);
  if (!context) {
    throw new Error('usePlayerManagementContext must be used within a PlayerManagementProvider');
  }
  return context;
};

interface PlayerManagementProviderProps {
  children: React.ReactNode;
}

export const PlayerManagementProvider: React.FC<PlayerManagementProviderProps> = ({ children }) => {
  const { playerId } = useParams<{ playerId: string }>();
  const navigate = useNavigate();
  const { players, handlePlayerAction } = usePlayers();
  
  const [selectedPlayer, setSelectedPlayer] = useState<Player | null>(null);
  const [activeSection, setActiveSection] = useState<ActiveSection>('overview');
  const [isInFiveM, setIsInFiveM] = useState(false);
  
  // UI state
  const [playerSelectorOpen, setPlayerSelectorOpen] = useState(false);
  const [showSpawnVehicleModal, setShowSpawnVehicleModal] = useState(false);
  const [showConfirmDeleteVehicleModal, setShowConfirmDeleteVehicleModal] = useState(false);
  const [showConfirmDeleteCharacterModal, setShowConfirmDeleteCharacterModal] = useState(false);
  const [vehicleToDelete, setVehicleToDelete] = useState<any>(null);
  const [vehicleModel, setVehicleModel] = useState('');
  
  // Tab states
  const [manageActiveTab, setManageActiveTab] = useState<ManageTab>('items');
  const [moderationActiveTab, setModerationActiveTab] = useState<ModerationTab>('bans');
  const [historyCategory, setHistoryCategory] = useState<HistoryCategory>('warnings');

  const normalizePlayer = (player: Player): Player => {
    const trustScoreRaw = (player as any).trust_score ?? (player as any).trustScore;
    const trustScore = trustScoreRaw === undefined || trustScoreRaw === null
      ? undefined
      : Number(trustScoreRaw);
    const identifiers = player.identifiers || {};
    const normalizedId = Number.isFinite(Number(player.id))
      ? Number(player.id)
      : (Number.isFinite(Number(player.source)) ? Number(player.source) : player.id);
    const normalizedLicense = player.license || identifiers.license || '';
    const normalizedIdentifier = player.identifier || player.citizenid || normalizedLicense;

    return {
      ...player,
      id: normalizedId as Player['id'],
      source: player.source ?? (typeof normalizedId === 'number' ? normalizedId : undefined),
      license: normalizedLicense,
      citizenid: player.citizenid || normalizedIdentifier,
      identifier: normalizedIdentifier,
      ...(Number.isNaN(trustScore) ? {} : { trustScore }),
      identifiers,
      stats: player.stats || {}
    };
  };

  // Custom hooks
  const playerData = usePlayerData(selectedPlayer, isInFiveM);
  const playerActions = usePlayerActions(selectedPlayer, handlePlayerAction);
  const playerManagement = usePlayerManagement(selectedPlayer, {
    refreshPlayerMoney: playerData.fetchPlayerMoney,
    refreshPlayerJobInfo: playerData.fetchPlayerJobInfo
  });
  const playerModeration = usePlayerModeration(selectedPlayer, handlePlayerAction);
  const jobsAndGangs = useJobsAndGangs();

  // Find the selected player based on URL parameter
  useEffect(() => {
    if (playerId && players.length > 0) {
      const player = players.find(p => p.id.toString() === playerId);
      if (player) {
        setSelectedPlayer(normalizePlayer(player));
      } else {
        navigate('/players');
      }
    }
  }, [playerId, players, navigate]);

  // Check if we're in FiveM
  useEffect(() => {
    const checkFiveM = () => {
      const inFiveM = !!(window as any).GetParentResourceName || !!(window as any).invokeNative;
      setIsInFiveM(inFiveM);
    };
    checkFiveM();
  }, []);

  // Listen for player data updates from server
  useEffect(() => {
    const handleMessage = (event: MessageEvent) => {
      if (!isNuiMessage(event)) return;
      const data = event.data;
      if (data?.action === 'updatePlayerData' && data?.player && selectedPlayer && data.player.id === selectedPlayer.id) {
        setSelectedPlayer(normalizePlayer(data.player));
      } else if (data?.action === 'refreshPlayerData' && selectedPlayer && 
                 (data.playerId === selectedPlayer.id || data.identifier === selectedPlayer.identifier)) {
        // Trigger a refresh of player data by calling getPlayerData
        fetch('https://peleg-admin/getPlayerData', {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json; charset=UTF-8',
          },
          body: JSON.stringify({
            playerId: selectedPlayer.isOnline === false ? undefined : selectedPlayer.id,
            isOffline: selectedPlayer.isOnline === false,
            identifier: selectedPlayer.identifier
          })
        }).then(response => response.json())
        .then(data => {
          if (data.status === 'ok' && data.player) {
            setSelectedPlayer(normalizePlayer(data.player));
          }
        }).catch(err => {
          console.error('Error refreshing player data:', err);
        });
      }
    };
    
    window.addEventListener('message', handleMessage);
    return () => window.removeEventListener('message', handleMessage);
  }, [selectedPlayer]);

  // ---@param name - The player's name to get initials for
  const getInitials = (name: string): string => {
    return name
      .split(' ')
      .map(word => word.charAt(0))
      .join('')
      .toUpperCase()
      .slice(0, 2);
  };

  // ---@param newPlayerId - The ID of the player to switch to
  const handlePlayerSwitch = (newPlayerId: string) => {
    navigate(`/players/${newPlayerId}`);
    setPlayerSelectorOpen(false);
  };

  const value: PlayerManagementContextType = {
    // Player data
    selectedPlayer,
    players,
    isInFiveM,
    
    // Navigation
    activeSection,
    setActiveSection,
    
    // Player data hooks
    playerData,
    playerActions,
    playerManagement,
    playerModeration,
    jobsAndGangs,
    
    // UI state
    playerSelectorOpen,
    setPlayerSelectorOpen,
    showSpawnVehicleModal,
    setShowSpawnVehicleModal,
    showConfirmDeleteVehicleModal,
    setShowConfirmDeleteVehicleModal,
    showConfirmDeleteCharacterModal,
    setShowConfirmDeleteCharacterModal,
    vehicleToDelete,
    setVehicleToDelete,
    vehicleModel,
    setVehicleModel,
    
    // Tab states
    manageActiveTab,
    setManageActiveTab,
    moderationActiveTab,
    setModerationActiveTab,
    historyCategory,
    setHistoryCategory,
    
    // Actions
    handlePlayerSwitch,
    getInitials
  };

  return (
    <PlayerManagementContext.Provider value={value}>
      {children}
    </PlayerManagementContext.Provider>
  );
};
