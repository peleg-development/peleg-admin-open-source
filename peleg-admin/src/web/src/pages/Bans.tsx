import { isNuiMessage } from '../useNuiEvent';
import React, { useState, useEffect } from 'react';
import CustomSelect, { SelectOption } from '../components/ui/CustomSelect';

interface Ban {
  id: number;
  player: {
    name: string;
    identifier: string;
    identifiers?: {
      steam?: string;
      discord?: string;
      xbox?: string;
      license: string;
      ip?: string;
    };
  };
  admin: {
    name: string;
  };
  reason: string;
  duration: string;
  expired: boolean;
  date: string;
  expires?: string;
}

const truncateText = (text: string, maxLength: number) => {
  if (!text) return '';
  if (text.length <= maxLength) return text;
  return text.substring(0, maxLength) + '...';
};

// Filter options
const statusOptions: SelectOption[] = [
  { value: 'all', label: 'All Bans', icon: 'fas fa-list' },
  { value: 'active', label: 'Active', icon: 'fas fa-check-circle' },
  { value: 'expired', label: 'Expired', icon: 'fas fa-clock' },
];

const sortOptions: SelectOption[] = [
  { value: 'newest', label: 'Newest First', icon: 'fas fa-arrow-down' },
  { value: 'oldest', label: 'Oldest First', icon: 'fas fa-arrow-up' },
];

const durationOptions: SelectOption[] = [
  { value: '1h', label: '1 Hour' },
  { value: '6h', label: '6 Hours' },
  { value: '12h', label: '12 Hours' },
  { value: '1d', label: '1 Day' },
  { value: '3d', label: '3 Days' },
  { value: '7d', label: '7 Days' },
  { value: '14d', label: '14 Days' },
  { value: '30d', label: '30 Days' },
  { value: 'permanent', label: 'Permanent' },
];

const pageSizeOptions: SelectOption[] = [
  { value: '10', label: '10 per page' },
  { value: '20', label: '20 per page' },
  { value: '50', label: '50 per page' },
  { value: '100', label: '100 per page' },
];

