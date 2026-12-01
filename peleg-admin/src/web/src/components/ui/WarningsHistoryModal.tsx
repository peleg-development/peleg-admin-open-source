import React, { useState } from 'react';

interface Warning {
  reason: string;
  admin: string;
  date?: string;
  expirationTime?: number;
  adminIdentifier?: string;
}

interface Ban {
  reason: string;
  admin: string;
  date?: string;
  expirationTime?: number;
  adminIdentifier?: string;
}

interface ComserveRecord {
  reason?: string;
  admin?: string;
  assignedAt?: string | number;
  completedAt?: string | number;
  total?: number;
  remaining?: number;
  status?: string;
}

interface WarningsHistoryModalProps {
  isOpen: boolean;
  onClose: () => void;
  playerName: string;
  warnings: Warning[];
  bans: Ban[];
  onRemoveWarning?: (warningIndex: number) => void;
  onRemoveBan?: (banIndex: number) => void;
  adminJail?: {
    active?: Ban;
    history?: Ban[];
  };
  comserve?: {
    active?: ComserveRecord;
    history?: ComserveRecord[];
  };
}

const WarningsHistoryModal: React.FC<WarningsHistoryModalProps> = ({ isOpen, onClose, playerName, warnings, bans, onRemoveWarning, onRemoveBan, adminJail, comserve }) => {
  const [activeCategory, setActiveCategory] = useState<'warnings' | 'bans' | 'adminjail' | 'comserve'>('warnings');
  const [showConfirmModal, setShowConfirmModal] = useState(false);
  const [confirmAction, setConfirmAction] = useState<{
    type: 'warning' | 'ban';
    index: number;
    item: Warning | Ban;
  } | null>(null);
  const [localWarnings, setLocalWarnings] = useState<Warning[]>(warnings);
  const [localBans, setLocalBans] = useState<Ban[]>(bans);

  // Update local state when props change
  React.useEffect(() => {
    setLocalWarnings(warnings);
    setLocalBans(bans);
  }, [warnings, bans]);

  if (!isOpen) return null;

  const formatDate = (dateValue?: string | number) => {
    if (dateValue === undefined || dateValue === null || dateValue === '') return 'Unknown date';
    const date = typeof dateValue === 'number'
      ? new Date((dateValue > 1000000000000 ? dateValue : dateValue * 1000))
      : new Date(dateValue);
    if (Number.isNaN(date.getTime())) return 'Unknown date';
    return date.toLocaleDateString() + ' ' + date.toLocaleTimeString();
  };

  const getWarningStatus = (expirationTime?: number) => {
    if (!expirationTime) return { status: 'Permanent', color: 'text-red-400', bgColor: 'bg-red-900/20' };
    
    const now = Math.floor(Date.now() / 1000);
    if (expirationTime <= now) {
      return { status: 'Expired', color: 'text-gray-400', bgColor: 'bg-gray-900/20' };
    }
    
    const timeLeft = expirationTime - now;
    if (timeLeft > 86400) {
      const days = Math.floor(timeLeft / 86400);
      return { status: `${days} days left`, color: 'text-yellow-400', bgColor: 'bg-yellow-900/20' };
    } else if (timeLeft > 3600) {
      const hours = Math.floor(timeLeft / 3600);
      return { status: `${hours} hours left`, color: 'text-orange-400', bgColor: 'bg-orange-900/20' };
    } else {
      const minutes = Math.floor(timeLeft / 60);
      return { status: `${minutes} minutes left`, color: 'text-red-400', bgColor: 'bg-red-900/20' };
    }
  };

  const handleRemoveWarning = (index: number) => {
    const warning = localWarnings[index];
    setConfirmAction({
      type: 'warning',
      index,
      item: warning
    });
    setShowConfirmModal(true);
  };

  const handleRemoveBan = (index: number) => {
    const ban = localBans[index];
    setConfirmAction({
      type: 'ban',
      index,
      item: ban
    });
    setShowConfirmModal(true);
  };

  const confirmRemove = () => {
    if (!confirmAction) return;

    if (confirmAction.type === 'warning') {
      // Remove from local state immediately
      const newWarnings = [...localWarnings];
      newWarnings.splice(confirmAction.index, 1);
      setLocalWarnings(newWarnings);
      
      // Call the server function
      if (onRemoveWarning) {
        onRemoveWarning(confirmAction.index);
      }
    } else {
      // Remove from local state immediately
      const newBans = [...localBans];
      newBans.splice(confirmAction.index, 1);
      setLocalBans(newBans);
      
      // Call the server function
      if (onRemoveBan) {
        onRemoveBan(confirmAction.index);
      }
    }

    setShowConfirmModal(false);
    setConfirmAction(null);
  };

  const cancelRemove = () => {
    setShowConfirmModal(false);
    setConfirmAction(null);
  };

  return (
    <>
      <div 
        className="fixed inset-0 z-50 flex items-center justify-center p-4"
        data-modal="true"
        data-open={isOpen.toString()}
      >
        {/* Backdrop */}
        <div 
          className="absolute inset-0 bg-black/50 transition-opacity duration-300"
          onClick={onClose}
        />
        
        {/* Modal */}
        <div className="relative w-full max-w-2xl bg-secondary-900 border border-secondary-700 rounded-lg shadow-2xl transition-all duration-300">
          {/* Header */}
          <div className="flex items-center justify-between p-6 border-b border-secondary-700">
            <div className="flex items-center">
              <div className="w-10 h-10 rounded-lg bg-warning-600 flex items-center justify-center text-white mr-3">
                <i className="fa-solid fa-triangle-exclamation text-lg"></i>
              </div>
              <div>
                <h3 className="text-white font-semibold text-lg">Player History</h3>
                <p className="text-secondary-400 text-sm">{playerName}</p>
              </div>
            </div>
            <button
              onClick={onClose}
              className="text-secondary-400 hover:text-white transition-colors"
            >
              <i className="fa-solid fa-times text-xl"></i>
            </button>
          </div>

          {/* Category Selector */}
          <div className="px-6 pt-4">
            <div className="bg-secondary-800 rounded-lg p-1 flex border border-secondary-700">
              <button
                className={`flex-1 px-4 py-2 rounded-md text-sm font-medium transition-colors ${
                  activeCategory === 'warnings' 
                    ? 'bg-warning-600 text-white' 
                    : 'text-secondary-400 hover:text-white'
                }`}
                onClick={() => setActiveCategory('warnings')}
              >
                <i className="fa-solid fa-triangle-exclamation mr-2"></i>
                Warnings ({localWarnings.length})
              </button>
              <button
                className={`flex-1 px-4 py-2 rounded-md text-sm font-medium transition-colors ${
                  activeCategory === 'bans' 
                    ? 'bg-danger-600 text-white' 
                    : 'text-secondary-400 hover:text-white'
                }`}
                onClick={() => setActiveCategory('bans')}
              >
                <i className="fa-solid fa-gavel mr-2"></i>
                Bans ({localBans.length})
              </button>
              <button
                className={`flex-1 px-4 py-2 rounded-md text-sm font-medium transition-colors ${
                  activeCategory === 'adminjail' 
                    ? 'bg-purple-600 text-white' 
                    : 'text-secondary-400 hover:text-white'
                }`}
                onClick={() => setActiveCategory('adminjail')}
              >
                <i className="fa-solid fa-lock mr-2"></i>
                Admin Jail {adminJail?.active ? '(Active)' : ''}
              </button>
              <button
                className={`flex-1 px-4 py-2 rounded-md text-sm font-medium transition-colors ${
                  activeCategory === 'comserve'
                    ? 'bg-cyan-600 text-white'
                    : 'text-secondary-400 hover:text-white'
                }`}
                onClick={() => setActiveCategory('comserve')}
              >
                <i className="fa-solid fa-broom mr-2"></i>
                Comserve ({(comserve?.history?.length || 0) + (comserve?.active ? 1 : 0)})
              </button>
            </div>
          </div>

          {/* Content */}
          <div className="p-6">
            <div className="max-h-96 overflow-y-auto">
              {activeCategory === 'warnings' ? (
                // Warnings Section
                <div>
                  {localWarnings.length > 0 ? (
                    <div className="space-y-3">
                      {localWarnings.map((warning, index) => {
                        const status = getWarningStatus(warning.expirationTime);
                        return (
                          <div key={`warning-${index}`} className="bg-secondary-800 rounded-lg p-4 border border-secondary-700">
                            <div className="flex items-start justify-between mb-3">
                              <div className="flex items-center">
                                <div className="w-8 h-8 rounded-full bg-warning-600/20 flex items-center justify-center text-warning-400 mr-3">
                                  <i className="fa-solid fa-triangle-exclamation text-sm"></i>
                                </div>
                                <div>
                                  <h4 className="text-white font-medium">Warning #{index + 1}</h4>
                                  <p className="text-secondary-400 text-sm">
                                    {formatDate(warning.date)}
                                  </p>
                                </div>
                              </div>
                              <span className={`px-2 py-1 rounded-md text-xs font-medium ${status.bgColor} ${status.color}`}>
                                {status.status}
                              </span>
                            </div>
                            
                            <div className="space-y-2">
                              <div>
                                <label className="block text-secondary-400 text-xs font-medium mb-1">Reason</label>
                                <div className="bg-secondary-900 rounded-md p-3 text-white text-sm">
                                  {warning.reason}
                                </div>
                              </div>
                              
                              <div className="grid grid-cols-2 gap-4">
                                <div>
                                  <label className="block text-secondary-400 text-xs font-medium mb-1">Admin</label>
                                  <div className="bg-secondary-900 rounded-md p-2 text-white text-sm">
                                    {warning.admin}
                                  </div>
                                </div>
                                
                                <div>
                                  <label className="block text-secondary-400 text-xs font-medium mb-1">Date</label>
                                  <div className="bg-secondary-900 rounded-md p-2 text-white text-sm">
                                    {formatDate(warning.date)}
                                  </div>
                                </div>
                              </div>
                              
                              <div className="flex justify-end mt-3 pt-3 border-t border-secondary-700">
                                <button
                                  onClick={() => handleRemoveWarning(index)}
                                  className="px-3 py-1.5 bg-danger-600 hover:bg-danger-700 text-white rounded-md transition-colors text-xs flex items-center"
                                >
                                  <i className="fa-solid fa-trash-can mr-1.5"></i>
                                  Remove Warning
                                </button>
                              </div>
                            </div>
                          </div>
                        );
                      })}
                    </div>
                  ) : (
                    <div className="text-center py-12">
                      <div className="w-16 h-16 rounded-full bg-secondary-800 flex items-center justify-center mx-auto mb-4">
                        <i className="fa-solid fa-check text-2xl text-green-400"></i>
                      </div>
                      <h4 className="text-white font-medium mb-2">No Warnings</h4>
                      <p className="text-secondary-400 text-sm">
                        This player has no warnings.
                      </p>
                    </div>
                  )}
                </div>
              ) : activeCategory === 'bans' ? (
                // Bans Section
                <div>
                  {localBans.length > 0 ? (
                    <div className="space-y-3">
                      {localBans.map((ban, index) => {
                        const status = getWarningStatus(ban.expirationTime);
                        return (
                          <div key={`ban-${index}`} className="bg-secondary-800 rounded-lg p-4 border border-secondary-700">
                            <div className="flex items-start justify-between mb-3">
                              <div className="flex items-center">
                                <div className="w-8 h-8 rounded-full bg-danger-600/20 flex items-center justify-center text-danger-400 mr-3">
                                  <i className="fa-solid fa-gavel text-sm"></i>
                                </div>
                                <div>
                                  <h4 className="text-white font-medium">Ban #{index + 1}</h4>
                                  <p className="text-secondary-400 text-sm">
                                    {formatDate(ban.date)}
                                  </p>
                                </div>
                              </div>
                              <span className={`px-2 py-1 rounded-md text-xs font-medium ${status.bgColor} ${status.color}`}>
                                {status.status}
                              </span>
                            </div>
                            
                            <div className="space-y-2">
                              <div>
                                <label className="block text-secondary-400 text-xs font-medium mb-1">Reason</label>
                                <div className="bg-secondary-900 rounded-md p-3 text-white text-sm">
                                  {ban.reason}
                                </div>
                              </div>
                              
                              <div className="grid grid-cols-2 gap-4">
                                <div>
                                  <label className="block text-secondary-400 text-xs font-medium mb-1">Admin</label>
                                  <div className="bg-secondary-900 rounded-md p-2 text-white text-sm">
                                    {ban.admin}
                                  </div>
                                </div>
                                
                                <div>
                                  <label className="block text-secondary-400 text-xs font-medium mb-1">Date</label>
                                  <div className="bg-secondary-900 rounded-md p-2 text-white text-sm">
                                    {formatDate(ban.date)}
                                  </div>
                                </div>
                              </div>
                              
                              <div className="flex justify-end mt-3 pt-3 border-t border-secondary-700">
                                <button
                                  onClick={() => handleRemoveBan(index)}
                                  className="px-3 py-1.5 bg-danger-600 hover:bg-danger-700 text-white rounded-md transition-colors text-xs flex items-center"
                                >
                                  <i className="fa-solid fa-trash-can mr-1.5"></i>
                                  Remove Ban
                                </button>
                              </div>
                            </div>
                          </div>
                        );
                      })}
                    </div>
                  ) : (
                    <div className="text-center py-12">
                      <div className="w-16 h-16 rounded-full bg-secondary-800 flex items-center justify-center mx-auto mb-4">
                        <i className="fa-solid fa-check text-2xl text-green-400"></i>
                      </div>
                      <h4 className="text-white font-medium mb-2">No Bans</h4>
                      <p className="text-secondary-400 text-sm">
                        This player has no bans.
                      </p>
                    </div>
                  )}
                </div>
              ) : activeCategory === 'comserve' ? (
                // Comserve Section
                <div>
                  <div className="space-y-3">
                    {comserve?.active ? (
                      <div className="bg-secondary-800 rounded-lg p-4 border border-secondary-700">
                        <div className="flex items-start justify-between mb-3">
                          <div className="flex items-center">
                            <div className="w-8 h-8 rounded-full bg-cyan-600/20 flex items-center justify-center text-cyan-400 mr-3">
                              <i className="fa-solid fa-broom text-sm"></i>
                            </div>
                            <div>
                              <h4 className="text-white font-medium">Active Comserve</h4>
                              <p className="text-secondary-400 text-sm">{formatDate(comserve.active.assignedAt)}</p>
                            </div>
                          </div>
                        </div>
                        <div className="space-y-2">
                          <div>
                            <label className="block text-secondary-400 text-xs font-medium mb-1">Reason</label>
                            <div className="bg-secondary-900 rounded-md p-3 text-white text-sm">
                              {comserve.active.reason || 'No reason'}
                            </div>
                          </div>
                          <div className="grid grid-cols-2 gap-4">
                            <div>
                              <label className="block text-secondary-400 text-xs font-medium mb-1">Admin</label>
                              <div className="bg-secondary-900 rounded-md p-2 text-white text-sm">
                                {comserve.active.admin || 'Unknown'}
                              </div>
                            </div>
                            <div>
                              <label className="block text-secondary-400 text-xs font-medium mb-1">Progress</label>
                              <div className="bg-secondary-900 rounded-md p-2 text-white text-sm">
                                {(comserve.active.remaining ?? 0)}/{(comserve.active.total ?? 0)} left
                              </div>
                            </div>
                          </div>
                        </div>
                      </div>
                    ) : (
                      <div className="text-center py-12">
                        <div className="w-16 h-16 rounded-full bg-secondary-800 flex items-center justify-center mx-auto mb-4">
                          <i className="fa-solid fa-broom text-2xl text-cyan-400"></i>
                        </div>
                        <h4 className="text-white font-medium mb-2">No Active Comserve</h4>
                        <p className="text-secondary-400 text-sm">This player has no active community service.</p>
                      </div>
                    )}
                    {comserve?.history && comserve.history.length > 0 && (
                      <div className="space-y-3">
                        <div className="text-secondary-300 text-sm">Comserve History</div>
                        {comserve.history.map((entry, idx) => (
                          <div key={`comserve-${idx}`} className="bg-secondary-800 rounded-lg p-4 border border-secondary-700">
                            <div className="flex items-start justify-between mb-3">
                              <div className="flex items-center">
                                <div className="w-8 h-8 rounded-full bg-secondary-700/30 flex items-center justify-center text-secondary-400 mr-3">
                                  <i className="fa-solid fa-clock-rotate-left text-sm"></i>
                                </div>
                                <div>
                                  <h4 className="text-white font-medium">Comserve</h4>
                                  <p className="text-secondary-400 text-sm">{formatDate(entry.assignedAt)}</p>
                                </div>
                              </div>
                              <span
                                className={`px-2 py-1 rounded-md text-xs font-medium ${
                                  entry.status === 'completed'
                                    ? 'bg-green-900/20 text-green-400'
                                    : 'bg-red-900/20 text-red-400'
                                }`}
                              >
                                {entry.status === 'completed' ? 'Completed' : 'Removed'}
                              </span>
                            </div>
                            <div className="space-y-2">
                              <div>
                                <label className="block text-secondary-400 text-xs font-medium mb-1">Reason</label>
                                <div className="bg-secondary-900 rounded-md p-3 text-white text-sm">{entry.reason || 'No reason'}</div>
                              </div>
                              <div className="grid grid-cols-2 gap-4">
                                <div>
                                  <label className="block text-secondary-400 text-xs font-medium mb-1">Admin</label>
                                  <div className="bg-secondary-900 rounded-md p-2 text-white text-sm">{entry.admin || 'Unknown'}</div>
                                </div>
                                <div>
                                  <label className="block text-secondary-400 text-xs font-medium mb-1">Ended</label>
                                  <div className="bg-secondary-900 rounded-md p-2 text-white text-sm">{formatDate(entry.completedAt)}</div>
                                </div>
                              </div>
                            </div>
                          </div>
                        ))}
                      </div>
                    )}
                  </div>
                </div>
              ) : (
                // Admin Jail Section
                <div>
                  <div className="space-y-3">
                    {adminJail?.active ? (
                      <div className="bg-secondary-800 rounded-lg p-4 border border-secondary-700">
                        <div className="flex items-start justify-between mb-3">
                          <div className="flex items-center">
                            <div className="w-8 h-8 rounded-full bg-purple-600/20 flex items-center justify-center text-purple-400 mr-3">
                              <i className="fa-solid fa-lock text-sm"></i>
                            </div>
                            <div>
                              <h4 className="text-white font-medium">Active Admin Jail</h4>
                              <p className="text-secondary-400 text-sm">{formatDate(adminJail.active.date)}</p>
                            </div>
                          </div>
                        </div>
                        <div className="space-y-2">
                          <div>
                            <label className="block text-secondary-400 text-xs font-medium mb-1">Reason</label>
                            <div className="bg-secondary-900 rounded-md p-3 text-white text-sm">
                              {adminJail.active.reason}
                            </div>
                          </div>
                          <div className="grid grid-cols-2 gap-4">
                            <div>
                              <label className="block text-secondary-400 text-xs font-medium mb-1">Admin</label>
                              <div className="bg-secondary-900 rounded-md p-2 text-white text-sm">{adminJail.active.admin}</div>
                            </div>
                            <div>
                              <label className="block text-secondary-400 text-xs font-medium mb-1">Until</label>
                              <div className="bg-secondary-900 rounded-md p-2 text-white text-sm">{adminJail.active.expirationTime ? formatDate(new Date(adminJail.active.expirationTime * 1000).toISOString()) : 'Unknown'}</div>
                            </div>
                          </div>
                        </div>
                      </div>
                    ) : (
                      <div className="text-center py-12">
                        <div className="w-16 h-16 rounded-full bg-secondary-800 flex items-center justify-center mx-auto mb-4">
                          <i className="fa-solid fa-unlock text-2xl text-green-400"></i>
                        </div>
                        <h4 className="text-white font-medium mb-2">Not Admin Jailed</h4>
                        <p className="text-secondary-400 text-sm">This player has no active admin jail.</p>
                      </div>
                    )}
                    {(adminJail?.history && adminJail.history.length > 0) && (
                      <div className="space-y-3">
                        <div className="text-secondary-300 text-sm">Previous Admin Jails</div>
                        {adminJail!.history!.map((j, idx) => (
                          <div key={`adminjail-${idx}`} className="bg-secondary-800 rounded-lg p-4 border border-secondary-700">
                            <div className="flex items-start justify-between mb-3">
                              <div className="flex items-center">
                                <div className="w-8 h-8 rounded-full bg-secondary-700/30 flex items-center justify-center text-secondary-400 mr-3">
                                  <i className="fa-solid fa-lock-open text-sm"></i>
                                </div>
                                <div>
                                  <h4 className="text-white font-medium">Admin Jail</h4>
                                  <p className="text-secondary-400 text-sm">{formatDate(j.date)}</p>
                                </div>
                              </div>
                            </div>
                            <div className="space-y-2">
                              <div>
                                <label className="block text-secondary-400 text-xs font-medium mb-1">Reason</label>
                                <div className="bg-secondary-900 rounded-md p-3 text-white text-sm">{j.reason}</div>
                              </div>
                              <div className="grid grid-cols-2 gap-4">
                                <div>
                                  <label className="block text-secondary-400 text-xs font-medium mb-1">Admin</label>
                                  <div className="bg-secondary-900 rounded-md p-2 text-white text-sm">{j.admin}</div>
                                </div>
                                <div>
                                  <label className="block text-secondary-400 text-xs font-medium mb-1">Ended</label>
                                  <div className="bg-secondary-900 rounded-md p-2 text-white text-sm">{j.expirationTime ? formatDate(new Date(j.expirationTime * 1000).toISOString()) : 'Unknown'}</div>
                                </div>
                              </div>
                            </div>
                          </div>
                        ))}
                      </div>
                    )}
                  </div>
                </div>
              )}
            </div>
          </div>

          {/* Footer */}
          <div className="flex justify-end p-6 border-t border-secondary-700">
            <button
              onClick={onClose}
              className="px-4 py-2 bg-secondary-700 hover:bg-secondary-600 text-white rounded-md transition-colors text-sm"
            >
              Close
            </button>
          </div>
        </div>
      </div>

      {/* Confirmation Modal */}
      {showConfirmModal && confirmAction && (
        <div className="fixed inset-0 z-[60] flex items-center justify-center p-4">
          {/* Backdrop */}
          <div 
            className="absolute inset-0 bg-black/70 transition-opacity duration-300"
            onClick={cancelRemove}
          />
          
          {/* Modal */}
          <div className="relative w-full max-w-md bg-secondary-900 border border-secondary-700 rounded-lg shadow-2xl transition-all duration-300">
            {/* Header */}
            <div className="flex items-center p-6 border-b border-secondary-700">
              <div className="w-10 h-10 rounded-lg bg-danger-600 flex items-center justify-center text-white mr-3">
                <i className="fa-solid fa-triangle-exclamation text-lg"></i>
              </div>
              <div>
                <h3 className="text-white font-semibold text-lg">Confirm Removal</h3>
                <p className="text-secondary-400 text-sm">
                  Are you sure you want to remove this {confirmAction.type}?
                </p>
              </div>
            </div>

            {/* Content */}
            <div className="p-6">
              <div className="bg-secondary-800 rounded-lg p-4 border border-secondary-700 mb-4">
                <div className="text-sm text-white font-medium mb-2">Details:</div>
                <div className="text-sm text-secondary-300 mb-1">
                  <span className="text-secondary-400">Reason:</span> {confirmAction.item.reason}
                </div>
                <div className="text-sm text-secondary-300 mb-1">
                  <span className="text-secondary-400">Admin:</span> {confirmAction.item.admin}
                </div>
                <div className="text-sm text-secondary-300">
                  <span className="text-secondary-400">Date:</span> {formatDate(confirmAction.item.date)}
                </div>
              </div>
              
              <div className="text-sm text-secondary-400">
                This action cannot be undone and will permanently remove this {confirmAction.type} from the player's record.
              </div>
            </div>

            {/* Footer */}
            <div className="flex justify-end space-x-3 p-6 border-t border-secondary-700">
              <button
                onClick={cancelRemove}
                className="px-4 py-2 bg-secondary-700 hover:bg-secondary-600 text-white rounded-md transition-colors text-sm"
              >
                Cancel
              </button>
              <button
                onClick={confirmRemove}
                className="px-4 py-2 bg-danger-600 hover:bg-danger-700 text-white rounded-md transition-colors text-sm flex items-center"
              >
                <i className="fa-solid fa-trash-can mr-2"></i>
                Remove {confirmAction.type === 'warning' ? 'Warning' : 'Ban'}
              </button>
            </div>
          </div>
        </div>
      )}
    </>
  );
};

export default WarningsHistoryModal; 
