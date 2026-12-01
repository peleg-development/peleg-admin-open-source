import React, { memo } from 'react';
import { usePlayerManagementContext } from '../../contexts/PlayerManagementContext';
import PlayerOverview from '../../pages/subpages/PlayerOverview';
import PlayerInventory from '../../pages/subpages/PlayerInventory';
import PlayerVehicles from '../../pages/subpages/PlayerVehicles';
import PlayerHistory from '../../pages/subpages/PlayerHistory';
import PlayerManage from '../../pages/subpages/PlayerManage';
import PlayerModeration from '../../pages/subpages/PlayerModeration';
import PlayerActions from '../../pages/subpages/PlayerActions';
import PlayerStats from '../../pages/subpages/PlayerStats';

const PlayerManagementContent: React.FC = () => {
  const {
    selectedPlayer,
    activeSection,
    playerData,
    playerManagement,
    playerModeration,
    manageActiveTab,
    setManageActiveTab,
    moderationActiveTab,
    setModerationActiveTab,
    historyCategory,
    setHistoryCategory,
    playerActions,
    jobsAndGangs,
    isInFiveM,
    setShowSpawnVehicleModal,
    setShowConfirmDeleteCharacterModal
  } = usePlayerManagementContext();

  if (!selectedPlayer) {
    return (
      <div className="flex items-center justify-center h-full">
        <div className="text-center">
          <div className="text-[#6b7280] mb-4">Loading player data...</div>
        </div>
      </div>
    );
  }

  const sectionConfig: Record<string, { label: string; icon: string; desc: string }> = {
    overview: { label: 'Overview', icon: 'fa-user', desc: 'Player info & statistics' },
    stats: { label: 'Statistics', icon: 'fa-chart-simple', desc: 'Skills & progression' },
    inventory: { label: 'Inventory', icon: 'fa-box-open', desc: 'Items & belongings' },
    vehicles: { label: 'Vehicles', icon: 'fa-car', desc: 'Owned vehicles' },
    history: { label: 'History', icon: 'fa-clock-rotate-left', desc: 'Activity log' },
    manage: { label: 'Manage', icon: 'fa-user-pen', desc: 'Give items, money, set job' },
    moderation: { label: 'Moderation', icon: 'fa-gavel', desc: 'Ban, jail, warn player' },
    actions: { label: 'Actions', icon: 'fa-bolt', desc: 'Quick admin actions' },
  };

  const currentSection = sectionConfig[activeSection];

  const renderContent = () => {
    switch (activeSection) {
      case 'overview':
        return (
          <PlayerOverview 
            selectedPlayer={selectedPlayer} 
            playerMoney={playerData.playerMoney}
            playerIdentifiers={selectedPlayer.identifiers || {}}
          />
        );

      case 'stats':
        return (
          <PlayerStats 
            selectedPlayer={selectedPlayer}
            playerStats={playerData.playerStats}
            isInFiveM={isInFiveM}
          />
        );

      case 'inventory':
        return (
          <PlayerInventory 
            selectedPlayer={selectedPlayer}
            playerInventory={playerData.playerInventory}
            inventoryMeta={playerData.playerInventoryMeta}
            isInFiveM={isInFiveM}
            onRefreshInventory={playerData.fetchPlayerInventory}
          />
        );

      case 'vehicles':
        return (
          <PlayerVehicles 
            selectedPlayer={selectedPlayer}
            playerVehicles={playerData.playerVehicles}
            onRefreshVehicles={playerData.fetchPlayerVehicles}
          />
        );

      case 'history':
        return (
          <PlayerHistory 
            selectedPlayer={selectedPlayer}
            playerHistory={playerData.playerHistory}
            historyCategory={historyCategory}
            onCategoryChange={setHistoryCategory}
            onRefreshHistory={playerData.fetchPlayerHistory}
          />
        );

      case 'manage':
        return (
          <PlayerManage 
            selectedPlayer={selectedPlayer}
            manageActiveTab={manageActiveTab}
            onTabChange={setManageActiveTab}
            itemName={playerManagement.itemName}
            setItemName={playerManagement.setItemName}
            itemAmount={playerManagement.itemAmount}
            setItemAmount={playerManagement.setItemAmount}
            onGiveItem={playerManagement.handleGiveItem}
            playerMoney={playerData.playerMoney}
            moneyActionType={playerManagement.moneyActionType}
            setMoneyActionType={playerManagement.setMoneyActionType}
            moneyType={playerManagement.moneyType}
            setMoneyType={playerManagement.setMoneyType}
            moneyAmount={playerManagement.moneyAmount}
            setMoneyAmount={playerManagement.setMoneyAmount}
            onMoneyAction={playerManagement.handleMoneyAction}
            jobs={jobsAndGangs.jobs}
            groups={jobsAndGangs.groups}
            selectedJob={playerManagement.selectedJob}
            setSelectedJob={playerManagement.setSelectedJob}
            selectedJobGrade={playerManagement.selectedJobGrade}
            setSelectedJobGrade={playerManagement.setSelectedJobGrade}
            onSetJob={playerManagement.handleSetJob}
            gangs={jobsAndGangs.gangs}
            selectedGang={playerManagement.selectedGang}
            setSelectedGang={playerManagement.setSelectedGang}
            selectedGangGrade={playerManagement.selectedGangGrade}
            setSelectedGangGrade={playerManagement.setSelectedGangGrade}
            onSetGang={playerManagement.handleSetGang}
            selectedGroup={playerManagement.selectedGroup}
            setSelectedGroup={playerManagement.setSelectedGroup}
            onAddGroup={playerManagement.handleAddGroup}
            onRemoveGroup={playerManagement.handleRemoveGroup}
            currentPlayerJob={playerData.currentPlayerJob}
            currentPlayerGang={playerData.currentPlayerGang}
            currentPlayerGroups={playerData.currentPlayerGroups}
            showJobManagement={jobsAndGangs.showJobManagement}
            showGangManagement={jobsAndGangs.showGangManagement}
            showGroupManagement={jobsAndGangs.showGroupManagement}
            useJobTextInput={jobsAndGangs.useJobTextInput}
            useGangTextInput={jobsAndGangs.useGangTextInput}
            managementTabLabel={jobsAndGangs.managementTabLabel}
            managementTabIcon={jobsAndGangs.managementTabIcon}
          />
        );

      case 'moderation':
        return (
          <PlayerModeration 
            selectedPlayer={selectedPlayer}
            playerIdentifiers={selectedPlayer.identifiers || {}}
            moderationActiveTab={moderationActiveTab}
            onTabChange={setModerationActiveTab}
            banReason={playerModeration.banReason}
            setBanReason={playerModeration.setBanReason}
            banDuration={playerModeration.banDuration}
            setBanDuration={playerModeration.setBanDuration}
            banDurationType={playerModeration.banDurationType}
            setBanDurationType={playerModeration.setBanDurationType}
            onBanPlayer={playerModeration.handleBanPlayer}
            jailReason={playerModeration.jailReason}
            setJailReason={playerModeration.setJailReason}
            jailDuration={playerModeration.jailDuration}
            setJailDuration={playerModeration.setJailDuration}
            jailDurationType={playerModeration.jailDurationType}
            setJailDurationType={playerModeration.setJailDurationType}
            onJailPlayer={playerModeration.handleJailPlayer}
            isJailed={!!(selectedPlayer as any)?.adminJail?.endsAt && (Date.now() / 1000) < Number((selectedPlayer as any).adminJail.endsAt)}
            comserveReason={playerModeration.comserveReason}
            setComserveReason={playerModeration.setComserveReason}
            comserveTasks={playerModeration.comserveTasks}
            setComserveTasks={playerModeration.setComserveTasks}
            comserveApplyClothing={playerModeration.comserveApplyClothing}
            setComserveApplyClothing={playerModeration.setComserveApplyClothing}
            onComservePlayer={playerModeration.handleComservePlayer}
            warningReason={playerModeration.warningReason}
            setWarningReason={playerModeration.setWarningReason}
            warningDuration={playerModeration.warningDuration}
            setWarningDuration={playerModeration.setWarningDuration}
            warningDurationType={playerModeration.warningDurationType}
            setWarningDurationType={playerModeration.setWarningDurationType}
            onWarnPlayer={playerModeration.handleWarnPlayer}
            messageText={playerModeration.messageText}
            setMessageText={playerModeration.setMessageText}
            onSendMessage={playerModeration.handleSendMessage}
          />
        );

      case 'actions':
        return (
          <PlayerActions 
            selectedPlayer={selectedPlayer}
            onTeleportToPlayer={playerActions.handleTeleportToPlayer}
            onBringPlayer={playerActions.handleBringPlayer}
            onHealPlayer={playerActions.handleHealPlayer}
            onSpectatePlayer={playerActions.handleSpectatePlayer}
            onFreezePlayer={playerActions.handleFreezePlayer}
            onCuff={playerActions.handleCuff}
            onScreenshot={playerActions.handleScreenshot}
            onKill={playerActions.handleKill}
            onSpawnVehicle={() => setShowSpawnVehicleModal(true)}
            onBurn={playerActions.handleBurn}
            onSlap={playerActions.handleSlap}
            onOpenClothing={playerActions.handleOpenClothing}
            onGiveFood={playerActions.handleGiveFood}
            onGiveWater={playerActions.handleGiveWater}
            onExplode={playerActions.handleExplode}
            onDeleteVehicle={playerActions.handleDeleteVehicleCurrent}
            onDeleteCharacter={() => setShowConfirmDeleteCharacterModal(true)}
          />
        );

      default:
        return null;
    }
  };

  return (
    <div className="flex-1 flex flex-col overflow-hidden">
      {/* Clean Header */}
      <div className="bg-[#1e2128] border-b border-[#2f333d] px-6 py-4">
        <div className="flex items-center gap-3">
          <div className="w-10 h-10 rounded bg-[#252a32] flex items-center justify-center">
            <i className={`fas ${currentSection?.icon} text-white`}></i>
          </div>
          <div>
            <h2 className="text-lg font-semibold text-white">
              {currentSection?.label}
            </h2>
            <p className="text-[#6b7280] text-xs">{currentSection?.desc}</p>
          </div>
        </div>
      </div>

      {/* Content */}
      <div className="bg-[#16181e] flex-1 overflow-auto p-6 custom-scrollbar">
        {renderContent()}
      </div>
    </div>
  );
};

export default memo(PlayerManagementContent);
