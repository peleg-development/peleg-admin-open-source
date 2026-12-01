import React from 'react';
import CustomSelect from '../../components/ui/CustomSelect';

type Player = any;

interface PlayerManageProps {
  selectedPlayer: Player;
  manageActiveTab: 'items' | 'money' | 'jobs';
  onTabChange: (tab: 'items' | 'money' | 'jobs') => void;
  itemName: string;
  setItemName: (name: string) => void;
  itemAmount: number;
  setItemAmount: (amount: number) => void;
  onGiveItem: () => void;
  playerMoney: { cash: number; bank: number; crypto: number };
  moneyActionType: 'give' | 'set';
  setMoneyActionType: (type: 'give' | 'set') => void;
  moneyType: 'cash' | 'bank' | 'crypto';
  setMoneyType: (type: 'cash' | 'bank' | 'crypto') => void;
  moneyAmount: string;
  setMoneyAmount: (amount: string) => void;
  onMoneyAction: () => void;
  jobs: any[];
  groups: any[];
  selectedJob: string;
  setSelectedJob: (job: string) => void;
  selectedJobGrade: number;
  setSelectedJobGrade: (grade: number) => void;
  onSetJob: () => void;
  gangs: any[];
  selectedGang: string;
  setSelectedGang: (gang: string) => void;
  selectedGangGrade: number;
  setSelectedGangGrade: (grade: number) => void;
  onSetGang: () => void;
  selectedGroup: string;
  setSelectedGroup: (group: string) => void;
  onAddGroup: () => void;
  onRemoveGroup: (groupName: string) => void;
  currentPlayerJob: { name: string; grade: number };
  currentPlayerGang: { name: string; grade: number };
  currentPlayerGroups: Array<{ name: string; label?: string; type?: string; grade?: number }>;
  showJobManagement: boolean;
  showGangManagement: boolean;
  showGroupManagement: boolean;
  useJobTextInput: boolean;
  useGangTextInput: boolean;
  managementTabLabel: string;
  managementTabIcon: string;
}

