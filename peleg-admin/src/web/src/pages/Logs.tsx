import { isNuiMessage } from '../useNuiEvent';
import React, { useState, useEffect } from 'react';
import CustomSelect, { SelectOption } from '../components/ui/CustomSelect';

interface LogEntry {
  id: number;
  type: 'admin' | 'player' | 'server' | 'anticheat';
  severity: 'info' | 'warning' | 'error';
  action: string;
  target?: string;
  admin?: string;
  details?: string;
  adminIdentifiers?: string[];
  targetIdentifiers?: string[];
  adminSteamName?: string;
  targetSteamName?: string;
  timestamp: string;
}

// Normalize identifiers into string array regardless of incoming shape
const normalizeIdentifiers = (value: any): string[] => {
  if (!value) return [];
  if (Array.isArray(value)) return value.filter((v) => typeof v === 'string');
  if (typeof value === 'string') {
    const trimmed = value.trim();
    if (!trimmed || trimmed === 'null' || trimmed === 'undefined') return [];
    try {
      const parsed = JSON.parse(trimmed);
      if (Array.isArray(parsed)) return parsed.filter((v: any) => typeof v === 'string');
    } catch (_) {
      // Not JSON, fall through
    }
    if (trimmed.includes(',')) {
      return trimmed.split(',').map((s) => s.trim()).filter(Boolean);
    }
    return [trimmed];
  }
  if (typeof value === 'object') {
    const out: string[] = [];
    for (const key in value) {
      const v = (value as any)[key];
      if (typeof v === 'string') out.push(v);
    }
    return out;
  }
  return [];
};

// Normalize a raw log payload into LogEntry shape with safe arrays
const normalizeLogEntry = (raw: any): LogEntry => {
  const adminIdentifiers = normalizeIdentifiers(
    raw.adminIdentifiers ?? raw.admin_identifiers ?? raw.adminIdentifiersJson ?? raw.admin_identifiers_json
  );
  const targetIdentifiers = normalizeIdentifiers(
    raw.targetIdentifiers ?? raw.target_identifiers ?? raw.targetIdentifiersJson ?? raw.target_identifiers_json
  );
  const id = typeof raw.id === 'number' ? raw.id : parseInt(String(raw.id || 0), 10) || 0;
  const timestamp = typeof raw.timestamp === 'number'
    ? new Date(raw.timestamp * 1000).toISOString()
    : (raw.timestamp || new Date().toISOString());
  return {
    ...raw,
    id,
    adminIdentifiers,
    targetIdentifiers,
    timestamp,
  } as LogEntry;
};

interface PaginationInfo {
  currentPage: number;
  pageSize: number;
  totalLogs: number;
  totalPages: number;
}

// Filter options
const typeOptions: SelectOption[] = [
  { value: 'all', label: 'All Types', icon: 'fas fa-layer-group' },
  { value: 'admin', label: 'Admin Actions', icon: 'fas fa-shield-alt' },
  { value: 'player', label: 'Player Activity', icon: 'fas fa-user' },
  { value: 'server', label: 'Server Events', icon: 'fas fa-server' },
  { value: 'anticheat', label: 'Anticheat', icon: 'fas fa-bug' },
];

const severityOptions: SelectOption[] = [
  { value: 'all', label: 'All Severities', icon: 'fas fa-circle' },
  { value: 'info', label: 'Info', icon: 'fas fa-info-circle' },
  { value: 'warning', label: 'Warning', icon: 'fas fa-exclamation-triangle' },
  { value: 'error', label: 'Error', icon: 'fas fa-times-circle' },
];

const dateOptions: SelectOption[] = [
  { value: 'all', label: 'All Time', icon: 'fas fa-calendar' },
  { value: 'today', label: 'Today', icon: 'fas fa-sun' },
  { value: '24h', label: 'Last 24 Hours', icon: 'fas fa-clock' },
  { value: '3days', label: 'Last 3 Days', icon: 'fas fa-history' },
  { value: '7days', label: 'Last 7 Days', icon: 'fas fa-calendar-week' },
];

const sortOptions: SelectOption[] = [
  { value: 'newest', label: 'Newest First', icon: 'fas fa-arrow-down' },
  { value: 'oldest', label: 'Oldest First', icon: 'fas fa-arrow-up' },
];

const pageSizeOptions: SelectOption[] = [
  { value: '10', label: '10 per page' },
  { value: '20', label: '20 per page' },
  { value: '50', label: '50 per page' },
  { value: '100', label: '100 per page' },
];

