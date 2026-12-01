import React from 'react';
import { PlayerManagementProvider } from '../contexts/PlayerManagementContext';
import PlayerManagementSidebar from '../components/player-management/PlayerManagementSidebar';
import PlayerManagementContent from '../components/player-management/PlayerManagementContent';
import PlayerManagementModals from '../components/player-management/PlayerManagementModals';

const PlayerManagement: React.FC = () => {
  return (
    <PlayerManagementProvider>
      <div className="h-full flex rounded-xl overflow-hidden bg-secondary-800/60 border border-secondary-700/50">
        <PlayerManagementSidebar />
        <PlayerManagementContent />
        <PlayerManagementModals />
      </div>
    </PlayerManagementProvider>
  );
};

export default PlayerManagement;