const PlayerManage: React.FC<PlayerManageProps> = ({
  selectedPlayer,
  manageActiveTab,
  onTabChange,
  itemName,
  setItemName,
  itemAmount,
  setItemAmount,
  onGiveItem,
  playerMoney,
  moneyActionType,
  setMoneyActionType,
  moneyType,
  setMoneyType,
  moneyAmount,
  setMoneyAmount,
  onMoneyAction,
  jobs,
  groups,
  selectedJob,
  setSelectedJob,
  selectedJobGrade,
  setSelectedJobGrade,
  onSetJob,
  gangs,
  selectedGang,
  setSelectedGang,
  selectedGangGrade,
  setSelectedGangGrade,
  onSetGang,
  selectedGroup,
  setSelectedGroup,
  onAddGroup,
  onRemoveGroup,
  currentPlayerJob,
  currentPlayerGang,
  currentPlayerGroups,
  showJobManagement,
  showGangManagement,
  showGroupManagement,
  useJobTextInput,
  useGangTextInput,
  managementTabLabel,
  managementTabIcon
}) => {
  const formatCurrency = (amount: number | undefined): string => {
    if (amount === undefined || amount === null) {
      return '$0';
    }
    return new Intl.NumberFormat('en-US', {
      style: 'currency',
      currency: 'USD',
      minimumFractionDigits: 0,
      maximumFractionDigits: 0,
    }).format(amount);
  };

  const managementCardCount = [showJobManagement, showGangManagement].filter(Boolean).length;
  const currentGroups = Array.isArray(currentPlayerGroups) ? currentPlayerGroups : [];
  const hasAnyManagementSection = showJobManagement || showGangManagement || showGroupManagement;
  const inputFieldClass = 'w-full bg-[#252a32] border border-[#2f333d] rounded py-2.5 px-3 text-white placeholder-secondary-500 focus:outline-none focus:border-[#3a4049]';

  return (
    <div className="h-full overflow-y-auto custom-scrollbar pr-1 space-y-6">
      <div className="bg-[#1e2128] rounded p-6 border border-[#2f333d]">
        <h2 className="text-xl font-semibold text-white mb-4">Player Management</h2>

        <div className="mb-6">
          <div className="bg-[#1e2128] rounded p-1 flex border border-[#2f333d]">
            <button
              className={`flex-1 px-4 py-2 rounded text-sm font-medium transition-colors ${
                manageActiveTab === 'items'
                  ? 'bg-white text-black'
                  : 'text-[#9ca3af] hover:text-white'
              }`}
              onClick={() => onTabChange('items')}
            >
              <i className="fa-solid fa-box mr-2"></i>
              Items
            </button>
            <button
              className={`flex-1 px-4 py-2 rounded text-sm font-medium transition-colors ${
                manageActiveTab === 'money'
                  ? 'bg-emerald-500 text-white'
                  : 'text-[#9ca3af] hover:text-white'
              }`}
              onClick={() => onTabChange('money')}
            >
              <i className="fa-solid fa-money-bill-wave mr-2"></i>
              Money
            </button>
            <button
              className={`flex-1 px-4 py-2 rounded text-sm font-medium transition-colors ${
                manageActiveTab === 'jobs'
                  ? 'bg-amber-500 text-white'
                  : 'text-[#9ca3af] hover:text-white'
              }`}
              onClick={() => onTabChange('jobs')}
            >
              <i className={`${managementTabIcon} mr-2`}></i>
              {managementTabLabel}
            </button>
          </div>
        </div>

        {manageActiveTab === 'items' && (
          <div className="space-y-6">
            <div className="bg-[#1e2128] rounded p-4 border border-[#2f333d]">
              <h4 className="text-white font-medium mb-3 flex items-center">
                <i className="fa-solid fa-money-bill-wave text-emerald-400 mr-2"></i>
                Current Money
              </h4>
              <div className="grid grid-cols-3 gap-3">
                <div className="bg-[#252a32] rounded p-3">
                  <div className="text-xs text-[#9ca3af] mb-1">Cash</div>
                  <div className="text-white font-medium">{formatCurrency(playerMoney.cash)}</div>
                </div>
                <div className="bg-[#252a32] rounded p-3">
                  <div className="text-xs text-[#9ca3af] mb-1">Bank</div>
                  <div className="text-white font-medium">{formatCurrency(playerMoney.bank)}</div>
                </div>
                <div className="bg-[#252a32] rounded p-3">
                  <div className="text-xs text-[#9ca3af] mb-1">Crypto</div>
                  <div className="text-white font-medium">{formatCurrency(playerMoney.crypto)}</div>
                </div>
              </div>
            </div>

            <div className="bg-[#1e2128] rounded p-4 border border-[#2f333d]">
              <h4 className="text-white font-medium mb-3 flex items-center">
                <i className="fa-solid fa-gift text-white mr-2"></i>
                Give Item
              </h4>

              <div className="space-y-4">
                <div>
                  <label className="block text-[#9ca3af] text-sm font-medium mb-2">
                    Item Name
                  </label>
                  <input
                    type="text"
                    className="w-full bg-[#252a32] border border-[#2f333d] rounded py-2.5 px-3 text-white placeholder-secondary-500 focus:outline-none focus:border-[#3a4049]"
                    placeholder="Enter item name..."
                    value={itemName}
                    onChange={(e) => setItemName(e.target.value)}
                  />
                </div>

                <div>
                  <label className="block text-[#9ca3af] text-sm font-medium mb-2">
                    Amount
                  </label>
                  <input
                    type="number"
                    min="1"
                    className="w-full bg-[#252a32] border border-[#2f333d] rounded py-2.5 px-3 text-white placeholder-secondary-500 focus:outline-none focus:border-[#3a4049]"
                    value={itemAmount}
                    onChange={(e) => setItemAmount(parseInt(e.target.value, 10) || 1)}
                  />
                </div>

                <button
                  onClick={onGiveItem}
                  disabled={!itemName.trim() || itemAmount <= 0 || !selectedPlayer?.isOnline}
                  className="w-full px-4 py-2.5 bg-white hover:bg-gray-200 text-black rounded transition-colors disabled:opacity-50 disabled:cursor-not-allowed flex items-center justify-center"
                >
                  <i className="fa-solid fa-gift mr-2"></i>
                  {!selectedPlayer?.isOnline ? 'Cannot Give to Offline Player' : 'Give Item'}
                </button>
              </div>
            </div>
          </div>
        )}

        {manageActiveTab === 'money' && (
          <div className="space-y-6">
            <div className="bg-[#1e2128] rounded p-4 border border-[#2f333d]">
              <h4 className="text-white font-medium mb-3 flex items-center">
                <i className="fa-solid fa-wallet text-emerald-400 mr-2"></i>
                Current Money
              </h4>
              <div className="grid grid-cols-3 gap-3">
                <div className="bg-[#252a32] rounded p-3">
                  <div className="text-xs text-[#9ca3af] mb-1">Cash</div>
                  <div className="text-white font-medium">{formatCurrency(playerMoney.cash)}</div>
                </div>
                <div className="bg-[#252a32] rounded p-3">
                  <div className="text-xs text-[#9ca3af] mb-1">Bank</div>
                  <div className="text-white font-medium">{formatCurrency(playerMoney.bank)}</div>
                </div>
                <div className="bg-[#252a32] rounded p-3">
                  <div className="text-xs text-[#9ca3af] mb-1">Crypto</div>
                  <div className="text-white font-medium">{formatCurrency(playerMoney.crypto)}</div>
                </div>
              </div>
            </div>

            <div className="bg-[#1e2128] rounded p-4 border border-[#2f333d]">
              <h4 className="text-white font-medium mb-3 flex items-center">
                <i className="fa-solid fa-money-bill-transfer text-emerald-400 mr-2"></i>
                Money Management
              </h4>

              <div className="space-y-4">
                <div>
                  <label className="block text-[#9ca3af] text-sm font-medium mb-2">
                    Action Type
                  </label>
                  <div className="flex gap-2">
                    <button
                      className={`flex-1 px-4 py-2 rounded text-sm font-medium transition-colors ${
                        moneyActionType === 'give'
                          ? 'bg-emerald-500 text-white'
                          : 'bg-[#2f333d] hover:bg-[#3a4049] text-white'
                      }`}
                      onClick={() => setMoneyActionType('give')}
                    >
                      <i className="fa-solid fa-plus mr-2"></i>
                      Give Money
                    </button>
                    <button
                      className={`flex-1 px-4 py-2 rounded text-sm font-medium transition-colors ${
                        moneyActionType === 'set'
                          ? 'bg-amber-500 text-white'
                          : 'bg-[#2f333d] hover:bg-[#3a4049] text-white'
                      }`}
                      onClick={() => setMoneyActionType('set')}
                    >
                      <i className="fa-solid fa-equals mr-2"></i>
                      Set Money
                    </button>
                  </div>
                </div>

                <div>
                  <label className="block text-[#9ca3af] text-sm font-medium mb-2">
                    Money Type
                  </label>
                  <div className="grid grid-cols-3 gap-2">
                    <button
                      onClick={() => setMoneyType('cash')}
                      className={`px-3 py-2 rounded text-sm font-medium transition-colors ${
                        moneyType === 'cash'
                          ? 'bg-white text-black'
                          : 'bg-[#2f333d] hover:bg-[#3a4049] text-white'
                      }`}
                    >
                      <i className="fa-solid fa-money-bill-wave mr-1.5"></i>
                      Cash
                    </button>
                    <button
                      onClick={() => setMoneyType('bank')}
                      className={`px-3 py-2 rounded text-sm font-medium transition-colors ${
                        moneyType === 'bank'
                          ? 'bg-white text-black'
                          : 'bg-[#2f333d] hover:bg-[#3a4049] text-white'
                      }`}
                    >
                      <i className="fa-solid fa-university mr-1.5"></i>
                      Bank
                    </button>
                    <button
                      onClick={() => setMoneyType('crypto')}
                      className={`px-3 py-2 rounded text-sm font-medium transition-colors ${
                        moneyType === 'crypto'
                          ? 'bg-white text-black'
                          : 'bg-[#2f333d] hover:bg-[#3a4049] text-white'
                      }`}
                    >
                      <i className="fa-solid fab fa-btc mr-1.5"></i>
                      Crypto
                    </button>
                  </div>
                </div>

                <div>
                  <label className="block text-[#9ca3af] text-sm font-medium mb-2">
                    Amount
                  </label>
                  <input
                    type="number"
                    min="0"
                    step="1"
                    className="w-full bg-[#252a32] border border-[#2f333d] rounded py-2.5 px-3 text-white placeholder-secondary-500 focus:outline-none focus:border-[#3a4049]"
                    placeholder="Enter amount..."
                    value={moneyAmount}
                    onChange={(e) => setMoneyAmount(e.target.value)}
                  />
                </div>

                <button
                  onClick={onMoneyAction}
                  disabled={!moneyAmount || parseFloat(moneyAmount) <= 0}
                  className={`w-full px-4 py-2.5 rounded transition-colors disabled:opacity-50 disabled:cursor-not-allowed flex items-center justify-center ${
                    moneyActionType === 'give'
                      ? 'bg-emerald-500 hover:bg-emerald-600 text-white'
                      : 'bg-amber-500 hover:bg-amber-600 text-white'
                  }`}
                >
                  <i className={`fa-solid ${moneyActionType === 'give' ? 'fa-plus' : 'fa-equals'} mr-2`}></i>
                  {moneyActionType === 'give' ? 'Give Money' : 'Set Money'}
                </button>
              </div>
            </div>
          </div>
        )}

        {manageActiveTab === 'jobs' && (
          <div className="space-y-6">
            {(showJobManagement || showGangManagement) && (
              <div className="bg-[#1e2128] rounded p-4 border border-[#2f333d]">
                <h4 className="text-white font-medium mb-3 flex items-center">
                  <i className="fa-solid fa-briefcase text-amber-400 mr-2"></i>
                  Current Job & Gang
                </h4>
                <div className={`grid gap-3 ${managementCardCount > 1 ? 'grid-cols-2' : 'grid-cols-1'}`}>
                  {showJobManagement && (
                    <div className="bg-[#252a32] rounded p-3">
                      <div className="text-xs text-[#9ca3af] mb-1">Job</div>
                      <div className="text-white font-medium capitalize">{currentPlayerJob.name}</div>
                      <div className="text-xs text-[#9ca3af]">Grade: {currentPlayerJob.grade}</div>
                    </div>
                  )}
                  {showGangManagement && (
                    <div className="bg-[#252a32] rounded p-3">
                      <div className="text-xs text-[#9ca3af] mb-1">Gang</div>
                      <div className="text-white font-medium capitalize">{currentPlayerGang.name}</div>
                      <div className="text-xs text-[#9ca3af]">Grade: {currentPlayerGang.grade}</div>
                    </div>
                  )}
                </div>
              </div>
            )}

            {showGroupManagement && (
              <div className="bg-[#1e2128] rounded p-4 border border-[#2f333d]">
                <h4 className="text-white font-medium mb-3 flex items-center">
                  <i className="fa-solid fa-users text-sky-400 mr-2"></i>
                  Group Management
                </h4>

                <div className="space-y-4">
                  <div>
                    <label className="block text-[#9ca3af] text-sm font-medium mb-2">
                      Current Groups
                    </label>
                    {currentGroups.length > 0 ? (
                      <div className="flex flex-wrap gap-2">
                        {currentGroups.map((group) => (
                          <button
                            key={group.name}
                            onClick={() => onRemoveGroup(group.name)}
                            className="inline-flex items-center gap-2 rounded border border-[#3a4049] bg-[#252a32] px-3 py-1.5 text-[12px] text-white hover:border-rose-500 hover:text-rose-300 transition-colors"
                            title="Remove group"
                          >
                            <span>{group.label || group.name}</span>
                            {group.type ? (
                              <span className="rounded bg-[#1e2128] px-1.5 py-0.5 text-[10px] uppercase tracking-wide text-[#9ca3af]">
                                {group.type}
                              </span>
                            ) : null}
                            <i className="fa-solid fa-xmark text-[10px]"></i>
                          </button>
                        ))}
                      </div>
                    ) : (
                      <div className="rounded border border-dashed border-[#2f333d] bg-[#252a32] px-3 py-3 text-[13px] text-[#9ca3af]">
                        No vRP groups assigned.
                      </div>
                    )}
                  </div>

                  <div>
                    <label className="block text-[#9ca3af] text-sm font-medium mb-2">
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
                    onClick={onAddGroup}
                    disabled={!selectedGroup}
                    className="w-full px-4 py-2.5 bg-sky-500 hover:bg-sky-600 text-white rounded transition-colors disabled:opacity-50 disabled:cursor-not-allowed flex items-center justify-center"
                  >
                    <i className="fa-solid fa-user-plus mr-2"></i>
                    Add Group
                  </button>
                </div>
              </div>
            )}

            {showJobManagement && (
              <div className="bg-[#1e2128] rounded p-4 border border-[#2f333d]">
                <h4 className="text-white font-medium mb-3 flex items-center">
                  <i className="fa-solid fa-user-tie text-amber-400 mr-2"></i>
                  Job Management
                </h4>

                <div className="space-y-4">
                  <div>
                    <label className="block text-[#9ca3af] text-sm font-medium mb-2">
                      {useJobTextInput ? 'Job Name' : 'Select Job'}
                    </label>
                    {useJobTextInput ? (
                      <input
                        type="text"
                        className={inputFieldClass}
                        placeholder="Enter job name..."
                        value={selectedJob}
                        onChange={(e) => setSelectedJob(e.target.value)}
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
                      <label className="block text-[#9ca3af] text-sm font-medium mb-2">
                        {useJobTextInput ? 'Job Grade' : 'Select Grade'}
                      </label>
                      {useJobTextInput ? (
                        <input
                          type="number"
                          min="0"
                          className={inputFieldClass}
                          placeholder="Enter grade..."
                          value={selectedJobGrade}
                          onChange={(e) => setSelectedJobGrade(parseInt(e.target.value, 10) || 0)}
                        />
                      ) : (
                        <CustomSelect
                          options={jobs.find((job) => job.name === selectedJob)?.grades.map((grade: any) => ({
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
                    onClick={onSetJob}
                    disabled={!selectedJob.trim()}
                    className="w-full px-4 py-2.5 bg-amber-500 hover:bg-amber-600 text-white rounded transition-colors disabled:opacity-50 disabled:cursor-not-allowed flex items-center justify-center"
                  >
                    <i className="fa-solid fa-briefcase mr-2"></i>
                    Set Job
                  </button>
                </div>
              </div>
            )}

            {showGangManagement && (
              <div className="bg-[#1e2128] rounded p-4 border border-[#2f333d]">
                <h4 className="text-white font-medium mb-3 flex items-center">
                  <i className="fa-solid fa-users text-rose-400 mr-2"></i>
                  Gang Management
                </h4>

                <div className="space-y-4">
                  <div>
                    <label className="block text-[#9ca3af] text-sm font-medium mb-2">
                      {useGangTextInput ? 'Gang Name' : 'Select Gang'}
                    </label>
                    {useGangTextInput ? (
                      <input
                        type="text"
                        className={inputFieldClass}
                        placeholder="Enter gang name..."
                        value={selectedGang}
                        onChange={(e) => setSelectedGang(e.target.value)}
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
                      <label className="block text-[#9ca3af] text-sm font-medium mb-2">
                        {useGangTextInput ? 'Gang Grade' : 'Select Grade'}
                      </label>
                      {useGangTextInput ? (
                        <input
                          type="number"
                          min="0"
                          className={inputFieldClass}
                          placeholder="Enter grade..."
                          value={selectedGangGrade}
                          onChange={(e) => setSelectedGangGrade(parseInt(e.target.value, 10) || 0)}
                        />
                      ) : (
                        <CustomSelect
                          options={gangs.find((gang) => gang.name === selectedGang)?.grades.map((grade: any) => ({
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
                    onClick={onSetGang}
                    disabled={!selectedGang.trim()}
                    className="w-full px-4 py-2.5 bg-rose-500 hover:bg-rose-600 text-white rounded transition-colors disabled:opacity-50 disabled:cursor-not-allowed flex items-center justify-center"
                  >
                    <i className="fa-solid fa-users mr-2"></i>
                    Set Gang
                  </button>
                </div>
              </div>
            )}

            {!hasAnyManagementSection && (
              <div className="rounded border border-dashed border-[#2f333d] bg-[#1e2128] px-4 py-6 text-center text-[13px] text-[#9ca3af]">
                No role management sections are enabled in config.
              </div>
            )}
          </div>
        )}
      </div>
    </div>
  );
};

export default PlayerManage;