const Logs: React.FC = () => {
  const [logs, setLogs] = useState<LogEntry[]>([]);
  const [filteredLogs, setFilteredLogs] = useState<LogEntry[]>([]);
  const [isLoading, setIsLoading] = useState(true);
  const [selectedLog, setSelectedLog] = useState<LogEntry | null>(null);
  const [currentPage, setCurrentPage] = useState(1);
  const [pageSize, setPageSize] = useState(50);
  const [pagination, setPagination] = useState<PaginationInfo>({
    currentPage: 1,
    pageSize: 50,
    totalLogs: 0,
    totalPages: 0
  });
  
  // Filters
  const [searchTerm, setSearchTerm] = useState('');
  const [typeFilter, setTypeFilter] = useState<string>('all');
  const [severityFilter, setSeverityFilter] = useState<string>('all');
  const [dateFilter, setDateFilter] = useState<string>('all');
  const [sortBy, setSortBy] = useState<'newest' | 'oldest'>('newest');
  const [identifierFilter, setIdentifierFilter] = useState<string>('');
  
  // Listen for log updates from the server
  useEffect(() => {
    const handleUpdateLogs = (event: MessageEvent) => {
      if (!isNuiMessage(event)) return;
      const data = event.data;
      if (data.action === 'updateServerLogs' && (data.logs || data.data)) {
        const rawLogs = data.logs ?? data.data;
        const normalized = Array.isArray(rawLogs) ? rawLogs.map(normalizeLogEntry) : [];
        setLogs(normalized);
        setFilteredLogs(normalized);
        if (data.pagination) {
          setPagination(data.pagination);
        }
        setIsLoading(false);
      }
    };

    window.addEventListener('message', handleUpdateLogs);
    return () => window.removeEventListener('message', handleUpdateLogs);
  }, []);
  
  // Handle type/page size changes
  useEffect(() => {
    setCurrentPage(1);
    fetchLogs(1, pageSize, typeFilter, searchTerm);
  }, [typeFilter, pageSize]);

  // Handle search term changes with debouncing
  useEffect(() => {
    const timeoutId = setTimeout(() => {
      if (searchTerm.length >= 3 || searchTerm.length === 0) {
        setCurrentPage(1);
        fetchLogs(1, pageSize, typeFilter, searchTerm);
      }
    }, 500);

    return () => clearTimeout(timeoutId);
  }, [searchTerm, typeFilter, pageSize]);
  
  // Apply client-side filters
  useEffect(() => {
    if (!logs.length) return;
    
    let result = [...logs];
    
    if (severityFilter !== 'all') {
      result = result.filter(log => log.severity === severityFilter);
    }
    
    if (dateFilter !== 'all') {
      const now = new Date();
      let filterDate = new Date();
      
      if (dateFilter === 'today') {
        filterDate.setHours(0, 0, 0, 0);
      } else if (dateFilter === '24h') {
        filterDate.setHours(now.getHours() - 24);
      } else if (dateFilter === '3days') {
        filterDate.setDate(now.getDate() - 3);
      } else if (dateFilter === '7days') {
        filterDate.setDate(now.getDate() - 7);
      }
      
      result = result.filter(log => new Date(log.timestamp) >= filterDate);
    }
    
    if (identifierFilter) {
      const filterTerm = identifierFilter.toLowerCase();
      result = result.filter(log => {
        const allIds = [...(log.adminIdentifiers || []), ...(log.targetIdentifiers || [])];
        return allIds.some(id => id.toLowerCase().includes(filterTerm));
      });
    }
    
    if (sortBy === 'newest') {
      result.sort((a, b) => new Date(b.timestamp).getTime() - new Date(a.timestamp).getTime());
    } else {
      result.sort((a, b) => new Date(a.timestamp).getTime() - new Date(b.timestamp).getTime());
    }
    
    setFilteredLogs(result);
  }, [logs, severityFilter, dateFilter, sortBy, identifierFilter]);
  
  // Format relative time
  const formatTimeAgo = (isoString: string) => {
    const date = new Date(isoString);
    const now = new Date();
    const seconds = Math.floor((now.getTime() - date.getTime()) / 1000);
    
    if (seconds < 60) return `${seconds}s ago`;
    const minutes = Math.floor(seconds / 60);
    if (minutes < 60) return `${minutes}m ago`;
    const hours = Math.floor(minutes / 60);
    if (hours < 24) return `${hours}h ago`;
    const days = Math.floor(hours / 24);
    return `${days}d ago`;
  };
  
  // Format date for display
  const formatDate = (isoString: string) => {
    const date = new Date(isoString);
    return date.toLocaleString('en-US', {
      year: 'numeric',
      month: 'short',
      day: 'numeric',
      hour: '2-digit',
      minute: '2-digit',
      second: '2-digit'
    });
  };
  
  // Get icon for log type
  const getTypeIcon = (type: string) => {
    switch (type) {
      case 'admin': return <i className="fas fa-shield-alt text-white"></i>;
      case 'player': return <i className="fas fa-user text-blue-400"></i>;
      case 'server': return <i className="fas fa-server text-[#9ca3af]"></i>;
      case 'anticheat': return <i className="fas fa-bug text-rose-500"></i>;
      default: return <i className="fas fa-circle text-[#6b7280]"></i>;
    }
  };
  
  // Get type badge
  const getTypeBadge = (type: string) => {
    const styles: Record<string, string> = {
      admin: 'bg-white/10 text-white',
      player: 'bg-blue-500/20 text-blue-300',
      server: 'bg-[#252a32] text-[#9ca3af]',
      anticheat: 'bg-rose-500/20 text-rose-300',
    };
    return (
      <span className={`px-2 py-0.5 text-xs rounded ${styles[type] || 'bg-[#252a32] text-[#9ca3af]'}`}>
        {type.charAt(0).toUpperCase() + type.slice(1)}
      </span>
    );
  };
  
  // Get severity badge
  const getSeverityBadge = (severity: string) => {
    const styles: Record<string, string> = {
      info: 'bg-white/10 text-white',
      warning: 'bg-amber-500/20 text-amber-300',
      error: 'bg-rose-500/20 text-rose-300',
    };
    return (
      <span className={`px-2 py-0.5 text-xs rounded ${styles[severity] || 'bg-[#252a32] text-[#9ca3af]'}`}>
        {severity.charAt(0).toUpperCase() + severity.slice(1)}
      </span>
    );
  };
  
  // Get action text with formatting
  const getActionText = (log: LogEntry) => {
    if (log.type === 'admin' && log.admin && log.target) {
      return (
        <span>
          <span className="text-white">{log.admin}</span>
          <span className="text-[#6b7280]"> {log.action} </span>
          <span className="text-blue-400">{log.target}</span>
        </span>
      );
    } else if (log.target) {
      return (
        <span>
          <span className="text-blue-400">{log.target}</span>
          <span className="text-[#6b7280]"> {log.action}</span>
        </span>
      );
    }
    return <span className="text-white">{log.action}</span>;
  };

  // Clear all filters
  const clearFilters = () => {
    setSearchTerm('');
    setTypeFilter('all');
    setSeverityFilter('all');
    setDateFilter('all');
    setIdentifierFilter('');
    setCurrentPage(1);
    fetchLogs(1, pageSize, 'all', '');
  };

  // Fetch logs function
  const fetchLogs = (page: number, size: number, logType?: string, search?: string) => {
    setIsLoading(true);
    fetch('https://peleg-admin/getServerLogs', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        logType: logType !== 'all' ? logType : null,
        page: page,
        pageSize: size,
        searchTerm: search || searchTerm
      })
    })
    .then(response => response.json())
    .then(data => {
      if (data.logs) {
        const normalized = Array.isArray(data.logs) ? data.logs.map(normalizeLogEntry) : [];
        setLogs(normalized);
        setFilteredLogs(normalized);
        setPagination(data.pagination || { currentPage: page, pageSize: size, totalLogs: 0, totalPages: 0 });
      }
      setIsLoading(false);
    })
    .catch(() => {
      setLogs([]);
      setFilteredLogs([]);
      setPagination({ currentPage: page, pageSize: size, totalLogs: 0, totalPages: 0 });
      setIsLoading(false);
    });
  };

  const handleRefresh = () => {
    fetchLogs(currentPage, pageSize, typeFilter, searchTerm);
  };

  // Format identifiers for display
  const formatIdentifier = (id: string) => {
    const [type, value] = id.split(':');
    const icons: Record<string, string> = {
      license: 'fas fa-id-card text-blue-400',
      steam: 'fab fa-steam text-[#6b7280]',
      discord: 'fab fa-discord text-indigo-400',
      ip: 'fas fa-network-wired text-emerald-400',
    };
    return { type, value, icon: icons[type] || 'fas fa-tag text-[#6b7280]' };
  };

  return (
    <div className="h-full flex flex-col">
      {/* Header - Compact */}
      <div className="flex items-center justify-between mb-4">
        <h1 className="text-2xl font-bold text-white">Logs</h1>
        <div className="flex items-center gap-2">
          <button 
            onClick={handleRefresh}
            className="h-9 w-9 rounded flex items-center justify-center bg-[#1e2128] hover:bg-[#252a32] text-[#9ca3af] hover:text-white transition-colors border border-[#2f333d]"
            title="Refresh"
          >
            <i className="fas fa-sync-alt text-sm"></i>
          </button>
        </div>
      </div>

      {/* Filters Row - Compact */}
      <div className="flex flex-wrap items-center gap-3 mb-4">
        {/* Search */}
        <div className="relative flex-1 min-w-[200px] max-w-md">
          <input
            type="text"
            placeholder="Search logs..."
            value={searchTerm}
            onChange={(e) => setSearchTerm(e.target.value)}
            className="w-full px-3 py-2 pl-9 bg-[#252a32] border border-[#2f333d] rounded text-white text-sm placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049]"
          />
          <i className="fas fa-search absolute left-3 top-1/2 transform -translate-y-1/2 text-[#6b7280] text-sm"></i>
        </div>

        {/* Filter Selects */}
        <CustomSelect
          options={typeOptions}
          value={typeFilter}
          onChange={setTypeFilter}
          size="sm"
          className="w-40"
        />
        <CustomSelect
          options={severityOptions}
          value={severityFilter}
          onChange={setSeverityFilter}
          size="sm"
          className="w-40"
        />
        <CustomSelect
          options={dateOptions}
          value={dateFilter}
          onChange={setDateFilter}
          size="sm"
          className="w-40"
        />
        <CustomSelect
          options={sortOptions}
          value={sortBy}
          onChange={(v) => setSortBy(v as 'newest' | 'oldest')}
          size="sm"
          className="w-36"
        />

        {/* Reset */}
        <button
          onClick={clearFilters}
          className="px-3 py-2 bg-[#252a32] hover:bg-[#2f333d] text-[#9ca3af] hover:text-white rounded transition-colors text-sm border border-[#2f333d]"
        >
          <i className="fas fa-times mr-1.5"></i>
          Reset
        </button>
      </div>

      {/* Stats Bar */}
      <div className="flex items-center justify-between mb-3 text-sm">
        <span className="text-[#6b7280]">
          Showing <span className="text-white">{filteredLogs.length}</span> of <span className="text-white">{logs.length}</span> logs
        </span>
        <CustomSelect
          options={pageSizeOptions}
          value={pageSize.toString()}
          onChange={(v) => {
            const newSize = parseInt(v);
            setPageSize(newSize);
            setCurrentPage(1);
            fetchLogs(1, newSize, typeFilter, searchTerm);
          }}
          size="sm"
          className="w-32"
        />
      </div>

      {/* Logs Table */}
      <div className="flex-1 bg-[#1e2128] rounded border border-[#2f333d] overflow-hidden flex flex-col min-h-0">
        {isLoading ? (
          <div className="flex-1 flex items-center justify-center">
            <div className="animate-spin text-white">
              <i className="fas fa-circle-notch text-2xl"></i>
            </div>
          </div>
        ) : filteredLogs.length === 0 ? (
          <div className="flex-1 flex flex-col items-center justify-center">
            <i className="fas fa-folder-open text-[#6b7280] text-3xl mb-3"></i>
            <p className="text-[#9ca3af]">No logs found</p>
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
                    <th className="px-3 py-2 text-left text-xs font-medium text-[#6b7280] w-10">Type</th>
                    <th className="px-3 py-2 text-left text-xs font-medium text-[#6b7280] w-24">Time</th>
                    <th className="px-3 py-2 text-left text-xs font-medium text-[#6b7280]">Action</th>
                    <th className="px-3 py-2 text-left text-xs font-medium text-[#6b7280] w-24">Severity</th>
                    <th className="px-3 py-2 text-left text-xs font-medium text-[#6b7280] w-32">Details</th>
                  </tr>
                </thead>
                <tbody className="divide-y divide-[#2f333d]">
                  {filteredLogs.map((log) => (
                    <tr 
                      key={log.id} 
                      onClick={() => setSelectedLog(log)}
                      className="hover:bg-[#252a32]/50 transition-colors cursor-pointer group"
                    >
                      <td className="px-3 py-2">
                        <div className="flex items-center justify-center w-8 h-8">
                          {getTypeIcon(log.type)}
                        </div>
                      </td>
                      <td className="px-3 py-2">
                        <span className="text-xs text-[#9ca3af]">{formatTimeAgo(log.timestamp)}</span>
                      </td>
                      <td className="px-3 py-2">
                        <div className="text-sm">{getActionText(log)}</div>
                      </td>
                      <td className="px-3 py-2">
                        {getSeverityBadge(log.severity)}
                      </td>
                      <td className="px-3 py-2">
                        <span className="text-xs text-[#6b7280] truncate block max-w-[120px]">
                          {log.details || '-'}
                        </span>
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>

            {/* Pagination */}
            {pagination.totalPages > 1 && (
              <div className="flex justify-center items-center gap-2 p-3 border-t border-[#2f333d] bg-[#16181e]">
                <button
                  onClick={() => {
                    const newPage = Math.max(1, currentPage - 1);
                    setCurrentPage(newPage);
                    fetchLogs(newPage, pageSize, typeFilter, searchTerm);
                  }}
                  disabled={currentPage === 1}
                  className="w-8 h-8 flex items-center justify-center rounded bg-[#252a32] hover:bg-[#2f333d] text-[#9ca3af] hover:text-white disabled:opacity-50 disabled:cursor-not-allowed transition-colors"
                >
                  <i className="fas fa-chevron-left text-xs"></i>
                </button>
                <span className="text-sm text-[#9ca3af]">
                  {pagination.currentPage} / {pagination.totalPages}
                </span>
                <button 
                  onClick={() => {
                    const newPage = Math.min(pagination.totalPages, currentPage + 1);
                    setCurrentPage(newPage);
                    fetchLogs(newPage, pageSize, typeFilter, searchTerm);
                  }}
                  disabled={currentPage === pagination.totalPages}
                  className="w-8 h-8 flex items-center justify-center rounded bg-[#252a32] hover:bg-[#2f333d] text-[#9ca3af] hover:text-white disabled:opacity-50 disabled:cursor-not-allowed transition-colors"
                >
                  <i className="fas fa-chevron-right text-xs"></i>
                </button>
              </div>
            )}
          </>
        )}
      </div>

      {/* Log Detail Modal - Improved */}
      {selectedLog && (
        <div className="fixed inset-0 z-50 flex items-center justify-center" onClick={() => setSelectedLog(null)}>
          <div className="fixed inset-0 bg-black/75" onClick={() => setSelectedLog(null)}></div>
          <div 
            className="relative bg-[#1e2128] rounded border border-[#2f333d] shadow-xl w-full max-w-lg mx-4 max-h-[85vh] overflow-hidden flex flex-col"
            onClick={e => e.stopPropagation()}
          >
            {/* Header */}
            <div className="flex items-center justify-between p-4 border-b border-[#2f333d] bg-[#16181e]">
              <div className="flex items-center gap-3">
                <div className="w-10 h-10 rounded bg-[#252a32] flex items-center justify-center">
                  {getTypeIcon(selectedLog.type)}
                </div>
                <div>
                  <h3 className="text-lg font-semibold text-white">Log Details</h3>
                  <div className="flex items-center gap-2 mt-0.5">
                    {getTypeBadge(selectedLog.type)}
                    {getSeverityBadge(selectedLog.severity)}
                  </div>
                </div>
              </div>
              <button
                onClick={() => setSelectedLog(null)}
                className="w-8 h-8 flex items-center justify-center rounded text-[#9ca3af] hover:text-white hover:bg-[#252a32] transition-colors"
              >
                <i className="fas fa-times"></i>
              </button>
            </div>

            {/* Content */}
            <div className="flex-1 overflow-y-auto custom-scrollbar p-4 space-y-4">
              {/* Action */}
              <div className="bg-[#16181e] rounded p-3 border border-[#2f333d]">
                <div className="text-xs text-[#6b7280] mb-1">Action</div>
                <div className="text-white">{getActionText(selectedLog)}</div>
              </div>

              {/* Details */}
              {selectedLog.details && (
                <div>
                  <div className="text-xs text-[#6b7280] mb-1">Details</div>
                  <div className="text-sm text-[#9ca3af] bg-[#16181e] rounded p-3 border border-[#2f333d]">
                    {selectedLog.details}
                  </div>
                </div>
              )}

              {/* Timestamp */}
              <div className="grid grid-cols-2 gap-3">
                <div className="bg-[#16181e] rounded p-3 border border-[#2f333d]">
                  <div className="text-xs text-[#6b7280] mb-1">Timestamp</div>
                  <div className="text-sm text-white">{formatDate(selectedLog.timestamp)}</div>
                </div>
                <div className="bg-[#16181e] rounded p-3 border border-[#2f333d]">
                  <div className="text-xs text-[#6b7280] mb-1">Log ID</div>
                  <div className="text-sm text-white font-mono">#{selectedLog.id}</div>
                </div>
              </div>

              {/* Admin Identifiers */}
              {selectedLog.adminIdentifiers && selectedLog.adminIdentifiers.length > 0 && (
                <div>
                  <div className="text-xs text-[#6b7280] mb-2 flex items-center gap-2">
                    <i className="fas fa-shield-alt"></i>
                    Admin Identifiers
                  </div>
                  <div className="space-y-1.5">
                    {selectedLog.adminIdentifiers.map((id, idx) => {
                      const { icon } = formatIdentifier(id);
                      return (
                        <div key={idx} className="flex items-center gap-2 bg-[#16181e] rounded p-2 border border-[#2f333d]">
                          <i className={`${icon} w-4 text-center text-xs`}></i>
                          <span className="text-xs text-[#9ca3af] font-mono flex-1 truncate">{id}</span>
                          <button
                            onClick={() => window.postMessage({ action: 'copyToClipboard', data: id }, '*')}
                            className="px-2 py-1 rounded bg-[#252a32] hover:bg-[#2f333d] text-white text-xs"
                          >
                            <i className="fas fa-copy"></i>
                          </button>
                        </div>
                      );
                    })}
                  </div>
                </div>
              )}

              {/* Target Identifiers */}
              {selectedLog.targetIdentifiers && selectedLog.targetIdentifiers.length > 0 && (
                <div>
                  <div className="text-xs text-[#6b7280] mb-2 flex items-center gap-2">
                    <i className="fas fa-user"></i>
                    Target Identifiers
                  </div>
                  <div className="space-y-1.5">
                    {selectedLog.targetIdentifiers.map((id, idx) => {
                      const { icon } = formatIdentifier(id);
                      return (
                        <div key={idx} className="flex items-center gap-2 bg-[#16181e] rounded p-2 border border-[#2f333d]">
                          <i className={`${icon} w-4 text-center text-xs`}></i>
                          <span className="text-xs text-[#9ca3af] font-mono flex-1 truncate">{id}</span>
                          <button
                            onClick={() => window.postMessage({ action: 'copyToClipboard', data: id }, '*')}
                            className="px-2 py-1 rounded bg-[#252a32] hover:bg-[#2f333d] text-white text-xs"
                          >
                            <i className="fas fa-copy"></i>
                          </button>
                        </div>
                      );
                    })}
                  </div>
                </div>
              )}
            </div>

            {/* Footer */}
            <div className="flex items-center justify-between p-4 border-t border-[#2f333d] bg-[#16181e]/50">
              <span className="text-xs text-[#6b7280]">{formatTimeAgo(selectedLog.timestamp)}</span>
              <div className="flex gap-2">
                {selectedLog.admin && (
                  <button
                    onClick={() => {
                      window.dispatchEvent(new CustomEvent('openPlayerManagementFromLogs', {
                        detail: { role: 'admin', name: selectedLog.admin, identifiers: selectedLog.adminIdentifiers }
                      }));
                    }}
                    className="px-3 py-1.5 bg-[#252a32] hover:bg-[#2f333d] text-white rounded text-sm transition-colors"
                  >
                    Admin Options
                  </button>
                )}
                {selectedLog.target && (
                  <button
                    onClick={() => {
                      window.dispatchEvent(new CustomEvent('openPlayerManagementFromLogs', {
                        detail: { role: 'target', name: selectedLog.target, identifiers: selectedLog.targetIdentifiers }
                      }));
                    }}
                    className="px-3 py-1.5 bg-white/10 hover:bg-white/20 border border-white/20 text-white rounded text-sm transition-colors"
                  >
                    Target Options
                  </button>
                )}
              </div>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};

export default Logs;
