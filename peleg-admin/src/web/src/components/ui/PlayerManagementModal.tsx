import { isNuiMessage } from '../../useNuiEvent';
import React, { useState, useEffect, useMemo, useRef } from 'react';
import CustomSelect, { SelectOption } from './CustomSelect';
import { getPlayerManagementSettings, useUiConfig } from '../../hooks/useUiConfig';
import { getPlayerTargetPayload } from '../../utils/playerTarget';

interface PlayerManagementModalProps {
  isOpen: boolean;
  onClose: () => void;
  playerName: string;
  playerId: number;
  playerDisplayId?: string | number;
  isOffline?: boolean;
  identifier?: string;
  permissionGroupName?: string;
}

interface MoneyData {
  cash: number;
  bank: number;
  crypto: number;
}

interface JobData {
  name: string;
  label: string;
  grades: Array<{
    level: number;
    name: string;
    label: string;
    salary?: number;
  }>;
}

interface GangData {
  name: string;
  label: string;
  grades: Array<{
    level: number;
    name: string;
    label: string;
  }>;
}

interface GroupData {
  name: string;
  label: string;
  type?: string;
}

const PlayerManagementModal: React.FC<PlayerManagementModalProps> = ({ isOpen, onClose, playerName, playerId, playerDisplayId, isOffline = false, identifier, permissionGroupName }) => {
  const [activeTab, setActiveTab] = useState<'items' | 'money' | 'jobs'>('items');
  const [itemName, setItemName] = useState('');
  const [itemAmount, setItemAmount] = useState(1);
  const [moneyType, setMoneyType] = useState<'cash' | 'bank' | 'crypto'>('cash');
  const [moneyAmount, setMoneyAmount] = useState('');
  const [actionType, setActionType] = useState<'give' | 'set'>('give');
  const [playerMoney, setPlayerMoney] = useState<MoneyData>({ cash: 0, bank: 0, crypto: 0 });
  const [isLoading, setIsLoading] = useState(false);
  
  // Job management state
  const [jobs, setJobs] = useState<JobData[]>([]);
  const [gangs, setGangs] = useState<GangData[]>([]);
  const [groups, setGroups] = useState<GroupData[]>([]);
  const [selectedJob, setSelectedJob] = useState('');
  const [selectedJobGrade, setSelectedJobGrade] = useState(0);
  const [selectedGang, setSelectedGang] = useState('');
  const [selectedGangGrade, setSelectedGangGrade] = useState(0);
  const [selectedGroup, setSelectedGroup] = useState('');
  const [currentPlayerJob, setCurrentPlayerJob] = useState<{name: string, grade: number}>({ name: 'unemployed', grade: 0 });
  const [currentPlayerGang, setCurrentPlayerGang] = useState<{name: string, grade: number}>({ name: 'none', grade: 0 });
  const [currentPlayerGroups, setCurrentPlayerGroups] = useState<Array<{name: string, label?: string, type?: string, grade?: number}>>([]);
  const [availableItemOptions, setAvailableItemOptions] = useState<SelectOption[]>([]);
  const [isItemOptionsLoading, setIsItemOptionsLoading] = useState(false);
  const itemSearchDebounceRef = useRef<number | null>(null);

  // Money types
  const moneyTypes = useMemo(() => [
    { value: 'cash', label: 'Cash', icon: 'fa-solid fa-money-bill-wave' },
    { value: 'bank', label: 'Bank', icon: 'fa-solid fa-university' },
    { value: 'crypto', label: 'Crypto', icon: 'fa-solid fa-bitcoin' }
  ], []);

  const [headerGroup, setHeaderGroup] = useState<string | undefined>(permissionGroupName);
  const uiConfig = useUiConfig();
  const managementSettings = getPlayerManagementSettings(uiConfig);
  const managementCardCount = [managementSettings.showJobManagement, managementSettings.showGangManagement].filter(Boolean).length;
  const hasAnyManagementSection = managementSettings.showJobManagement || managementSettings.showGangManagement || managementSettings.showGroupManagement;
  const inputFieldClass = 'w-full bg-secondary-900/70 border border-secondary-700 rounded-md py-2.5 px-3 text-white placeholder-secondary-500 focus:outline-none focus:ring-1 focus:ring-primary-500 focus:border-primary-500 disabled:opacity-50 disabled:cursor-not-allowed';
  const target = useMemo(() => getPlayerTargetPayload({
    id: playerId,
    isOnline: !isOffline,
    identifier,
    citizenid: identifier,
    license: identifier,
    identifiers: identifier ? { license: identifier } : undefined,
    name: playerName
  }), [identifier, isOffline, playerId, playerName]);

  useEffect(() => {
    if (isOpen && (target.playerId !== undefined || target.identifier)) {
      // Reset all form states first
      setItemName('');
      setItemAmount(1);
      setMoneyAmount('');
      setSelectedJob('');
      setSelectedJobGrade(0);
      setSelectedGang('');
      setSelectedGangGrade(0);
      setSelectedGroup('');
      setCurrentPlayerJob({ name: 'unemployed', grade: 0 });
      setCurrentPlayerGang({ name: 'none', grade: 0 });
      setCurrentPlayerGroups([]);
      setPlayerMoney({ cash: 0, bank: 0, crypto: 0 });
      setJobs([]);
      setGangs([]);
      setGroups([]);
      
      // Fetch fresh data for the new player
      fetchPlayerMoney();
      fetchItemOptions('');
      if (managementSettings.showJobManagement && !managementSettings.useJobTextInput) {
        fetchJobs();
      }
      if (managementSettings.showGangManagement && !managementSettings.useGangTextInput) {
        fetchGangs();
      }
      if (managementSettings.showGroupManagement) {
        fetchGroups();
      }
      fetchPlayerJobInfo();
      // Request player data to populate permission group badge
      fetch('https://peleg-admin/getPlayerData', {
        method: 'POST',
        headers: {
          'Content-Type': 'application/json; charset=UTF-8',
        },
        body: JSON.stringify({
          playerId: target.isOffline ? undefined : target.playerId,
          identifier: target.identifier
        })
      }).catch(() => {});
    }
  }, [
    isOpen,
    managementSettings.useGangTextInput,
    managementSettings.useJobTextInput,
    managementSettings.showGangManagement,
    managementSettings.showGroupManagement,
    managementSettings.showJobManagement,
    target.identifier,
    target.isOffline,
    target.playerId
  ]);

  useEffect(() => {
    const handler = (event: MessageEvent) => {
      if (!isNuiMessage(event)) return;
      const data = event.data;
      if (data && data.action === 'updatePlayerData' && data.player) {
        if (data.player.id === playerId && data.player.permissionGroup) {
          setHeaderGroup(data.player.permissionGroup as string);
        }
      }
    };
    window.addEventListener('message', handler);
    return () => window.removeEventListener('message', handler);
  }, [playerId]);



  const resolveItemImageUrl = (item: any) => {
    const raw = String(item?.image || item?.icon || item?.imagePath || '').trim();
    if (!raw) return undefined;
    if (/^(https?:\/\/|data:|nui:\/\/|\/)/i.test(raw)) return raw;
    const fileName = raw.includes('.') ? raw : `${raw}.png`;
    return `https://cfx-nui-qb-inventory/html/images/${fileName}`;
  };

  const fetchItemOptions = (search = '') => {
    setIsItemOptionsLoading(true);
    fetch('https://peleg-admin/getAllItems', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json; charset=UTF-8',
      },
      body: JSON.stringify({ search, limit: 40 })
    }).then(response => response.json())
    .then(data => {
      const rawItems = Array.isArray(data?.items) ? data.items : [];
      const options: SelectOption[] = rawItems
        .map((item: any) => {
          const name = String(item?.name || '').trim();
          if (!name) return null;
          return {
            value: name,
            label: String(item?.label || name),
            icon: 'fa-solid fa-box',
            image: resolveItemImageUrl(item)
          } as SelectOption;
        })
        .filter((item: SelectOption | null): item is SelectOption => item !== null);
      setAvailableItemOptions(options);
    }).catch(err => {
      console.error('Error fetching items:', err);
      setAvailableItemOptions([]);
    }).finally(() => {
      setIsItemOptionsLoading(false);
    });
  };

  const handleItemSearchChange = (query: string) => {
    if (itemSearchDebounceRef.current) {
      window.clearTimeout(itemSearchDebounceRef.current);
    }
    itemSearchDebounceRef.current = window.setTimeout(() => {
      fetchItemOptions(query);
    }, 180);
  };

  useEffect(() => () => {
    if (itemSearchDebounceRef.current) {
      window.clearTimeout(itemSearchDebounceRef.current);
    }
  }, []);

  const fetchJobs = () => {
    fetch('https://peleg-admin/getJobs', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json; charset=UTF-8',
      },
      body: JSON.stringify({})
    }).then(response => response.json())
    .then(data => {
      if (data.status === 'ok' && data.jobs) {
        setJobs(data.jobs);
      }
    }).catch(err => {
      console.error('Error fetching jobs:', err);
    });
  };

  const fetchGangs = () => {
    fetch('https://peleg-admin/getGangs', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json; charset=UTF-8',
      },
      body: JSON.stringify({})
    }).then(response => response.json())
    .then(data => {
      if (data.status === 'ok' && data.gangs) {
        setGangs(data.gangs);
      }
    }).catch(err => {
      console.error('Error fetching gangs:', err);
    });
  };

  const fetchGroups = () => {
    fetch('https://peleg-admin/getGroups', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json; charset=UTF-8',
      },
      body: JSON.stringify({})
    }).then(response => response.json())
    .then(data => {
      if (data.status === 'ok' && Array.isArray(data.groups)) {
        setGroups(data.groups);
      }
    }).catch(err => {
      console.error('Error fetching groups:', err);
    });
  };

  const fetchPlayerJobInfo = () => {
    fetch('https://peleg-admin/getPlayerJobInfo', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json; charset=UTF-8',
      },
      body: JSON.stringify({
        playerId: target.playerId,
        isOffline: target.isOffline,
        identifier: target.identifier
      })
    }).then(response => response.json())
    .then(data => {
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
    }).catch(err => {
      console.error('Error fetching player job info:', err);
    });
  };

  const fetchPlayerMoney = () => {
    fetch('https://peleg-admin/getPlayerMoney', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json; charset=UTF-8',
      },
      body: JSON.stringify({
        playerId: target.playerId,
        isOffline: target.isOffline,
        identifier: target.identifier
      })
    }).then(response => response.json())
    .then(data => {
      if (data.status === 'ok' && data.money) {
        // Ensure all money values are numbers
        setPlayerMoney({
          cash: typeof data.money.cash === 'number' ? data.money.cash : 0,
          bank: typeof data.money.bank === 'number' ? data.money.bank : 0,
          crypto: typeof data.money.crypto === 'number' ? data.money.crypto : 0
        });
      }
    }).catch(err => {
      console.error('Error fetching player money:', err);
      // Set default values on error
      setPlayerMoney({ cash: 0, bank: 0, crypto: 0 });
    });
  };

  const handleGiveItem = () => {
    if (!itemName.trim() || itemAmount <= 0) return;

    setIsLoading(true);
    fetch('https://peleg-admin/giveItem', {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json; charset=UTF-8',
      },
      body: JSON.stringify({
        playerId: playerId,
        itemName: itemName.trim(),
        amount: itemAmount,
        metadata: {}
      })
    }).then(response => response.json())
    .then(data => {
      if (data.status === 'ok') {
        setItemName('');
        setItemAmount(1);
      }
    }).catch(err => {
      console.error('Error giving item:', err);
    }).finally(() => {
      setIsLoading(false);
    });
  };

  const handleAddGroup = () => {
    if (!selectedGroup) return;

    setIsLoading(true);
    fetch('https://peleg-admin/addGroup', {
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
    }).then(response => response.json())
    .then(data => {
      if (data.status === 'ok') {
        setSelectedGroup('');
        fetchPlayerJobInfo();
      }
    }).catch(err => {
      console.error('Error adding group:', err);
    }).finally(() => {
      setIsLoading(false);
    });
  };

  const handleRemoveGroup = (groupName: string) => {
    if (!groupName) return;

    setIsLoading(true);
    fetch('https://peleg-admin/removeGroup', {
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
    }).then(response => response.json())
    .then(data => {
      if (data.status === 'ok') {
        fetchPlayerJobInfo();
      }
    }).catch(err => {
      console.error('Error removing group:', err);
    }).finally(() => {
      setIsLoading(false);
    });
  };

  const handleMoneyAction = () => {
    if (!moneyAmount || parseFloat(moneyAmount) <= 0) return;

    const amount = parseFloat(moneyAmount);
    const endpoint = actionType === 'give' ? 'giveMoney' : 'setMoney';

    setIsLoading(true);
    fetch(`https://peleg-admin/${endpoint}`, {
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
    }).then(response => response.json())
    .then(data => {
      if (data.status === 'ok') {
        setMoneyAmount('');
        // Data will be refreshed automatically via server events
      }
    }).catch(err => {
      console.error('Error with money action:', err);
    }).finally(() => {
      setIsLoading(false);
    });
  };

  const handleSetJob = () => {
    const jobName = selectedJob.trim();
    if (!jobName) return;

    setIsLoading(true);
    fetch('https://peleg-admin/setJob', {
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
    }).then(response => response.json())
    .then(data => {
      if (data.status === 'ok') {
        setCurrentPlayerJob({ name: jobName, grade: selectedJobGrade });
        setSelectedJob('');
        setSelectedJobGrade(0);
        
        // Data will be refreshed automatically via server events
      }
    }).catch(err => {
      console.error('Error setting job:', err);
    }).finally(() => {
      setIsLoading(false);
    });
  };

  const handleSetGang = () => {
    const gangName = selectedGang.trim();
    if (!gangName) return;

    setIsLoading(true);
    fetch('https://peleg-admin/setGang', {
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
    }).then(response => response.json())
    .then(data => {
      if (data.status === 'ok') {
        setCurrentPlayerGang({ name: gangName, grade: selectedGangGrade });
        setSelectedGang('');
        setSelectedGangGrade(0);
        
        // Data will be refreshed automatically via server events
      }
    }).catch(err => {
      console.error('Error setting gang:', err);
    }).finally(() => {
      setIsLoading(false);
    });
  };

  const formatCurrency = (amount: number | undefined): string => {
    if (amount === undefined || amount === null) {
      return '$0';
    }
    return new Intl.NumberFormat('en-US', {
      style: 'currency',
      currency: 'USD',
      minimumFractionDigits: 0,
      maximumFractionDigits: 0
    }).format(amount);
  };

  if (!isOpen) return null;

  return (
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
            <div className="w-10 h-10 rounded-lg bg-primary-600 flex items-center justify-center text-white mr-3">
              <i className="fa-solid fa-user-cog text-lg"></i>
            </div>
            <div>
              <div className="flex items-center gap-2">
                <h3 className="text-white font-semibold text-lg">Player Management</h3>
                {headerGroup && (
                  <span className="inline-flex items-center text-xs px-2 py-0.5 rounded-full bg-primary-600/30 text-primary-300 border border-primary-700/60">
                    {headerGroup}
                  </span>
                )}
              </div>
                    <p className="text-secondary-400 text-sm">
                      {playerName} (ID: {playerDisplayId ?? playerId})
                {isOffline && <span className="ml-2 text-warning-500 text-xs">(Offline)</span>}
              </p>
            </div>
          </div>
          <button
            onClick={onClose}
            className="text-secondary-400 hover:text-white transition-colors"
          >
            <i className="fa-solid fa-times text-xl"></i>
          </button>
        </div>

        {/* Tab Selector */}
        <div className="px-6 pt-4">
          <div className="bg-secondary-800 rounded-lg p-1 flex border border-secondary-700">
            <button
              className={`flex-1 px-4 py-2 rounded-md text-sm font-medium transition-colors ${
                activeTab === 'items' 
                  ? 'bg-primary-600 text-white' 
                  : 'text-secondary-400 hover:text-white'
              }`}
              onClick={() => setActiveTab('items')}
            >
              <i className="fa-solid fa-box mr-2"></i>
              Items
            </button>
            <button
              className={`flex-1 px-4 py-2 rounded-md text-sm font-medium transition-colors ${
                activeTab === 'money' 
                  ? 'bg-success-600 text-white' 
                  : 'text-secondary-400 hover:text-white'
              }`}
              onClick={() => setActiveTab('money')}
            >
              <i className="fa-solid fa-money-bill-wave mr-2"></i>
              Money
            </button>
            <button
              className={`flex-1 px-4 py-2 rounded-md text-sm font-medium transition-colors ${
                activeTab === 'jobs' 
                  ? 'bg-warning-600 text-white' 
                  : 'text-secondary-400 hover:text-white'
              }`}
              onClick={() => setActiveTab('jobs')}
            >
              <i className={`${managementSettings.managementTabIcon} mr-2`}></i>
              {managementSettings.managementTabLabel}
            </button>
          </div>
        </div>

        {/* Content */}
        <div className="p-6">
          {activeTab === 'items' && (
            // Items Tab
            <div className="space-y-6">
              {/* Current Money Display */}
              <div className="bg-secondary-800/50 rounded-lg p-4 border border-secondary-700">
                <h4 className="text-white font-medium mb-3 flex items-center">
                  <i className="fa-solid fa-money-bill-wave text-success-500 mr-2"></i>
                  Current Money
                </h4>
                <div className="grid grid-cols-3 gap-3">
                  <div className="bg-secondary-900/70 rounded-md p-3">
                    <div className="text-xs text-secondary-400 mb-1">Cash</div>
                    <div className="text-white font-medium">{formatCurrency(playerMoney.cash)}</div>
                  </div>
                  <div className="bg-secondary-900/70 rounded-md p-3">
                    <div className="text-xs text-secondary-400 mb-1">Bank</div>
                    <div className="text-white font-medium">{formatCurrency(playerMoney.bank)}</div>
                  </div>
                  <div className="bg-secondary-900/70 rounded-md p-3">
                    <div className="text-xs text-secondary-400 mb-1">Crypto</div>
                    <div className="text-white font-medium">{formatCurrency(playerMoney.crypto)}</div>
                  </div>
                </div>
              </div>

              {/* Give Item Section */}
              <div className="bg-secondary-800/50 rounded-lg p-4 border border-secondary-700">
                <h4 className="text-white font-medium mb-3 flex items-center">
                  <i className="fa-solid fa-gift text-primary-500 mr-2"></i>
                  Give Item
                </h4>
                
                <div className="space-y-4">
                  {/* Item Selector */}
                  <div>
                    <label className="block text-secondary-400 text-sm font-medium mb-2">
                      Item Name
                    </label>
                    <CustomSelect
                      options={availableItemOptions}
                      value={itemName}
                      onChange={setItemName}
                      placeholder="Search and select an item..."
                      searchable={true}
                      disabled={false}
                      size="md"
                      variant="filled"
                      onOpen={() => { if (availableItemOptions.length === 0) fetchItemOptions(''); }}
                      onSearchChange={handleItemSearchChange}
                      loading={isItemOptionsLoading}
                    />
                  </div>

                  {/* Amount Input */}
                  <div>
                    <label className="block text-secondary-400 text-sm font-medium mb-2">
                      Amount
                    </label>
                    <input
                      type="number"
                      min="1"
                      className="w-full bg-secondary-900/70 border border-secondary-700 rounded-md py-2.5 px-3 text-white placeholder-secondary-500 focus:outline-none focus:ring-1 focus:ring-primary-500 focus:border-primary-500 disabled:opacity-50 disabled:cursor-not-allowed"
                      value={itemAmount}
                      onChange={(e) => setItemAmount(parseInt(e.target.value) || 1)}
                      disabled={false}
                    />
                  </div>

                  {/* Give Button */}
                  <button
                    onClick={handleGiveItem}
                    disabled={!itemName.trim() || itemAmount <= 0 || isLoading || isOffline}
                    className="w-full px-4 py-2.5 bg-primary-600 hover:bg-primary-700 text-white rounded-md transition-colors disabled:opacity-50 disabled:cursor-not-allowed flex items-center justify-center"
                  >
                    {isLoading ? (
                      <i className="fa-solid fa-spinner fa-spin mr-2"></i>
                    ) : (
                      <i className="fa-solid fa-gift mr-2"></i>
                    )}
                    {isOffline ? 'Cannot Give to Offline Player' : 'Give Item'}
                  </button>
                </div>
              </div>
            </div>
          )}

          {activeTab === 'money' && (
            // Money Tab
            <div className="space-y-6">
              {/* Current Money Display */}
              <div className="bg-secondary-800/50 rounded-lg p-4 border border-secondary-700">
                <h4 className="text-white font-medium mb-3 flex items-center">
                  <i className="fa-solid fa-wallet text-success-500 mr-2"></i>
                  Current Money
                </h4>
                <div className="grid grid-cols-3 gap-3">
                  <div className="bg-secondary-900/70 rounded-md p-3">
                    <div className="text-xs text-secondary-400 mb-1">Cash</div>
                    <div className="text-white font-medium">{formatCurrency(playerMoney.cash)}</div>
                  </div>
                  <div className="bg-secondary-900/70 rounded-md p-3">
                    <div className="text-xs text-secondary-400 mb-1">Bank</div>
                    <div className="text-white font-medium">{formatCurrency(playerMoney.bank)}</div>
                  </div>
                  <div className="bg-secondary-900/70 rounded-md p-3">
                    <div className="text-xs text-secondary-400 mb-1">Crypto</div>
                    <div className="text-white font-medium">{formatCurrency(playerMoney.crypto)}</div>
                  </div>
                </div>
              </div>

              {/* Money Management Section */}
              <div className="bg-secondary-800/50 rounded-lg p-4 border border-secondary-700">
                <h4 className="text-white font-medium mb-3 flex items-center">
                  <i className="fa-solid fa-money-bill-transfer text-success-500 mr-2"></i>
                  Money Management
                </h4>
                
                <div className="space-y-4">
                  {/* Action Type Selector */}
                  <div>
                    <label className="block text-secondary-400 text-sm font-medium mb-2">
                      Action Type
                    </label>
                    <div className="flex gap-2">
                      <button
                        className={`flex-1 px-4 py-2 rounded-md text-sm font-medium transition-colors ${
                          actionType === 'give' 
                            ? 'bg-success-600 text-white' 
                            : 'bg-secondary-700 hover:bg-secondary-600 text-white'
                        }`}
                        onClick={() => setActionType('give')}
                      >
                        <i className="fa-solid fa-plus mr-2"></i>
                        Give Money
                      </button>
                      <button
                        className={`flex-1 px-4 py-2 rounded-md text-sm font-medium transition-colors ${
                          actionType === 'set' 
                            ? 'bg-warning-600 text-white' 
                            : 'bg-secondary-700 hover:bg-secondary-600 text-white'
                        }`}
                        onClick={() => setActionType('set')}
                      >
                        <i className="fa-solid fa-equals mr-2"></i>
                        Set Money
                      </button>
                    </div>
                  </div>

                  {/* Money Type Selector */}
                  <div>
                    <label className="block text-secondary-400 text-sm font-medium mb-2">
                      Money Type
                    </label>
                    <div className="grid grid-cols-3 gap-2">
                      {moneyTypes.map((type) => (
                        <button
                          key={type.value}
                          onClick={() => setMoneyType(type.value as 'cash' | 'bank' | 'crypto')}
                          className={`px-3 py-2 rounded-md text-sm font-medium transition-colors ${
                            moneyType === type.value 
                              ? 'bg-primary-600 text-white' 
                              : 'bg-secondary-700 hover:bg-secondary-600 text-white'
                          }`}
                        >
                          <i className={`${type.icon} mr-1.5`}></i>
                          {type.label}
                        </button>
                      ))}
                    </div>
                  </div>

                  {/* Amount Input */}
                  <div>
                    <label className="block text-secondary-400 text-sm font-medium mb-2">
                      Amount
                    </label>
                    <input
                      type="number"
                      min="0"
                      step="1"
                      className="w-full bg-secondary-900/70 border border-secondary-700 rounded-md py-2.5 px-3 text-white placeholder-secondary-500 focus:outline-none focus:ring-1 focus:ring-primary-500 focus:border-primary-500 disabled:opacity-50 disabled:cursor-not-allowed"
                      placeholder={"Enter amount..."}
                      value={moneyAmount}
                      onChange={(e) => setMoneyAmount(e.target.value)}
                      disabled={false}
                    />
                  </div>

                  {/* Action Button */}
                  <button
                    onClick={handleMoneyAction}
                    disabled={!moneyAmount || parseFloat(moneyAmount) <= 0 || isLoading}
                    className={`w-full px-4 py-2.5 rounded-md transition-colors disabled:opacity-50 disabled:cursor-not-allowed flex items-center justify-center ${
                      actionType === 'give' 
                        ? 'bg-success-600 hover:bg-success-700 text-white' 
                        : 'bg-warning-600 hover:bg-warning-700 text-white'
                    }`}
                  >
                    {isLoading ? (
                      <i className="fa-solid fa-spinner fa-spin mr-2"></i>
                    ) : actionType === 'give' ? (
                      <i className="fa-solid fa-plus mr-2"></i>
                    ) : (
                      <i className="fa-solid fa-equals mr-2"></i>
                    )}
                    {actionType === 'give' ? 'Give Money' : 'Set Money'}
                  </button>
                </div>
              </div>
            </div>
          )}

          {activeTab === 'jobs' && (
            <div className="space-y-6">
              {(managementSettings.showJobManagement || managementSettings.showGangManagement) && (
                <div className="bg-secondary-800/50 rounded-lg p-4 border border-secondary-700">
                  <h4 className="text-white font-medium mb-3 flex items-center">
                    <i className="fa-solid fa-briefcase text-warning-500 mr-2"></i>
                    Current Job & Gang
                  </h4>
                  <div className={`grid gap-3 ${managementCardCount > 1 ? 'grid-cols-2' : 'grid-cols-1'}`}>
                    {managementSettings.showJobManagement && (
                      <div className="bg-secondary-900/70 rounded-md p-3">
                        <div className="text-xs text-secondary-400 mb-1">Job</div>
                        <div className="text-white font-medium capitalize">{currentPlayerJob.name}</div>
                        <div className="text-xs text-secondary-400">Grade: {currentPlayerJob.grade}</div>
                      </div>
                    )}
                    {managementSettings.showGangManagement && (
                      <div className="bg-secondary-900/70 rounded-md p-3">
                        <div className="text-xs text-secondary-400 mb-1">Gang</div>
                        <div className="text-white font-medium capitalize">{currentPlayerGang.name}</div>
                        <div className="text-xs text-secondary-400">Grade: {currentPlayerGang.grade}</div>
                      </div>
                    )}
                  </div>
                </div>
              )}

              {managementSettings.showGroupManagement && (
                <div className="bg-secondary-800/50 rounded-lg p-4 border border-secondary-700">
                  <h4 className="text-white font-medium mb-3 flex items-center">
                    <i className="fa-solid fa-users text-sky-400 mr-2"></i>
                    Group Management
                  </h4>

                  <div className="space-y-4">
                    <div>
                      <label className="block text-secondary-400 text-sm font-medium mb-2">
                        Current Groups
                      </label>
                      {currentPlayerGroups.length > 0 ? (
                        <div className="flex flex-wrap gap-2">
                          {currentPlayerGroups.map((group) => (
                            <button
                              key={group.name}
                              onClick={() => handleRemoveGroup(group.name)}
                              disabled={isLoading}
                              className="inline-flex items-center gap-2 rounded-md border border-secondary-600 bg-secondary-900/70 px-3 py-1.5 text-[12px] text-white hover:border-danger-500 hover:text-danger-400 transition-colors disabled:opacity-50"
                              title="Remove group"
                            >
                              <span>{group.label || group.name}</span>
                              {group.type ? (
                                <span className="rounded bg-secondary-800 px-1.5 py-0.5 text-[10px] uppercase tracking-wide text-secondary-400">
                                  {group.type}
                                </span>
                              ) : null}
                              <i className="fa-solid fa-xmark text-[10px]"></i>
                            </button>
                          ))}
                        </div>
                      ) : (
                        <div className="rounded-md border border-dashed border-secondary-700 bg-secondary-900/70 px-3 py-3 text-[13px] text-secondary-400">
                          No vRP groups assigned.
                        </div>
                      )}
                    </div>

                    <div>
                      <label className="block text-secondary-400 text-sm font-medium mb-2">
                        Select Group
                      </label>
                      <CustomSelect
                        options={[
                          { value: '', label: 'Select a group...', icon: 'fas fa-users' },
                          ...groups.map((group) => ({
                            value: group.name,
                            label: group.label || group.name,
                            icon: 'fas fa-users',
                            description: group.type ? `Type: ${group.type}` : `Group: ${group.name}`
                          }))
                        ]}
                        value={selectedGroup}
                        onChange={setSelectedGroup}
                        placeholder="Select a group..."
                        searchable={true}
                        disabled={false}
                        size="md"
                        variant="filled"
                        emptyMessage="No vRP groups discovered"
                      />
                    </div>

                    <button
                      onClick={handleAddGroup}
                      disabled={!selectedGroup || isLoading}
                      className="w-full px-4 py-2.5 bg-sky-500 hover:bg-sky-600 text-white rounded-md transition-colors disabled:opacity-50 disabled:cursor-not-allowed flex items-center justify-center"
                    >
                      {isLoading ? (
                        <i className="fa-solid fa-spinner fa-spin mr-2"></i>
                      ) : (
                        <i className="fa-solid fa-user-plus mr-2"></i>
                      )}
                      Add Group
                    </button>
                  </div>
                </div>
              )}

              {managementSettings.showJobManagement && (
                <div className="bg-secondary-800/50 rounded-lg p-4 border border-secondary-700">
                  <h4 className="text-white font-medium mb-3 flex items-center">
                    <i className="fa-solid fa-user-tie text-warning-500 mr-2"></i>
                    Job Management
                  </h4>

                  <div className="space-y-4">
                    <div>
                      <label className="block text-secondary-400 text-sm font-medium mb-2">
                        {managementSettings.useJobTextInput ? 'Job Name' : 'Select Job'}
                      </label>
                      {managementSettings.useJobTextInput ? (
                        <input
                          type="text"
                          className={inputFieldClass}
                          placeholder="Enter job name..."
                          value={selectedJob}
                          onChange={(e) => setSelectedJob(e.target.value)}
                          disabled={false}
                        />
                      ) : (
                        <CustomSelect
                          options={[
                            { value: '', label: 'Select a job...', icon: 'fas fa-briefcase' },
                            ...jobs.map((job) => ({
                              value: job.name,
                              label: job.label || job.name,
                              icon: 'fas fa-user-tie',
                              description: `Job: ${job.name}`
                            }))
                          ]}
                          value={selectedJob}
                          onChange={(value) => {
                            setSelectedJob(value);
                            setSelectedJobGrade(0);
                          }}
                          placeholder="Select a job..."
                          searchable={true}
                          disabled={false}
                          size="md"
                          variant="filled"
                        />
                      )}
                    </div>

                    {selectedJob.trim() && (
                      <div>
                        <label className="block text-secondary-400 text-sm font-medium mb-2">
                          {managementSettings.useJobTextInput ? 'Job Grade' : 'Select Grade'}
                        </label>
                        {managementSettings.useJobTextInput ? (
                          <input
                            type="number"
                            min="0"
                            className={inputFieldClass}
                            placeholder="Enter grade..."
                            value={selectedJobGrade}
                            onChange={(e) => setSelectedJobGrade(parseInt(e.target.value, 10) || 0)}
                            disabled={false}
                          />
                        ) : (
                          <CustomSelect
                            options={jobs.find((job) => job.name === selectedJob)?.grades.map((grade) => ({
                              value: String(grade.level),
                              label: grade.label || String(grade.name || grade.level),
                              icon: 'fas fa-star',
                              description: `Level ${grade.level}`
                            })) || []}
                            value={selectedJobGrade.toString()}
                            onChange={(value) => setSelectedJobGrade(parseInt(value, 10))}
                            placeholder="Select a grade..."
                            searchable={true}
                            disabled={false}
                            size="md"
                            variant="filled"
                          />
                        )}
                      </div>
                    )}

                    <button
                      onClick={handleSetJob}
                      disabled={!selectedJob.trim() || isLoading}
                      className="w-full px-4 py-2.5 bg-warning-600 hover:bg-warning-700 text-white rounded-md transition-colors disabled:opacity-50 disabled:cursor-not-allowed flex items-center justify-center"
                    >
                      {isLoading ? (
                        <i className="fa-solid fa-spinner fa-spin mr-2"></i>
                      ) : (
                        <i className="fa-solid fa-briefcase mr-2"></i>
                      )}
                      Set Job
                    </button>
                  </div>
                </div>
              )}

              {managementSettings.showGangManagement && (
                <div className="bg-secondary-800/50 rounded-lg p-4 border border-secondary-700">
                  <h4 className="text-white font-medium mb-3 flex items-center">
                    <i className="fa-solid fa-users text-danger-500 mr-2"></i>
                    Gang Management
                  </h4>

                  <div className="space-y-4">
                    <div>
                      <label className="block text-secondary-400 text-sm font-medium mb-2">
                        {managementSettings.useGangTextInput ? 'Gang Name' : 'Select Gang'}
                      </label>
                      {managementSettings.useGangTextInput ? (
                        <input
                          type="text"
                          className={inputFieldClass}
                          placeholder="Enter gang name..."
                          value={selectedGang}
                          onChange={(e) => setSelectedGang(e.target.value)}
                          disabled={false}
                        />
                      ) : (
                        <CustomSelect
                          options={[
                            { value: '', label: 'Select a gang...', icon: 'fas fa-users' },
                            ...gangs.map((gang) => ({
                              value: gang.name,
                              label: gang.label || gang.name,
                              icon: 'fas fa-users',
                              description: `Gang: ${gang.name}`
                            }))
                          ]}
                          value={selectedGang}
                          onChange={(value) => {
                            setSelectedGang(value);
                            setSelectedGangGrade(0);
                          }}
                          placeholder="Select a gang..."
                          searchable={true}
                          disabled={false}
                          size="md"
                          variant="filled"
                        />
                      )}
                    </div>

                    {selectedGang.trim() && (
                      <div>
                        <label className="block text-secondary-400 text-sm font-medium mb-2">
                          {managementSettings.useGangTextInput ? 'Gang Grade' : 'Select Grade'}
                        </label>
                        {managementSettings.useGangTextInput ? (
                          <input
                            type="number"
                            min="0"
                            className={inputFieldClass}
                            placeholder="Enter grade..."
                            value={selectedGangGrade}
                            onChange={(e) => setSelectedGangGrade(parseInt(e.target.value, 10) || 0)}
                            disabled={false}
                          />
                        ) : (
                          <CustomSelect
                            options={gangs.find((gang) => gang.name === selectedGang)?.grades.map((grade) => ({
                              value: String(grade.level),
                              label: grade.label || String(grade.name || grade.level),
                              icon: 'fas fa-crown',
                              description: `Level ${grade.level}`
                            })) || []}
                            value={selectedGangGrade.toString()}
                            onChange={(value) => setSelectedGangGrade(parseInt(value, 10))}
                            placeholder="Select a grade..."
                            searchable={true}
                            disabled={false}
                            size="md"
                            variant="filled"
                          />
                        )}
                      </div>
                    )}

                    <button
                      onClick={handleSetGang}
                      disabled={!selectedGang.trim() || isLoading}
                      className="w-full px-4 py-2.5 bg-danger-600 hover:bg-danger-700 text-white rounded-md transition-colors disabled:opacity-50 disabled:cursor-not-allowed flex items-center justify-center"
                    >
                      {isLoading ? (
                        <i className="fa-solid fa-spinner fa-spin mr-2"></i>
                      ) : (
                        <i className="fa-solid fa-users mr-2"></i>
                      )}
                      Set Gang
                    </button>
                  </div>
                </div>
              )}

              {!hasAnyManagementSection && (
                <div className="rounded-lg border border-dashed border-secondary-700 bg-secondary-800/50 px-4 py-6 text-center text-[13px] text-secondary-400">
                  No role management sections are enabled in config.
                </div>
              )}
            </div>
          )}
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
  );
};

export default PlayerManagementModal; 
