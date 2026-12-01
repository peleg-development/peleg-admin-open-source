import React, { useState, useMemo } from 'react';
import CustomSelect, { SelectOption } from '../../components/ui/CustomSelect';
import { getPlayerTargetPayload } from '../../utils/playerTarget';

interface PlayerVehiclesProps {
  selectedPlayer: any;
  playerVehicles: any[];
  onRefreshVehicles: () => void;
}

const PlayerVehicles: React.FC<PlayerVehiclesProps> = ({ selectedPlayer, playerVehicles, onRefreshVehicles }) => {
  const [showAddVehicleModal, setShowAddVehicleModal] = useState(false);
  const [showDeleteModal, setShowDeleteModal] = useState(false);
  const [vehicleToDelete, setVehicleToDelete] = useState<any>(null);
  const [deletedVehiclePlates, setDeletedVehiclePlates] = useState<Set<string>>(new Set());
  const [searchTerm, setSearchTerm] = useState('');
  const [filterState, setFilterState] = useState<string>('all');
  const [newVehicle, setNewVehicle] = useState({
    model: '',
    plate: '',
    garage: 'Legion Square'
  });
  const stateOptions: SelectOption[] = [
    { value: 'all', label: 'All States', icon: 'fas fa-list' },
    { value: 'out', label: 'Out', icon: 'fas fa-road' },
    { value: 'garage', label: 'In Garage', icon: 'fas fa-warehouse' },
  ];

  const displayedVehicles = useMemo(() => {
    let vehicles = playerVehicles.filter(vehicle => !deletedVehiclePlates.has(vehicle.plate));
    
    if (searchTerm) {
      vehicles = vehicles.filter(v => 
        (v.name || '').toLowerCase().includes(searchTerm.toLowerCase()) ||
        (v.plate || '').toLowerCase().includes(searchTerm.toLowerCase())
      );
    }
    
    if (filterState !== 'all') {
      vehicles = vehicles.filter(v => v.state === filterState);
    }
    
    return vehicles;
  }, [playerVehicles, deletedVehiclePlates, searchTerm, filterState]);

  // Stats
  const totalVehicles = playerVehicles.length;
  const outVehicles = playerVehicles.filter(v => v.state === 'out').length;
  const garageVehicles = playerVehicles.filter(v => v.state !== 'out').length;

  const handleAddVehicle = async () => {
    if (!newVehicle.model.trim()) return;
    const target = getPlayerTargetPayload(selectedPlayer);
    
    try {
      const response = await fetch('https://peleg-admin/addPlayerVehicle', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify({
          playerId: target.playerId,
          isOffline: target.isOffline,
          identifier: target.identifier,
          model: newVehicle.model,
          plate: newVehicle.plate,
          garage: newVehicle.garage
        })
      });
      
      const data = await response.json();
      
      if (data.status === 'ok') {
        onRefreshVehicles();
        setNewVehicle({ model: '', plate: '', garage: 'Legion Square' });
        setShowAddVehicleModal(false);
        window.postMessage({ 
          action: 'showNotification', 
          type: 'success', 
          message: 'Vehicle added successfully!' 
        }, '*');
      } else {
        window.postMessage({ 
          action: 'showNotification', 
          type: 'error', 
          message: data.message || 'Failed to add vehicle' 
        }, '*');
      }
    } catch (error) {
      console.error('Failed to add vehicle:', error);
      window.postMessage({ 
        action: 'showNotification', 
        type: 'error', 
        message: 'Network error occurred' 
      }, '*');
    }
  };

  const handleDeleteClick = (vehicle: any) => {
    setVehicleToDelete(vehicle);
    setShowDeleteModal(true);
  };

  const handleDeleteConfirm = async () => {
    if (!vehicleToDelete) return;
    const target = getPlayerTargetPayload(selectedPlayer);
    
    const plateToDelete = vehicleToDelete.plate;
    setShowDeleteModal(false);
    setVehicleToDelete(null);
    setDeletedVehiclePlates(prev => new Set(prev).add(plateToDelete));
    
    try {
      const response = await fetch('https://peleg-admin/deletePlayerVehicle', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify({
          playerId: target.playerId,
          plate: plateToDelete,
          isOffline: target.isOffline,
          identifier: target.identifier
        })
      });
      
      const data = await response.json();
      
      if (data.status === 'ok') {
        onRefreshVehicles();
        setTimeout(() => {
          setDeletedVehiclePlates(prev => {
            const newSet = new Set(prev);
            newSet.delete(plateToDelete);
            return newSet;
          });
        }, 1000);
        
        window.postMessage({ 
          action: 'showNotification', 
          type: 'success', 
          message: 'Vehicle deleted successfully!' 
        }, '*');
      } else {
        setDeletedVehiclePlates(prev => {
          const newSet = new Set(prev);
          newSet.delete(plateToDelete);
          return newSet;
        });
        
        window.postMessage({ 
          action: 'showNotification', 
          type: 'error', 
          message: data.message || 'Failed to delete vehicle' 
        }, '*');
      }
    } catch (error) {
      console.error('Failed to delete vehicle:', error);
      setDeletedVehiclePlates(prev => {
        const newSet = new Set(prev);
        newSet.delete(plateToDelete);
        return newSet;
      });
      
      window.postMessage({ 
        action: 'showNotification', 
        type: 'error', 
        message: 'Network error occurred' 
      }, '*');
    }
  };

  const getStateBadge = (state: string) => {
    if (state === 'out') {
      return (
        <span className="px-2 py-0.5 rounded text-[11px] font-medium bg-emerald-500/10 text-emerald-400 border border-emerald-500/20">
          <i className="fas fa-road mr-1"></i>Out
        </span>
      );
    }
    return null;
  };

  const getStatusColor = (value: number) => {
    if (value >= 70) return 'bg-emerald-500';
    if (value >= 40) return 'bg-amber-500';
    return 'bg-rose-500';
  };

  return (
    <div className="h-full overflow-y-auto custom-scrollbar pr-1 space-y-4">
      {/* Stats Cards */}
      <div className="grid grid-cols-3 gap-4">
        <div className="bg-[#1e2128] rounded border border-[#2f333d] p-4">
          <div className="flex items-center justify-between mb-2">
            <span className="text-[13px] text-[#6b7280]">Total Vehicles</span>
            <i className="fas fa-car text-[#6b7280]"></i>
          </div>
          <div className="text-2xl font-semibold text-white">{totalVehicles}</div>
        </div>

        <div className="bg-[#1e2128] rounded border border-[#2f333d] p-4">
          <div className="flex items-center justify-between mb-2">
            <span className="text-[13px] text-[#6b7280]">Out</span>
            <i className="fas fa-road text-[#6b7280]"></i>
          </div>
          <div className="text-2xl font-semibold text-white">{outVehicles}</div>
        </div>

        <div className="bg-[#1e2128] rounded border border-[#2f333d] p-4">
          <div className="flex items-center justify-between mb-2">
            <span className="text-[13px] text-[#6b7280]">In Garage</span>
            <i className="fas fa-warehouse text-[#6b7280]"></i>
          </div>
          <div className="text-2xl font-semibold text-white">{garageVehicles}</div>
        </div>
      </div>

      {/* Filters Bar */}
      <div className="flex flex-wrap items-center gap-3">
        {/* Search */}
        <div className="relative flex-1 min-w-[200px] max-w-sm">
          <input
            type="text"
            placeholder="Search vehicles..."
            value={searchTerm}
            onChange={(e) => setSearchTerm(e.target.value)}
            className="w-full px-3 py-2 pl-9 bg-[#252a32] border border-[#2f333d] rounded text-white text-[13px] placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049]"
          />
          <i className="fas fa-search absolute left-3 top-1/2 transform -translate-y-1/2 text-[#6b7280] text-sm"></i>
        </div>

        {/* State Filter */}
        <CustomSelect
          options={stateOptions}
          value={filterState}
          onChange={setFilterState}
          size="sm"
          className="w-40"
        />

        {/* Add Vehicle Button */}
        <button
          onClick={() => setShowAddVehicleModal(true)}
          className="px-4 py-2 rounded bg-white hover:bg-gray-200 text-black transition-all text-[13px] font-medium flex items-center gap-2"
        >
          <i className="fas fa-plus"></i>
          Add Vehicle
        </button>

        {/* Stats */}
        <div className="ml-auto text-[13px] text-[#6b7280]">
          Showing <span className="text-white">{displayedVehicles.length}</span> vehicles
        </div>
      </div>

      {/* Vehicles Grid */}
      <div className="bg-[#1e2128] rounded border border-[#2f333d] p-4">
        {/* Header */}
        <div className="flex items-center justify-between mb-4">
          <h3 className="text-[14px] text-[#6b7280] flex items-center gap-2">
            <i className="fas fa-car"></i>
            Vehicle List
          </h3>
          <button
            onClick={onRefreshVehicles}
            className="w-8 h-8 rounded flex items-center justify-center bg-[#252a32] hover:bg-[#2f333d] text-[#9ca3af] hover:text-white transition-colors border border-[#2f333d]"
            title="Refresh"
          >
            <i className="fas fa-sync-alt text-xs"></i>
          </button>
        </div>

        {displayedVehicles.length > 0 ? (
          <div className="grid grid-cols-1 md:grid-cols-2 xl:grid-cols-3 gap-3">
            {displayedVehicles.map((vehicle: any) => (
              <div 
                key={vehicle.id || vehicle.plate} 
                className="bg-[#252a32] rounded border border-[#2f333d] p-4 hover:bg-[#2a2e36] transition-all group"
              >
                {/* Header */}
                <div className="flex items-start justify-between mb-3">
                  <div className="flex items-center gap-3">
                    <div className="w-10 h-10 rounded bg-[#1e2128] border border-[#2f333d] flex items-center justify-center">
                      <i className="fas fa-car text-[#6b7280]"></i>
                    </div>
                    <div>
                      <h3 className="font-medium text-white text-[13px]">{vehicle.name}</h3>
                      <p className="text-[12px] text-[#6b7280] font-mono">{vehicle.plate}</p>
                    </div>
                  </div>
                  <div className="flex items-center gap-2">
                    {getStateBadge(vehicle.state)}
                    <button
                      onClick={() => handleDeleteClick(vehicle)}
                      className="w-7 h-7 rounded flex items-center justify-center text-rose-400 hover:bg-rose-500/10 transition-colors opacity-0 group-hover:opacity-100"
                      title="Delete Vehicle"
                    >
                      <i className="fas fa-trash-alt text-xs"></i>
                    </button>
                  </div>
                </div>

                {/* Garage Location */}
                <div className="flex items-center gap-2 text-[12px] text-[#6b7280] mb-3">
                  <i className="fas fa-map-marker-alt"></i>
                  <span>{vehicle.garage}</span>
                </div>

                {/* Stats */}
                <div className="space-y-3">
                  {/* Fuel */}
                  <div>
                    <div className="flex items-center justify-between text-[12px] mb-1">
                      <span className="text-[#6b7280]">Fuel</span>
                      <span className="text-white">{vehicle.fuel}%</span>
                    </div>
                    <div className="h-1.5 bg-[#1e2128] rounded-full overflow-hidden">
                      <div 
                        className={`h-full rounded-full ${getStatusColor(vehicle.fuel)}`}
                        style={{ width: `${vehicle.fuel}%` }}
                      ></div>
                    </div>
                  </div>

                  {/* Engine & Body */}
                  <div className="grid grid-cols-2 gap-3">
                    <div>
                      <div className="flex items-center justify-between text-[12px] mb-1">
                        <span className="text-[#6b7280]">Engine</span>
                        <span className="text-white">{vehicle.engine}%</span>
                      </div>
                      <div className="h-1.5 bg-[#1e2128] rounded-full overflow-hidden">
                        <div 
                          className={`h-full rounded-full ${getStatusColor(vehicle.engine)}`}
                          style={{ width: `${vehicle.engine}%` }}
                        ></div>
                      </div>
                    </div>
                    <div>
                      <div className="flex items-center justify-between text-[12px] mb-1">
                        <span className="text-[#6b7280]">Body</span>
                        <span className="text-white">{vehicle.body}%</span>
                      </div>
                      <div className="h-1.5 bg-[#1e2128] rounded-full overflow-hidden">
                        <div 
                          className={`h-full rounded-full ${getStatusColor(vehicle.body)}`}
                          style={{ width: `${vehicle.body}%` }}
                        ></div>
                      </div>
                    </div>
                  </div>


                </div>
              </div>
            ))}
          </div>
        ) : (
          <div className="flex flex-col items-center justify-center py-16 text-center">
            <div className="w-16 h-16 rounded-full bg-[#252a32] flex items-center justify-center mb-4">
              <i className="fas fa-car text-[#6b7280] text-2xl"></i>
            </div>
            <h3 className="text-white font-medium mb-1">No Vehicles Found</h3>
            <p className="text-[#6b7280] text-[13px]">
              {searchTerm ? 'Try adjusting your search filters' : "This player doesn't have any vehicles"}
            </p>
          </div>
        )}
      </div>

      {/* Add Vehicle Modal */}
      {showAddVehicleModal && (
        <div className="fixed inset-0 bg-black/70 flex items-center justify-center z-50 p-4">
          <div 
            className="bg-[#1e2128] rounded border border-[#2f333d] w-full max-w-sm overflow-hidden"
            onClick={e => e.stopPropagation()}
          >
            {/* Header */}
            <div className="flex items-center justify-between px-4 py-3 border-b border-[#2f333d] bg-[#252a32]">
              <div className="flex items-center gap-3">
                <div className="w-8 h-8 rounded bg-[#1e2128] border border-[#2f333d] flex items-center justify-center">
                  <i className="fas fa-car text-[#6b7280]"></i>
                </div>
                <div>
                  <h3 className="text-white font-medium text-[14px]">Add Vehicle</h3>
                  <p className="text-[12px] text-[#6b7280]">Add to {selectedPlayer?.name}</p>
                </div>
              </div>
              <button 
                onClick={() => setShowAddVehicleModal(false)}
                className="w-7 h-7 rounded flex items-center justify-center text-[#6b7280] hover:text-white hover:bg-[#2a2e36] transition-colors"
              >
                <i className="fas fa-times text-xs"></i>
              </button>
            </div>

            {/* Content */}
            <div className="p-4 space-y-4">
              <div>
                <label className="block text-[13px] text-[#9ca3af] mb-2">Vehicle Model</label>
                <input
                  type="text"
                  value={newVehicle.model}
                  onChange={(e) => setNewVehicle({...newVehicle, model: e.target.value})}
                  placeholder="e.g., adder, zentorno, sultan"
                  className="w-full px-3 py-2 bg-[#252a32] border border-[#2f333d] rounded text-white text-[13px] placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049]"
                />
                <p className="text-[11px] text-[#6b7280] mt-1">Enter the vehicle spawn name</p>
              </div>
              
              <div>
                <label className="block text-[13px] text-[#9ca3af] mb-2">License Plate</label>
                <input
                  type="text"
                  value={newVehicle.plate}
                  onChange={(e) => setNewVehicle({...newVehicle, plate: e.target.value.toUpperCase()})}
                  placeholder="e.g., ADMIN01"
                  maxLength={8}
                  className="w-full px-3 py-2 bg-[#252a32] border border-[#2f333d] rounded text-white text-[13px] placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049]"
                />
                <p className="text-[11px] text-[#6b7280] mt-1">Leave empty for random plate</p>
              </div>
              
              <div>
                <label className="block text-[13px] text-[#9ca3af] mb-2">Garage Location</label>
                <div className="w-full px-3 py-2 rounded bg-[#252a32] border border-[#2f333d] text-[13px] text-white flex items-center gap-2">
                  <i className="fas fa-map-marker-alt text-[#6b7280]"></i>
                  <span>Legion Square</span>
                </div>
              </div>
            </div>

            {/* Footer */}
            <div className="flex items-center justify-end gap-2 px-4 py-3 border-t border-[#2f333d] bg-[#252a32]">
              <button
                onClick={() => setShowAddVehicleModal(false)}
                className="px-3 py-1.5 text-[13px] rounded text-[#9ca3af] hover:text-white hover:bg-[#2a2e36] transition-colors"
              >
                Cancel
              </button>
              <button
                onClick={handleAddVehicle}
                disabled={!newVehicle.model.trim()}
                className="px-3 py-1.5 text-[13px] rounded bg-white hover:bg-gray-200 disabled:bg-[#2f333d] disabled:text-[#6b7280] disabled:cursor-not-allowed text-black transition-colors font-medium flex items-center gap-2"
              >
                <i className="fas fa-plus"></i>
                Add Vehicle
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Delete Confirmation Modal */}
      {showDeleteModal && vehicleToDelete && (
        <div className="fixed inset-0 bg-black/70 flex items-center justify-center z-50 p-4">
          <div 
            className="bg-[#1e2128] rounded border border-[#2f333d] w-full max-w-sm overflow-hidden"
            onClick={e => e.stopPropagation()}
          >
            {/* Header */}
            <div className="flex items-center justify-between px-4 py-3 border-b border-[#2f333d] bg-[#252a32]">
              <div className="flex items-center gap-3">
                <div className="w-8 h-8 rounded bg-rose-500/10 flex items-center justify-center">
                  <i className="fas fa-trash-alt text-rose-400"></i>
                </div>
                <div>
                  <h3 className="text-white font-medium text-[14px]">Delete Vehicle</h3>
                  <p className="text-[12px] text-[#6b7280]">This action cannot be undone</p>
                </div>
              </div>
              <button
                onClick={() => setShowDeleteModal(false)}
                className="w-7 h-7 rounded flex items-center justify-center text-[#6b7280] hover:text-white hover:bg-[#2a2e36] transition-colors"
              >
                <i className="fas fa-times text-xs"></i>
              </button>
            </div>

            {/* Content */}
            <div className="p-4">
              <div className="bg-[#252a32] rounded p-3 border border-[#2f333d] mb-3">
                <div className="flex items-center gap-3 mb-2">
                  <div className="w-8 h-8 rounded bg-[#1e2128] border border-[#2f333d] flex items-center justify-center">
                    <i className="fas fa-car text-[#6b7280]"></i>
                  </div>
                  <div>
                    <div className="text-white text-[13px] font-medium">{vehicleToDelete.name}</div>
                    <div className="text-[11px] text-[#6b7280] font-mono">{vehicleToDelete.plate}</div>
                  </div>
                </div>
                <div className="flex items-center gap-2">
                  {getStateBadge(vehicleToDelete.state)}
                  <span className="text-[11px] text-[#6b7280]">- {vehicleToDelete.garage}</span>
                </div>
              </div>
            </div>

            {/* Footer */}
            <div className="flex items-center justify-end gap-2 px-4 py-3 border-t border-[#2f333d] bg-[#252a32]">
              <button
                onClick={() => setShowDeleteModal(false)}
                className="px-3 py-1.5 text-[13px] rounded text-[#9ca3af] hover:text-white hover:bg-[#2a2e36] transition-colors"
              >
                Cancel
              </button>
              <button
                onClick={handleDeleteConfirm}
                className="px-3 py-1.5 text-[13px] rounded bg-rose-500 hover:bg-rose-400 text-white transition-colors font-medium flex items-center gap-2"
              >
                <i className="fas fa-trash-alt"></i>
                Delete Vehicle
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};

export default PlayerVehicles;
