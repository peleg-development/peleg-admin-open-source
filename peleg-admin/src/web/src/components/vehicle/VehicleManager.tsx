import { useState, useEffect } from 'react';
import { fetchNui } from '../../useNuiEvent';
import useNuiEvent from '../../useNuiEvent';

interface Vehicle {
  id: number;
  netId: number;
  model: string;
  plate: string;
  owner?: string;
  distance: number;
}

interface VehicleManagerProps {
  isVisible: boolean;
}

const VehicleManager: React.FC<VehicleManagerProps> = ({ isVisible }) => {
  const [vehicles, setVehicles] = useState<Vehicle[]>([]);
  const [isLoading, setIsLoading] = useState(false);
  const [selectedVehicle, setSelectedVehicle] = useState<Vehicle | null>(null);
  const [spawnModel, setSpawnModel] = useState('');
  const [customPlate, setCustomPlate] = useState('');
  const [spawnInside, setSpawnInside] = useState(true);
  const [fullUpgrade, setFullUpgrade] = useState(false);

  // Listen for vehicle list updates from the NUI
  useNuiEvent<{ vehicles: Vehicle[] }>('updateVehiclesList', (data) => {
    const updatedVehicles = data.vehicles || [];
    setVehicles(updatedVehicles);
    setIsLoading(false);
    
    // Clear selection if the selected vehicle no longer exists in the list
    if (selectedVehicle && !updatedVehicles.find(v => v.netId === selectedVehicle.netId)) {
      setSelectedVehicle(null);
    }
  });

  useEffect(() => {
    if (isVisible) {
      loadVehicles();
    }
  }, [isVisible]);

  const loadVehicles = async () => {
    setIsLoading(true);
    try {
      await fetchNui('getVehicles');
      // The response will be handled by the NUI event listener
    } catch (error) {
      console.error('Failed to fetch vehicles:', error);
      setIsLoading(false);
    }
  };

  const handleRefresh = () => {
    loadVehicles();
  };

  const handleSpawnVehicle = async () => {
    if (!spawnModel) return;
    
    try {
      const response = await fetchNui<{ status: string }>('spawnVehicle', {
        model: spawnModel,
        spawnInside,
        fullUpgrade,
        customPlate: customPlate || undefined
      });
      
      if (response.status === 'ok') {
        setSpawnModel('');
        setCustomPlate('');
        // Refresh the vehicle list after spawning
        setTimeout(loadVehicles, 500);
      }
    } catch (error) {
      console.error('Failed to spawn vehicle:', error);
    }
  };

  const handleDeleteVehicle = async () => {
    if (!selectedVehicle) return;
    
    const vehicleToDelete = selectedVehicle;
    
    // Clear selection immediately to close the action panel
    setSelectedVehicle(null);
    
    try {
      const response = await fetchNui<{ status: string }>('deleteRemoteVehicle', {
        vehicleNetId: vehicleToDelete.netId
      });
      
      if (response.status === 'ok') {
        // Optimistically remove the vehicle from the UI immediately
        setVehicles(prev => prev.filter(v => v.netId !== vehicleToDelete.netId));
        
        // Refresh the vehicle list after a delay to ensure server has processed deletion
        setTimeout(loadVehicles, 1500);
      } else {
        // If deletion failed, restore selection
        setSelectedVehicle(vehicleToDelete);
      }
    } catch (error) {
      console.error('Failed to delete vehicle:', error);
      // If deletion failed, restore selection
      setSelectedVehicle(vehicleToDelete);
    }
  };

  const handleRepairVehicle = async () => {
    if (!selectedVehicle) return;
    
    try {
      await fetchNui<{ status: string }>('fixVehicle', {
        vehicleNetId: selectedVehicle.netId
      });
    } catch (error) {
      console.error('Failed to repair vehicle:', error);
    }
  };

  return (
    <div className="bg-secondary-800 rounded-lg shadow-lg p-4">
      <div className="flex justify-between items-center mb-4">
        <h2 className="text-xl font-bold text-white">Vehicle Management</h2>
        <button 
          onClick={handleRefresh}
          className="px-3 py-1 bg-blue-600 text-white rounded hover:bg-blue-700 transition"
          disabled={isLoading}
        >
          {isLoading ? 'Loading...' : 'Refresh'}
        </button>
      </div>

      {/* Spawn Vehicle Section */}
      <div className="mb-6 bg-secondary-900 p-4 rounded">
        <h3 className="text-lg font-semibold text-white mb-2">Spawn Vehicle</h3>
        <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
          <div>
            <label className="block text-sm font-medium text-gray-300 mb-1">Model</label>
            <input
              type="text"
              value={spawnModel}
              onChange={(e) => setSpawnModel(e.target.value)}
              placeholder="Enter vehicle model"
              className="w-full px-3 py-2 bg-secondary-700 text-white rounded border border-secondary-600 focus:outline-none focus:border-blue-500"
            />
          </div>
          <div>
            <label className="block text-sm font-medium text-gray-300 mb-1">Custom Plate (Optional)</label>
            <input
              type="text"
              value={customPlate}
              onChange={(e) => setCustomPlate(e.target.value)}
              placeholder="Custom plate text"
              maxLength={8}
              className="w-full px-3 py-2 bg-secondary-700 text-white rounded border border-secondary-600 focus:outline-none focus:border-blue-500"
            />
          </div>
        </div>
        <div className="flex items-center space-x-4 mt-3">
          <label className="inline-flex items-center">
            <input
              type="checkbox"
              checked={spawnInside}
              onChange={(e) => setSpawnInside(e.target.checked)}
              className="form-checkbox h-4 w-4 text-blue-600"
            />
            <span className="ml-2 text-sm text-gray-300">Spawn inside</span>
          </label>
          <label className="inline-flex items-center">
            <input
              type="checkbox"
              checked={fullUpgrade}
              onChange={(e) => setFullUpgrade(e.target.checked)}
              className="form-checkbox h-4 w-4 text-blue-600"
            />
            <span className="ml-2 text-sm text-gray-300">Fully upgraded</span>
          </label>
        </div>
        <button
          onClick={handleSpawnVehicle}
          disabled={!spawnModel}
          className="mt-3 px-4 py-2 bg-green-600 text-white rounded hover:bg-green-700 transition disabled:opacity-50 disabled:cursor-not-allowed"
        >
          Spawn Vehicle
        </button>
      </div>

      {/* Vehicle List */}
      <div className="overflow-hidden rounded-lg border border-secondary-700">
        <table className="min-w-full divide-y divide-secondary-700">
          <thead className="bg-secondary-900">
            <tr>
              <th scope="col" className="px-4 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">
                Model
              </th>
              <th scope="col" className="px-4 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">
                Plate
              </th>
              <th scope="col" className="px-4 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">
                Distance
              </th>
              <th scope="col" className="px-4 py-3 text-left text-xs font-medium text-gray-400 uppercase tracking-wider">
                Owner
              </th>
            </tr>
          </thead>
          <tbody className="bg-secondary-800 divide-y divide-secondary-700">
            {vehicles.length === 0 ? (
              <tr>
                <td colSpan={4} className="px-4 py-4 text-center text-sm text-gray-400">
                  {isLoading ? 'Loading vehicles...' : 'No vehicles found nearby'}
                </td>
              </tr>
            ) : (
              vehicles.map((vehicle) => (
                <tr 
                  key={vehicle.id} 
                  className={`hover:bg-secondary-700 cursor-pointer ${selectedVehicle?.id === vehicle.id ? 'bg-secondary-700' : ''}`}
                  onClick={() => setSelectedVehicle(vehicle)}
                >
                  <td className="px-4 py-3 text-sm text-white">{vehicle.model}</td>
                  <td className="px-4 py-3 text-sm text-white">{vehicle.plate}</td>
                  <td className="px-4 py-3 text-sm text-white">{(vehicle.distance || 0).toFixed(1)}m</td>
                  <td className="px-4 py-3 text-sm text-white">{vehicle.owner || 'Unknown'}</td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>

      {/* Vehicle Actions */}
      {selectedVehicle && (
        <div className="mt-4 p-3 bg-secondary-900 rounded flex flex-wrap gap-2">
          <button
            onClick={handleRepairVehicle}
            className="px-3 py-1 bg-yellow-600 text-white rounded hover:bg-yellow-700 transition"
          >
            Repair
          </button>
          <button
            onClick={handleDeleteVehicle}
            className="px-3 py-1 bg-red-600 text-white rounded hover:bg-red-700 transition"
          >
            Delete
          </button>
          <button
            onClick={async () => {
              try {
                await fetchNui('teleportToVehicle', { vehicleNetId: selectedVehicle.netId });
              } catch (error) {
                console.error('Failed to teleport to vehicle:', error);
              }
            }}
            className="px-3 py-1 bg-blue-600 text-white rounded hover:bg-blue-700 transition"
          >
            Teleport to Vehicle
          </button>
          <button
            onClick={async () => {
              try {
                await fetchNui('setVehicleOwner', { 
                  vehicleNetId: selectedVehicle.netId,
                  playerId: prompt('Enter player ID to set as owner:')
                });
              } catch (error) {
                console.error('Failed to set vehicle owner:', error);
              }
            }}
            className="px-3 py-1 bg-purple-600 text-white rounded hover:bg-purple-700 transition"
          >
            Set Owner
          </button>
        </div>
      )}
    </div>
  );
};

export default VehicleManager; 