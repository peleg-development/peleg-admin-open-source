import React, { useState, useMemo } from 'react';
import CustomSelect, { SelectOption } from '../../components/ui/CustomSelect';
import { InventoryMeta } from '../../types/player';

type Player = any;

interface PlayerInventoryProps {
  selectedPlayer: Player;
  playerInventory: any[];
  inventoryMeta?: InventoryMeta;
  isInFiveM: boolean;
  onRefreshInventory: () => void;
}

const PlayerInventory: React.FC<PlayerInventoryProps> = ({
  selectedPlayer,
  playerInventory,
  inventoryMeta,
  isInFiveM,
  onRefreshInventory
}) => {
  const [isModalOpen, setIsModalOpen] = useState(false);
  const [activeItem, setActiveItem] = useState<any | null>(null);
  const [editAmount, setEditAmount] = useState<number>(1);
  const [searchTerm, setSearchTerm] = useState('');
  const [selectedType, setSelectedType] = useState<string>('all');
  const [brokenImages, setBrokenImages] = useState<Record<string, boolean>>({});
  const [showAddItemModal, setShowAddItemModal] = useState(false);
  const [newItemName, setNewItemName] = useState('');
  const [newItemAmount, setNewItemAmount] = useState<number>(1);
  const [isAddingItem, setIsAddingItem] = useState(false);

  const displayItems = isInFiveM && Array.isArray(playerInventory) ? playerInventory : [];

  // Get unique item types
  const itemTypes = useMemo(() => {
    const types = new Set<string>(['all']);
    displayItems.forEach(item => {
      if (item.type) types.add(item.type);
    });
    return Array.from(types);
  }, [displayItems]);

  // Filter items
  const filteredItems = useMemo(() => {
    return displayItems.filter((item: any) => {
      const matchesSearch = !searchTerm || 
        (item.name || '').toLowerCase().includes(searchTerm.toLowerCase());
      const matchesType = selectedType === 'all' || item.type === selectedType;
      return matchesSearch && matchesType;
    });
  }, [displayItems, searchTerm, selectedType]);

  // Calculate stats
  const totalItems = displayItems.reduce((sum: number, item: any) => sum + (Number(item.count) || 0), 0);
  const totalWeight = typeof inventoryMeta?.totalWeight === 'number'
    ? inventoryMeta.totalWeight
    : displayItems.reduce((sum: number, item: any) => (
      sum + (Number(item.stackWeight) || ((Number(item.weight) || 0) * (Number(item.count) || 0)))
    ), 0);
  const uniqueItems = displayItems.length;
  const maxWeight = typeof inventoryMeta?.maxWeight === 'number' ? inventoryMeta.maxWeight : undefined;

  const getItemKey = (item: any, idx: number) => String(item.id || item.name || idx);

  const openEditModal = (item: any) => {
    const itemName = item.name || item.item || item.id;
    const total = displayItems.reduce((sum: number, entry: any) =>
      (entry.name || entry.item || entry.id) === itemName ? sum + (Number(entry.count) || 0) : sum, 0);
    setActiveItem({ ...item, count: total });
    setEditAmount(total);
    setIsModalOpen(true);
  };

  const closeModal = () => {
    setIsModalOpen(false);
    setActiveItem(null);
  };

  const applyQuantity = async () => {
    if (!activeItem) return;
    try {
      await fetch('https://peleg-admin/updatePlayerItem', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify({
          playerId: selectedPlayer.id,
          item: activeItem.name || activeItem.item || activeItem.id,
          amount: Math.max(0, Math.floor(editAmount))
        })
      });
      onRefreshInventory();
    } catch (e) {
      console.error('Failed to update item', e);
    } finally {
      closeModal();
    }
  };

  const removeItem = async () => {
    if (!activeItem) return;
    try {
      await fetch('https://peleg-admin/removePlayerItem', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify({
          playerId: selectedPlayer.id,
          item: activeItem.name || activeItem.item || activeItem.id,
          amount: Math.max(1, Math.floor(editAmount))
        })
      });
      onRefreshInventory();
    } catch (e) {
      console.error('Failed to remove item', e);
    } finally {
      closeModal();
    }
  };

  const addItem = async () => {
    if (!newItemName.trim() || newItemAmount < 1) return;
    setIsAddingItem(true);
    try {
      await fetch('https://peleg-admin/giveItem', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify({
          playerId: selectedPlayer.id,
          itemName: newItemName.trim(),
          amount: Math.max(1, Math.floor(newItemAmount)),
          metadata: {}
        })
      });
      await onRefreshInventory();
      setShowAddItemModal(false);
      setNewItemName('');
      setNewItemAmount(1);
    } catch (e) {
      console.error('Failed to add item', e);
    } finally {
      setIsAddingItem(false);
    }
  };

  const getItemTypeIcon = (type: string) => {
    switch (type?.toLowerCase()) {
      case 'weapon': return 'fa-gun';
      case 'food': return 'fa-utensils';
      case 'drink': return 'fa-glass-water';
      case 'medical': return 'fa-medkit';
      case 'tool': return 'fa-wrench';
      case 'material': return 'fa-cube';
      case 'drug': return 'fa-pills';
      default: return 'fa-box';
    }
  };

  const getItemTypeColor = (type: string) => {
    switch (type?.toLowerCase()) {
      case 'weapon': return 'text-rose-400 bg-rose-500/10';
      case 'food': return 'text-amber-400 bg-amber-500/10';
      case 'drink': return 'text-blue-400 bg-blue-500/10';
      case 'medical': return 'text-emerald-400 bg-emerald-500/10';
      case 'tool': return 'text-orange-400 bg-orange-500/10';
      case 'material': return 'text-gray-400 bg-gray-500/10';
      case 'drug': return 'text-purple-400 bg-purple-500/10';
      default: return 'text-[#6b7280] bg-[#252a32]';
    }
  };

  const itemTypeOptions: SelectOption[] = useMemo(() => {
    return itemTypes.map((type) => ({
      value: type,
      label: type === 'all' ? 'All Types' : type.charAt(0).toUpperCase() + type.slice(1),
      icon: type === 'all' ? 'fas fa-layer-group' : `fas ${getItemTypeIcon(type)}`
    }));
  }, [itemTypes]);

  return (
    <div className="h-full overflow-y-auto custom-scrollbar pr-1 space-y-4">
      {/* Stats Cards */}
      <div className="grid grid-cols-3 gap-4">
        <div className="bg-[#1e2128] rounded border border-[#2f333d] p-4">
          <div className="flex items-center justify-between mb-2">
            <span className="text-[13px] text-[#6b7280]">Unique Items</span>
            <i className="fas fa-cubes text-[#6b7280]"></i>
          </div>
          <div className="text-2xl font-semibold text-white">{uniqueItems}</div>
        </div>

        <div className="bg-[#1e2128] rounded border border-[#2f333d] p-4">
          <div className="flex items-center justify-between mb-2">
            <span className="text-[13px] text-[#6b7280]">Total Items</span>
            <i className="fas fa-layer-group text-[#6b7280]"></i>
          </div>
          <div className="text-2xl font-semibold text-white">{totalItems}</div>
        </div>

        <div className="bg-[#1e2128] rounded border border-[#2f333d] p-4">
          <div className="flex items-center justify-between mb-2">
            <span className="text-[13px] text-[#6b7280]">Total Weight</span>
            <i className="fas fa-weight-hanging text-[#6b7280]"></i>
          </div>
          <div className="text-2xl font-semibold text-white">
            {maxWeight && maxWeight > 0 ? `${totalWeight.toFixed(1)} / ${maxWeight.toFixed(1)}kg` : `${totalWeight.toFixed(1)}kg`}
          </div>
        </div>
      </div>

      {/* Filters Bar */}
      <div className="flex flex-wrap items-center gap-3">
        {/* Search */}
        <div className="relative flex-1 min-w-[200px] max-w-sm">
          <input
            type="text"
            placeholder="Search items..."
            value={searchTerm}
            onChange={(e) => setSearchTerm(e.target.value)}
            className="w-full px-3 py-2 pl-9 bg-[#252a32] border border-[#2f333d] rounded text-white text-[13px] placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049]"
          />
          <i className="fas fa-search absolute left-3 top-1/2 transform -translate-y-1/2 text-[#6b7280] text-sm"></i>
        </div>

        {/* Type Filter */}
        <CustomSelect
          options={itemTypeOptions}
          value={selectedType}
          onChange={setSelectedType}
          size="sm"
          className="w-40"
        />

        {/* Add Item Button */}
        <button
          onClick={() => setShowAddItemModal(true)}
          className="px-4 py-2 rounded bg-white hover:bg-gray-200 text-black transition-all text-[13px] font-medium flex items-center gap-2"
        >
          <i className="fas fa-plus"></i>
          Add Item
        </button>

        {/* Stats */}
        <div className="ml-auto text-[13px] text-[#6b7280]">
          Showing <span className="text-white">{filteredItems.length}</span> of <span className="text-white">{displayItems.length}</span> items
        </div>
      </div>

      {/* Inventory Grid */}
      <div className="bg-[#1e2128] rounded border border-[#2f333d] p-4">
        {/* Header */}
        <div className="flex items-center justify-between mb-4">
          <h3 className="text-[14px] text-[#6b7280] flex items-center gap-2">
            <i className="fas fa-box"></i>
            Inventory Items
          </h3>
          <button
            onClick={onRefreshInventory}
            className="w-8 h-8 rounded flex items-center justify-center bg-[#252a32] hover:bg-[#2f333d] text-[#9ca3af] hover:text-white transition-colors border border-[#2f333d]"
            title="Refresh"
          >
            <i className="fas fa-sync-alt text-xs"></i>
          </button>
        </div>
        {filteredItems.length > 0 ? (
          <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-4 xl:grid-cols-5 gap-3">
            {filteredItems.map((item: any, idx: number) => {
              const key = getItemKey(item, idx);
              return (
                <button
                  key={key}
                  onClick={() => openEditModal(item)}
                  className="bg-[#252a32] rounded border border-[#2f333d] hover:bg-[#2a2e36] transition-all text-left group p-3"
                >
                  <div className="flex items-start justify-between mb-2">
                    {item.image && !brokenImages[key] ? (
                      <img
                        src={item.image}
                        alt={item.name || 'item image'}
                        className="w-10 h-10 rounded object-cover border border-[#2f333d] bg-[#1e2128]"
                        onError={() => setBrokenImages((prev) => ({ ...prev, [key]: true }))}
                      />
                    ) : (
                      <div className={`w-10 h-10 rounded flex items-center justify-center ${getItemTypeColor(item.type)}`}>
                        <i className={`fas ${getItemTypeIcon(item.type)}`}></i>
                      </div>
                    )}
                    <span className="text-[12px] text-[#6b7280] bg-[#1e2128] px-2 py-1 rounded">
                      {item.count}x
                    </span>
                  </div>

                  <h3 className="text-white font-medium text-[13px] truncate mb-1" title={item.name}>
                    {item.name}
                  </h3>

                  <div className="flex items-center justify-between text-[12px] text-[#6b7280]">
                    <span className="capitalize">{item.type || 'item'}</span>
                    <span>{item.weight ?? 0}kg</span>
                  </div>
                </button>
              );
            })}
          </div>
        ) : (
          <div className="flex flex-col items-center justify-center py-16 text-center">
            <div className="w-16 h-16 rounded-full bg-[#252a32] flex items-center justify-center mb-4">
              <i className="fas fa-box-open text-[#6b7280] text-2xl"></i>
            </div>
            <h3 className="text-white font-medium mb-1">No Items Found</h3>
            <p className="text-[#6b7280] text-[13px]">
              {searchTerm ? 'Try adjusting your search filters' : 'Inventory is empty'}
            </p>
          </div>
        )}
      </div>

      {/* Edit Item Modal */}
      {isModalOpen && activeItem && (
        <div className="fixed inset-0 bg-black/70 flex items-center justify-center z-50 p-4">
          <div 
            className="bg-[#1e2128] rounded border border-[#2f333d] w-full max-w-sm overflow-hidden"
            onClick={e => e.stopPropagation()}
          >
            {/* Header */}
            <div className="flex items-center justify-between px-4 py-3 border-b border-[#2f333d] bg-[#252a32]">
              <div className="flex items-center gap-3">
                {activeItem.image && !brokenImages[String(activeItem.id || activeItem.name || 'active')] ? (
                  <img
                    src={activeItem.image}
                    alt={activeItem.name || 'item image'}
                    className="w-8 h-8 rounded object-cover border border-[#2f333d] bg-[#1e2128]"
                    onError={() =>
                      setBrokenImages((prev) => ({
                        ...prev,
                        [String(activeItem.id || activeItem.name || 'active')]: true
                      }))
                    }
                  />
                ) : (
                  <div className={`w-8 h-8 rounded flex items-center justify-center ${getItemTypeColor(activeItem.type)}`}>
                    <i className={`fas ${getItemTypeIcon(activeItem.type)}`}></i>
                  </div>
                )}
                <div>
                  <h3 className="text-white font-medium text-[14px]">Edit Item</h3>
                  <p className="text-[12px] text-[#6b7280]">{activeItem.name}</p>
                </div>
              </div>
              <button 
                onClick={closeModal} 
                className="w-7 h-7 rounded flex items-center justify-center text-[#6b7280] hover:text-white hover:bg-[#2a2e36] transition-colors"
              >
                <i className="fa-solid fa-xmark text-xs"></i>
              </button>
            </div>

            {/* Content */}
            <div className="p-4 space-y-4">
              <div className="bg-[#252a32] rounded p-3 border border-[#2f333d]">
                <div className="flex items-center justify-between text-[13px] mb-1">
                  <span className="text-[#6b7280]">Total across slots</span>
                  <span className="text-white font-medium">{activeItem.count}</span>
                </div>
                <div className="flex items-center justify-between text-[13px]">
                  <span className="text-[#6b7280]">Weight</span>
                  <span className="text-white">{activeItem.weight ?? 0}kg each</span>
                </div>
              </div>

              <div>
                <label className="block text-[13px] text-[#9ca3af] mb-2">New Quantity</label>
                <input
                  type="number"
                  min={0}
                  value={editAmount}
                  onChange={(e) => setEditAmount(parseInt(e.target.value || '0', 10))}
                  className="w-full px-3 py-2 bg-[#252a32] border border-[#2f333d] rounded text-white text-[14px] font-medium focus:outline-none focus:border-[#3a4049]"
                />
              </div>
            </div>

            {/* Footer */}
            <div className="flex items-center justify-end gap-2 px-4 py-3 border-t border-[#2f333d] bg-[#252a32]">
              <button 
                onClick={closeModal} 
                className="px-3 py-1.5 text-[13px] rounded text-[#9ca3af] hover:text-white hover:bg-[#2a2e36] transition-colors"
              >
                Cancel
              </button>
              <button 
                onClick={removeItem} 
                className="px-3 py-1.5 text-[13px] rounded bg-rose-500 hover:bg-rose-400 text-white transition-colors"
              >
                Remove
              </button>
              <button 
                onClick={applyQuantity} 
                className="px-3 py-1.5 text-[13px] rounded bg-white hover:bg-gray-200 text-black transition-colors font-medium"
              >
                Apply
              </button>
            </div>
          </div>
        </div>
      )}

      {showAddItemModal && (
        <div className="fixed inset-0 bg-black/70 flex items-center justify-center z-50 p-4">
          <div
            className="bg-[#1e2128] rounded border border-[#2f333d] w-full max-w-sm overflow-hidden"
            onClick={(e) => e.stopPropagation()}
          >
            <div className="flex items-center justify-between px-4 py-3 border-b border-[#2f333d] bg-[#252a32]">
              <div>
                <h3 className="text-white font-medium text-[14px]">Add Item</h3>
                <p className="text-[12px] text-[#6b7280]">Give an item to {selectedPlayer?.name}</p>
              </div>
              <button
                onClick={() => setShowAddItemModal(false)}
                className="w-7 h-7 rounded flex items-center justify-center text-[#6b7280] hover:text-white hover:bg-[#2a2e36] transition-colors"
              >
                <i className="fa-solid fa-xmark text-xs"></i>
              </button>
            </div>

            <div className="p-4 space-y-4">
              <div>
                <label className="block text-[13px] text-[#9ca3af] mb-2">Item Name</label>
                <input
                  type="text"
                  value={newItemName}
                  onChange={(e) => setNewItemName(e.target.value)}
                  placeholder="e.g., water, lockpick, bandage"
                  className="w-full px-3 py-2 bg-[#252a32] border border-[#2f333d] rounded text-white text-[13px] placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049]"
                />
              </div>
              <div>
                <label className="block text-[13px] text-[#9ca3af] mb-2">Amount</label>
                <input
                  type="number"
                  min={1}
                  value={newItemAmount}
                  onChange={(e) => setNewItemAmount(parseInt(e.target.value || '1', 10))}
                  className="w-full px-3 py-2 bg-[#252a32] border border-[#2f333d] rounded text-white text-[13px] placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049]"
                />
              </div>
            </div>

            <div className="flex items-center justify-end gap-2 px-4 py-3 border-t border-[#2f333d] bg-[#252a32]">
              <button
                onClick={() => setShowAddItemModal(false)}
                className="px-3 py-1.5 text-[13px] rounded text-[#9ca3af] hover:text-white hover:bg-[#2a2e36] transition-colors"
              >
                Cancel
              </button>
              <button
                onClick={addItem}
                disabled={isAddingItem || !newItemName.trim() || newItemAmount < 1}
                className="px-3 py-1.5 text-[13px] rounded bg-white hover:bg-gray-200 text-black transition-colors font-medium disabled:opacity-50 disabled:cursor-not-allowed"
              >
                {isAddingItem ? 'Adding...' : 'Add Item'}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};

export default PlayerInventory;