const Bans: React.FC = () => {
  const [bans, setBans] = useState<Ban[]>([]);
  const [filteredBans, setFilteredBans] = useState<Ban[]>([]);
  const [isLoading, setIsLoading] = useState(true);
  const [selectedBan, setSelectedBan] = useState<Ban | null>(null);
  const [showUnbanModal, setShowUnbanModal] = useState(false);
  const [showAddBanModal, setShowAddBanModal] = useState(false);
  const [showEditBanModal, setShowEditBanModal] = useState(false);
  const [currentPage, setCurrentPage] = useState(1);
  const [itemsPerPage, setItemsPerPage] = useState(10);
  
  // Filters
  const [searchTerm, setSearchTerm] = useState('');
  const [statusFilter, setStatusFilter] = useState<string>('all');
  const [sortBy, setSortBy] = useState<'newest' | 'oldest'>('newest');
  
  // New ban form
  const [newBan, setNewBan] = useState({
    playerName: '',
    playerIdentifier: '',
    reason: '',
    duration: '1d',
    playerId: undefined as number | undefined
  });
  
  // Edit ban form
  const [editBan, setEditBan] = useState({
    reason: '',
    duration: '1d',
  });
  
  // Fetch bans
  useEffect(() => {
    setIsLoading(true);
    fetch('https://peleg-admin/getBanList', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' }
    })
    .then(resp => resp.json())
    .catch(() => {
      setBans([]);
      setFilteredBans([]);
      setIsLoading(false);
    });
  }, []);

  // Listen for updates
  useEffect(() => {
    const handleUpdateBanList = (event: MessageEvent) => {
      if (!isNuiMessage(event)) return;
      const data = event.data;
      if (data.action === 'updateBanList' && (data.banList || data.data)) {
        const rawBans = data.banList ?? data.data;
        const formattedBans = rawBans.map((ban: any) => {
          const expired = ban.expires && ban.expires > 0 && ban.expires < Math.floor(Date.now() / 1000);
          let duration = 'permanent';
          
          if (ban.expires && ban.expires > 0) {
            const totalHours = Math.floor((ban.expires - ban.created) / 3600);
            if (totalHours < 24) duration = `${totalHours}h`;
            else duration = `${Math.floor(totalHours / 24)}d`;
          }
          
          return {
            id: ban.id,
            player: {
              name: ban.player_name || 'Unknown',
              identifier: ban.identifier,
              identifiers: { license: ban.identifier }
            },
            admin: { name: ban.admin_name || ban.admin || 'System' },
            reason: ban.reason,
            duration,
            expired,
            date: new Date(ban.created * 1000).toISOString(),
            expires: ban.expires > 0 ? new Date(ban.expires * 1000).toISOString() : undefined
          };
        });
        
        setBans(formattedBans);
        setFilteredBans(formattedBans);
        setIsLoading(false);
      }
    };

    window.addEventListener('message', handleUpdateBanList);
    return () => window.removeEventListener('message', handleUpdateBanList);
  }, []);
  
  // Apply filters
  useEffect(() => {
    if (!bans.length) return;
    
    let result = [...bans];
    
    if (statusFilter !== 'all') {
      const isActive = statusFilter === 'active';
      result = result.filter(ban => !ban.expired === isActive);
    }
    
    if (searchTerm) {
      const term = searchTerm.toLowerCase();
      result = result.filter(ban => 
        ban.player.name.toLowerCase().includes(term) ||
        ban.player.identifier.toLowerCase().includes(term) ||
        ban.reason.toLowerCase().includes(term) ||
        ban.admin.name.toLowerCase().includes(term)
      );
    }
    
    if (sortBy === 'newest') {
      result.sort((a, b) => new Date(b.date).getTime() - new Date(a.date).getTime());
    } else {
      result.sort((a, b) => new Date(a.date).getTime() - new Date(b.date).getTime());
    }
    
    setFilteredBans(result);
    setCurrentPage(1);
  }, [bans, statusFilter, searchTerm, sortBy]);
  
  // Get paginated bans
  const getPaginatedBans = () => {
    const startIndex = (currentPage - 1) * itemsPerPage;
    return filteredBans.slice(startIndex, startIndex + itemsPerPage);
  };
  
  // Format helpers
  const formatDate = (isoString: string) => {
    return new Date(isoString).toLocaleString('en-US', {
      year: 'numeric', month: 'short', day: 'numeric', hour: '2-digit', minute: '2-digit'
    });
  };
  
  const formatTimeAgo = (isoString: string) => {
    const date = new Date(isoString);
    const now = new Date();
    const seconds = Math.floor((now.getTime() - date.getTime()) / 1000);
    
    if (seconds < 60) return `${seconds}s ago`;
    const minutes = Math.floor(seconds / 60);
    if (minutes < 60) return `${minutes}m ago`;
    const hours = Math.floor(minutes / 60);
    if (hours < 24) return `${hours}h ago`;
    return `${Math.floor(hours / 24)}d ago`;
  };
  
  const getDurationText = (ban: Ban) => {
    if (ban.duration === 'permanent') return 'Permanent';
    const unit = ban.duration.charAt(ban.duration.length - 1);
    const value = parseInt(ban.duration.slice(0, -1));
    if (unit === 'h') return `${value} hour${value !== 1 ? 's' : ''}`;
    if (unit === 'd') return `${value} day${value !== 1 ? 's' : ''}`;
    return ban.duration;
  };
  
  const getTimeLeft = (ban: Ban) => {
    if (ban.expired) return 'Expired';
    if (ban.duration === 'permanent') return 'Permanent';
    if (!ban.expires) return 'N/A';
    
    const seconds = Math.floor((new Date(ban.expires).getTime() - Date.now()) / 1000);
    if (seconds < 0) return 'Expired';
    if (seconds < 60) return `${seconds}s left`;
    const minutes = Math.floor(seconds / 60);
    if (minutes < 60) return `${minutes}m left`;
    const hours = Math.floor(minutes / 60);
    if (hours < 24) return `${hours}h left`;
    return `${Math.floor(hours / 24)}d left`;
  };
  
  const clearFilters = () => {
    setSearchTerm('');
    setStatusFilter('all');
    setSortBy('newest');
  };
  
  const handleUnban = () => {
    if (!selectedBan) return;
    
    fetch('https://peleg-admin/unbanPlayer', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ banId: selectedBan.id })
    })
    .then(resp => resp.json())
    .then(response => {
      if (response.status === 'ok') {
        const updatedBans = bans.filter(ban => ban.id !== selectedBan.id);
        setBans(updatedBans);
        setFilteredBans(updatedBans);
        setShowUnbanModal(false);
        setSelectedBan(null);
      }
    })
    .catch(console.error);
  };
  
  const handleAddBan = () => {
    if (!newBan.playerIdentifier || !newBan.reason) return;
    
    let duration: string | number = newBan.duration;
    if (duration !== 'permanent') {
      const unit = duration.charAt(duration.length - 1);
      const value = parseInt(duration.slice(0, -1));
      duration = unit === 'h' ? value : value * 24;
    } else {
      duration = 0;
    }
    
    fetch('https://peleg-admin/banPlayer', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        identifier: newBan.playerIdentifier,
        reason: newBan.reason,
        duration,
        playerId: newBan.playerId
      })
    })
    .then(() => {
      fetch('https://peleg-admin/getBanList', { method: 'POST', headers: { 'Content-Type': 'application/json' }});
      setNewBan({ playerName: '', playerIdentifier: '', reason: '', duration: '1d', playerId: undefined });
      setShowAddBanModal(false);
    })
    .catch(console.error);
  };
  
  const handleRefresh = () => {
    setIsLoading(true);
    fetch('https://peleg-admin/getBanList', { method: 'POST', headers: { 'Content-Type': 'application/json' }})
    .catch(() => {
      setBans([]);
      setFilteredBans([]);
      setIsLoading(false);
    });
  };
  
  // Render helpers
  const renderStatusBadge = (ban: Ban) => {
    if (ban.expired) {
      return <span className="px-2 py-0.5 text-xs rounded bg-[#252a32] text-[#6b7280]">Expired</span>;
    }
    return <span className="px-2 py-0.5 text-xs rounded bg-emerald-500/20 text-emerald-400">Active</span>;
  };

  return (
    <div className="h-full flex flex-col">
      {/* Header */}
      <div className="flex items-center justify-between mb-4">
        <h1 className="text-2xl font-bold text-white">Bans</h1>
        <div className="flex items-center gap-2">
          <button
            onClick={handleRefresh}
            className="h-9 w-9 rounded flex items-center justify-center bg-[#1e2128] hover:bg-[#252a32] text-[#9ca3af] hover:text-white transition-colors border border-[#2f333d]"
            title="Refresh"
          >
            <i className="fas fa-sync-alt text-sm"></i>
          </button>
          <button
            onClick={() => setShowAddBanModal(true)}
            className="px-3 py-2 bg-white hover:bg-gray-200 text-black rounded transition-colors flex items-center gap-2 text-sm"
          >
            <i className="fas fa-plus"></i>
            Add Ban
          </button>
        </div>
      </div>

      {/* Filters */}
      <div className="flex flex-wrap items-center gap-3 mb-4">
        <div className="relative flex-1 min-w-[200px] max-w-md">
          <input
            type="text"
            placeholder="Search bans..."
            value={searchTerm}
            onChange={(e) => setSearchTerm(e.target.value)}
            className="w-full px-3 py-2 pl-9 bg-[#252a32] border border-[#2f333d] rounded text-white text-sm placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049]"
          />
          <i className="fas fa-search absolute left-3 top-1/2 transform -translate-y-1/2 text-[#6b7280] text-sm"></i>
        </div>

        <CustomSelect
          options={statusOptions}
          value={statusFilter}
          onChange={setStatusFilter}
          size="sm"
          className="w-36"
        />
        <CustomSelect
          options={sortOptions}
          value={sortBy}
          onChange={(v) => setSortBy(v as 'newest' | 'oldest')}
          size="sm"
          className="w-36"
        />

        <button
          onClick={clearFilters}
          className="px-3 py-2 bg-[#252a32] hover:bg-[#2f333d] text-[#9ca3af] hover:text-white rounded transition-colors text-sm border border-[#2f333d]"
        >
          <i className="fas fa-times mr-1.5"></i>
          Reset
        </button>
      </div>

      {/* Stats */}
      <div className="flex items-center justify-between mb-3 text-sm">
        <span className="text-[#6b7280]">
          Showing <span className="text-white">{filteredBans.length}</span> bans
        </span>
        <CustomSelect
          options={pageSizeOptions}
          value={itemsPerPage.toString()}
          onChange={(v) => { setItemsPerPage(Number(v)); setCurrentPage(1); }}
          size="sm"
          className="w-32"
        />
      </div>

      {/* Table */}
      <div className="flex-1 bg-[#1e2128] rounded border border-[#2f333d] overflow-hidden flex flex-col min-h-0">
        {isLoading ? (
          <div className="flex-1 flex items-center justify-center">
            <div className="animate-spin text-white">
              <i className="fas fa-circle-notch text-2xl"></i>
            </div>
          </div>
        ) : filteredBans.length === 0 ? (
          <div className="flex-1 flex flex-col items-center justify-center">
            <i className="fas fa-gavel text-[#6b7280] text-3xl mb-3"></i>
            <p className="text-[#9ca3af]">No bans found</p>
            <button
              onClick={clearFilters}
              className="mt-3 px-3 py-1.5 bg-[#252a32] hover:bg-[#2f333d] text-[#9ca3af] hover:text-white rounded transition-colors text-sm"
            >
              Clear Filters
            </button>
          </div>
        ) : (
          <>
            <div className="overflow-auto flex-1 custom-scrollbar">
              <table className="w-full">
                <thead className="bg-[#16181e] sticky top-0 z-10">
                  <tr className="border-b border-[#2f333d]">
                    <th className="px-3 py-2 text-left text-xs font-medium text-[#6b7280]">Player</th>
                    <th className="px-3 py-2 text-left text-xs font-medium text-[#6b7280]">Reason</th>
                    <th className="px-3 py-2 text-left text-xs font-medium text-[#6b7280]">Admin</th>
                    <th className="px-3 py-2 text-left text-xs font-medium text-[#6b7280]">Duration</th>
                    <th className="px-3 py-2 text-left text-xs font-medium text-[#6b7280]">Date</th>
                    <th className="px-3 py-2 text-left text-xs font-medium text-[#6b7280]">Status</th>
                    <th className="px-3 py-2 text-right text-xs font-medium text-[#6b7280]">Actions</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#2f333d]">
                  {getPaginatedBans().map((ban) => (
                    <tr key={ban.id} className={`hover:bg-[#252a32]/50 transition-colors group ${ban.expired ? 'opacity-60' : ''}`}>
                      <td className="px-3 py-2.5">
                        <div className="flex items-center gap-3">
                          <div className="w-8 h-8 rounded bg-[#252a32] flex items-center justify-center text-white text-xs font-bold">
                            {ban.player.name.substring(0, 2).toUpperCase()}
                          </div>
                          <div>
                            <div className="text-sm font-medium text-white">{truncateText(ban.player.name, 18)}</div>
                            <div className="text-xs text-[#6b7280] font-mono">{truncateText(ban.player.identifier, 20)}</div>
                          </div>
                        </div>
                      </td>
                      <td className="px-3 py-2.5">
                        <span className="text-sm text-[#9ca3af]">{truncateText(ban.reason, 30)}</span>
                      </td>
                      <td className="px-3 py-2.5">
                        <span className="text-sm text-[#9ca3af]">{truncateText(ban.admin.name, 15)}</span>
                      </td>
                      <td className="px-3 py-2.5">
                        <span className="text-sm text-[#9ca3af]">{getDurationText(ban)}</span>
                      </td>
                      <td className="px-3 py-2.5">
                        <div className="text-xs text-[#9ca3af]">{formatTimeAgo(ban.date)}</div>
                      </td>
                      <td className="px-3 py-2.5">
                        {renderStatusBadge(ban)}
                      </td>
                      <td className="px-3 py-2.5">
                        <div className="flex items-center justify-end gap-1">
                          <button
                            onClick={() => setSelectedBan(ban)}
                            className="px-2 py-1.5 bg-[#252a32] hover:bg-[#2f333d] text-[#9ca3af] hover:text-white rounded transition-colors text-xs"
                            title="View"
                          >
                            <i className="fas fa-eye"></i>
                          </button>
                          {!ban.expired && (
                            <>
                              <button
                                onClick={(e) => {
                                  e.stopPropagation();
                                  setSelectedBan(ban);
                                  setEditBan({ reason: ban.reason, duration: ban.duration });
                                  setShowEditBanModal(true);
                                }}
                                className="px-2 py-1.5 bg-white/10 hover:bg-white/20 text-white rounded transition-colors text-xs"
                                title="Edit"
                              >
                                <i className="fas fa-pen"></i>
                              </button>
                              <button
                                onClick={() => { setSelectedBan(ban); setShowUnbanModal(true); }}
                                className="px-2 py-1.5 bg-rose-500/20 hover:bg-rose-500/30 text-rose-400 rounded transition-colors text-xs"
                                title="Unban"
                              >
                                <i className="fas fa-unlock"></i>
                              </button>
                            </>
                          )}
                        </div>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>

            {/* Pagination */}
            {filteredBans.length > itemsPerPage && (
              <div className="flex justify-center items-center gap-2 p-3 border-t border-[#2f333d] bg-[#16181e]">
                <button
                  onClick={() => setCurrentPage(Math.max(1, currentPage - 1))}
                  disabled={currentPage === 1}
                  className="w-8 h-8 flex items-center justify-center rounded bg-[#252a32] hover:bg-[#2f333d] text-[#9ca3af] hover:text-white disabled:opacity-50 transition-colors"
                >
                  <i className="fas fa-chevron-left text-xs"></i>
                </button>
                <span className="text-sm text-[#9ca3af]">
                  {currentPage} / {Math.ceil(filteredBans.length / itemsPerPage)}
                </span>
                <button 
                  onClick={() => setCurrentPage(Math.min(Math.ceil(filteredBans.length / itemsPerPage), currentPage + 1))}
                  disabled={currentPage === Math.ceil(filteredBans.length / itemsPerPage)}
                  className="w-8 h-8 flex items-center justify-center rounded bg-[#252a32] hover:bg-[#2f333d] text-[#9ca3af] hover:text-white disabled:opacity-50 transition-colors"
                >
                  <i className="fas fa-chevron-right text-xs"></i>
                </button>
              </div>
            )}
          </>
        )}
      </div>

      {/* View Modal */}
      {selectedBan && !showUnbanModal && !showEditBanModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center" onClick={() => setSelectedBan(null)}>
          <div className="fixed inset-0 bg-black/75"></div>
          <div 
            className="relative bg-[#1e2128] rounded border border-[#2f333d] shadow-xl w-full max-w-lg mx-4 max-h-[85vh] overflow-hidden flex flex-col"
            onClick={e => e.stopPropagation()}
          >
            {/* Header */}
            <div className="flex items-center justify-between p-4 border-b border-[#2f333d] bg-[#16181e]">
              <div className="flex items-center gap-3">
                <div className="w-10 h-10 rounded bg-[#252a32] flex items-center justify-center">
                  <i className="fas fa-gavel text-rose-500"></i>
                </div>
                <div>
                  <h3 className="text-lg font-semibold text-white">Ban Details</h3>
                  <span className="text-xs text-[#6b7280]">ID: #{selectedBan.id}</span>
                </div>
              </div>
              <button onClick={() => setSelectedBan(null)} className="w-8 h-8 flex items-center justify-center rounded text-[#9ca3af] hover:text-white hover:bg-[#252a32] transition-colors">
                <i className="fas fa-times"></i>
              </button>
            </div>

            {/* Content */}
            <div className="flex-1 overflow-y-auto custom-scrollbar p-4 space-y-4">
              {/* Status */}
              <div className={`rounded p-3 border flex items-center justify-between ${selectedBan.expired ? 'bg-[#252a32]/50 border-[#2f333d]' : 'bg-emerald-500/10 border-emerald-500/30'}`}>
                <div className="flex items-center gap-3">
                  <div className={`w-8 h-8 rounded flex items-center justify-center ${selectedBan.expired ? 'bg-[#252a32] text-[#6b7280]' : 'bg-emerald-500/20 text-emerald-400'}`}>
                    <i className={`fas ${selectedBan.expired ? 'fa-clock' : 'fa-check'}`}></i>
                  </div>
                  <div>
                    <div className={`font-medium ${selectedBan.expired ? 'text-[#9ca3af]' : 'text-emerald-400'}`}>
                      {selectedBan.expired ? 'Expired' : 'Active'}
                    </div>
                    <div className="text-xs text-[#6b7280]">{getTimeLeft(selectedBan)}</div>
                  </div>
                </div>
                {renderStatusBadge(selectedBan)}
              </div>

              {/* Player */}
              <div className="bg-[#16181e] rounded p-3 border border-[#2f333d]">
                <div className="text-xs text-[#6b7280] mb-2">Player</div>
                <div className="flex items-center gap-3">
                  <div className="w-12 h-12 rounded bg-[#252a32] flex items-center justify-center text-white font-bold text-lg">
                    {selectedBan.player.name.substring(0, 2).toUpperCase()}
                  </div>
                  <div className="flex-1 min-w-0">
                    <div className="text-white font-medium truncate">{selectedBan.player.name}</div>
                    <div className="text-xs text-[#6b7280] font-mono truncate">{selectedBan.player.identifier}</div>
                  </div>
                </div>
              </div>

              {/* Reason */}
              <div className="bg-[#16181e] rounded p-3 border border-[#2f333d]">
                <div className="text-xs text-[#6b7280] mb-1">Reason</div>
                <div className="text-sm text-white">{selectedBan.reason}</div>
              </div>

              {/* Details Grid */}
              <div className="grid grid-cols-2 gap-3">
                <div className="bg-[#16181e] rounded p-3 border border-[#2f333d]">
                  <div className="text-xs text-[#6b7280] mb-1">Banned By</div>
                  <div className="text-sm text-white">{selectedBan.admin.name}</div>
                </div>
                <div className="bg-[#16181e] rounded p-3 border border-[#2f333d]">
                  <div className="text-xs text-[#6b7280] mb-1">Duration</div>
                  <div className="text-sm text-white">{getDurationText(selectedBan)}</div>
                </div>
                <div className="bg-[#16181e] rounded p-3 border border-[#2f333d]">
                  <div className="text-xs text-[#6b7280] mb-1">Ban Date</div>
                  <div className="text-sm text-white">{formatDate(selectedBan.date)}</div>
                </div>
                <div className="bg-[#16181e] rounded p-3 border border-[#2f333d]">
                  <div className="text-xs text-[#6b7280] mb-1">Expires</div>
                  <div className="text-sm text-white">
                    {selectedBan.expires ? formatDate(selectedBan.expires) : 'Never'}
                  </div>
                </div>
              </div>

              {/* Identifiers */}
              {selectedBan.player.identifiers && (
                <div>
                  <div className="text-xs text-[#6b7280] mb-2">Identifiers</div>
                  <div className="space-y-1.5">
                    {selectedBan.player.identifiers.steam && (
                      <div className="flex items-center gap-2 bg-[#16181e] rounded p-2 border border-[#2f333d]">
                        <i className="fab fa-steam text-[#6b7280] w-4 text-center text-xs"></i>
                        <span className="text-xs text-[#9ca3af] font-mono flex-1 truncate">{selectedBan.player.identifiers.steam}</span>
                        <button onClick={() => window.postMessage({ action: 'copyToClipboard', data: selectedBan.player.identifiers?.steam }, '*')} className="px-2 py-0.5 rounded bg-[#252a32] hover:bg-[#2f333d] text-white text-xs">
                          <i className="fas fa-copy"></i>
                        </button>
                      </div>
                    )}
                    {selectedBan.player.identifiers.discord && (
                      <div className="flex items-center gap-2 bg-[#16181e] rounded p-2 border border-[#2f333d]">
                        <i className="fab fa-discord text-indigo-400 w-4 text-center text-xs"></i>
                        <span className="text-xs text-[#9ca3af] font-mono flex-1 truncate">{selectedBan.player.identifiers.discord}</span>
                        <button onClick={() => window.postMessage({ action: 'copyToClipboard', data: selectedBan.player.identifiers?.discord }, '*')} className="px-2 py-0.5 rounded bg-[#252a32] hover:bg-[#2f333d] text-white text-xs">
                          <i className="fas fa-copy"></i>
                        </button>
                      </div>
                    )}
                    {selectedBan.player.identifiers.license && (
                      <div className="flex items-center gap-2 bg-[#16181e] rounded p-2 border border-[#2f333d]">
                        <i className="fas fa-id-card text-blue-400 w-4 text-center text-xs"></i>
                        <span className="text-xs text-[#9ca3af] font-mono flex-1 truncate">{selectedBan.player.identifiers.license}</span>
                        <button onClick={() => window.postMessage({ action: 'copyToClipboard', data: selectedBan.player.identifiers?.license }, '*')} className="px-2 py-0.5 rounded bg-[#252a32] hover:bg-[#2f333d] text-white text-xs">
                          <i className="fas fa-copy"></i>
                        </button>
                      </div>
                    )}
                  </div>
                </div>
              )}
            </div>

            {/* Footer */}
            <div className="flex items-center justify-between p-4 border-t border-[#2f333d] bg-[#16181e]/50">
              <span className="text-xs text-[#6b7280]">{formatTimeAgo(selectedBan.date)}</span>
              {!selectedBan.expired && (
                <div className="flex gap-2">
                  <button
                    onClick={() => { setEditBan({ reason: selectedBan.reason, duration: selectedBan.duration }); setShowEditBanModal(true); }}
                    className="px-3 py-1.5 bg-white/10 hover:bg-white/20 text-white rounded text-sm transition-colors"
                  >
                    Edit
                  </button>
                  <button
                    onClick={() => setShowUnbanModal(true)}
                    className="px-3 py-1.5 bg-rose-500 hover:bg-rose-400 text-white rounded text-sm transition-colors"
                  >
                    Unban
                  </button>
                </div>
              )}
            </div>
          </div>
        </div>
      )}

      {/* Unban Modal */}
      {selectedBan && showUnbanModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center">
          <div className="fixed inset-0 bg-black/75"></div>
          <div className="relative bg-[#1e2128] rounded border border-[#2f333d] shadow-xl w-full max-w-sm mx-4 p-5">
            <div className="flex items-center gap-3 mb-4">
              <div className="w-10 h-10 rounded bg-rose-500/20 flex items-center justify-center">
                <i className="fas fa-unlock text-rose-400"></i>
              </div>
              <h3 className="text-lg font-semibold text-white">Confirm Unban</h3>
            </div>
            <p className="text-sm text-[#9ca3af] mb-4">
              Unban <span className="text-white font-medium">{truncateText(selectedBan.player.name, 20)}</span>? This will allow them to join immediately.
            </p>
            <div className="flex justify-end gap-2">
              <button onClick={() => setShowUnbanModal(false)} className="px-4 py-2 bg-[#252a32] hover:bg-[#2f333d] text-white rounded text-sm transition-colors">
                Cancel
              </button>
              <button onClick={handleUnban} className="px-4 py-2 bg-rose-500 hover:bg-rose-400 text-white rounded text-sm transition-colors">
                Unban Player
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Add Ban Modal */}
      {showAddBanModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center">
          <div className="fixed inset-0 bg-black/75"></div>
          <div className="relative bg-[#1e2128] rounded border border-[#2f333d] shadow-xl w-full max-w-md mx-4 max-h-[90vh] overflow-hidden flex flex-col">
            {/* Header */}
            <div className="flex items-center justify-between p-4 border-b border-[#2f333d] bg-[#16181e]">
              <div className="flex items-center gap-3">
                <div className="w-10 h-10 rounded bg-rose-500/20 flex items-center justify-center">
                  <i className="fas fa-gavel text-rose-400"></i>
                </div>
                <h3 className="text-lg font-semibold text-white">Add New Ban</h3>
              </div>
              <button onClick={() => setShowAddBanModal(false)} className="w-8 h-8 flex items-center justify-center rounded text-[#9ca3af] hover:text-white hover:bg-[#252a32] transition-colors">
                <i className="fas fa-times"></i>
              </button>
            </div>

            {/* Form */}
            <div className="flex-1 overflow-y-auto custom-scrollbar p-4 space-y-4">
              <div>
                <label className="block text-xs text-[#6b7280] mb-1.5">Player Name</label>
                <input
                  type="text"
                  value={newBan.playerName}
                  onChange={(e) => setNewBan({...newBan, playerName: e.target.value})}
                  placeholder="Enter player name"
                  className="w-full px-3 py-2 bg-[#252a32] border border-[#2f333d] rounded text-white text-sm placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049]"
                />
              </div>
              <div>
                <label className="block text-xs text-[#6b7280] mb-1.5">Identifier *</label>
                <input
                  type="text"
                  value={newBan.playerIdentifier}
                  onChange={(e) => setNewBan({...newBan, playerIdentifier: e.target.value})}
                  placeholder="steam:1100001... or license:..."
                  className="w-full px-3 py-2 bg-[#252a32] border border-[#2f333d] rounded text-white text-sm placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049]"
                />
              </div>
              <div>
                <label className="block text-xs text-[#6b7280] mb-1.5">Reason *</label>
                <textarea
                  value={newBan.reason}
                  onChange={(e) => setNewBan({...newBan, reason: e.target.value})}
                  placeholder="Enter ban reason"
                  rows={3}
                  className="w-full px-3 py-2 bg-[#252a32] border border-[#2f333d] rounded text-white text-sm placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049] resize-none"
                />
              </div>
              <div>
                <label className="block text-xs text-[#6b7280] mb-1.5">Duration *</label>
                <CustomSelect
                  options={durationOptions}
                  value={newBan.duration}
                  onChange={(v) => setNewBan({...newBan, duration: v})}
                  size="sm"
                />
              </div>
            </div>

            {/* Footer */}
            <div className="flex justify-end gap-2 p-4 border-t border-[#2f333d] bg-[#16181e]/50">
              <button onClick={() => setShowAddBanModal(false)} className="px-4 py-2 bg-[#252a32] hover:bg-[#2f333d] text-white rounded text-sm transition-colors">
                Cancel
              </button>
              <button 
                onClick={handleAddBan}
                disabled={!newBan.playerIdentifier || !newBan.reason}
                className="px-4 py-2 bg-white hover:bg-gray-200 disabled:bg-[#252a32] disabled:text-[#6b7280] disabled:cursor-not-allowed text-black rounded text-sm transition-colors"
              >
                Add Ban
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Edit Ban Modal */}
      {selectedBan && showEditBanModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center">
          <div className="fixed inset-0 bg-black/75"></div>
          <div className="relative bg-[#1e2128] rounded border border-[#2f333d] shadow-xl w-full max-w-md mx-4">
            {/* Header */}
            <div className="flex items-center justify-between p-4 border-b border-[#2f333d] bg-[#16181e]">
              <div className="flex items-center gap-3">
                <div className="w-10 h-10 rounded bg-white/10 flex items-center justify-center">
                  <i className="fas fa-pen text-white"></i>
                </div>
                <h3 className="text-lg font-semibold text-white">Edit Ban</h3>
              </div>
              <button onClick={() => setShowEditBanModal(false)} className="w-8 h-8 flex items-center justify-center rounded text-[#9ca3af] hover:text-white hover:bg-[#252a32] transition-colors">
                <i className="fas fa-times"></i>
              </button>
            </div>

            {/* Form */}
            <div className="p-4 space-y-4">
              <div className="bg-[#16181e] rounded p-3 border border-[#2f333d]">
                <div className="text-xs text-[#6b7280] mb-1">Player</div>
                <div className="text-white font-medium">{selectedBan.player.name}</div>
                <div className="text-xs text-[#6b7280] font-mono">{selectedBan.player.identifier}</div>
              </div>
              <div>
                <label className="block text-xs text-[#6b7280] mb-1.5">Reason *</label>
                <textarea
                  value={editBan.reason}
                  onChange={(e) => setEditBan({...editBan, reason: e.target.value})}
                  rows={3}
                  className="w-full px-3 py-2 bg-[#252a32] border border-[#2f333d] rounded text-white text-sm focus:outline-none focus:border-[#3a4049] resize-none"
                />
              </div>
              <div>
                <label className="block text-xs text-[#6b7280] mb-1.5">Duration *</label>
                <CustomSelect
                  options={durationOptions}
                  value={editBan.duration}
                  onChange={(v) => setEditBan({...editBan, duration: v})}
                  size="sm"
                />
              </div>
            </div>

            {/* Footer */}
            <div className="flex justify-end gap-2 p-4 border-t border-[#2f333d] bg-[#16181e]/50">
              <button 
                onClick={() => { setShowEditBanModal(false); setSelectedBan(null); }}
                className="px-4 py-2 bg-[#252a32] hover:bg-[#2f333d] text-white rounded text-sm transition-colors"
              >
                Cancel
              </button>
              <button 
                onClick={() => {
                  const updatedBans = bans.map(ban => 
                    ban.id === selectedBan.id 
                      ? { 
                          ...ban, 
                          reason: editBan.reason,
                          duration: editBan.duration,
                          expires: editBan.duration === 'permanent' 
                            ? undefined 
                            : (() => {
                                const date = new Date(ban.date);
                                const unit = editBan.duration.charAt(editBan.duration.length - 1);
                                const value = parseInt(editBan.duration.slice(0, -1));
                                if (unit === 'h') date.setHours(date.getHours() + value);
                                else if (unit === 'd') date.setDate(date.getDate() + value);
                                return date.toISOString();
                              })()
                        }
                      : ban
                  );
                  setBans(updatedBans);
                  setShowEditBanModal(false);
                  setSelectedBan(null);
                }}
                disabled={!editBan.reason}
                className="px-4 py-2 bg-white hover:bg-gray-200 disabled:bg-[#252a32] disabled:text-[#6b7280] disabled:cursor-not-allowed text-black rounded text-sm transition-colors"
              >
                Save Changes
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};

export default Bans;
