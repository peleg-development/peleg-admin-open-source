import React, { memo } from 'react';
import { usePlayerManagementContext } from '../../contexts/PlayerManagementContext';

const PlayerManagementModals: React.FC = () => {
  const {
    selectedPlayer,
    showSpawnVehicleModal,
    setShowSpawnVehicleModal,
    showConfirmDeleteVehicleModal,
    setShowConfirmDeleteVehicleModal,
    showConfirmDeleteCharacterModal,
    setShowConfirmDeleteCharacterModal,
    vehicleToDelete,
    setVehicleToDelete,
    vehicleModel,
    setVehicleModel,
    playerActions
  } = usePlayerManagementContext();

  if (!selectedPlayer) return null;

  const handleSpawnVehicle = () => {
    if (vehicleModel.trim()) {
      playerActions.handleSpawnVehicle(vehicleModel);
      setShowSpawnVehicleModal(false);
      setVehicleModel('');
    }
  };

  const handleDeleteVehicle = () => {
    if (vehicleToDelete) {
      playerActions.handleDeleteVehicle(vehicleToDelete);
      setShowConfirmDeleteVehicleModal(false);
      setVehicleToDelete(null);
    }
  };

  // Modal wrapper component
  const Modal = ({ isOpen, onClose, title, children }: { isOpen: boolean; onClose: () => void; title: string; children: React.ReactNode }) => {
    if (!isOpen) return null;
    return (
      <div className="fixed inset-0 z-50 flex items-center justify-center p-4">
        <div className="absolute inset-0 bg-black/70" onClick={onClose} />
        <div className="relative w-full max-w-md bg-[#16181e] border border-[#2f333d] rounded shadow-2xl">
          <div className="flex items-center justify-between px-4 py-3 border-b border-[#2f333d]">
            <h3 className="text-[14px] font-medium text-white">{title}</h3>
            <button onClick={onClose} className="w-7 h-7 rounded flex items-center justify-center text-[#6b7280] hover:text-white hover:bg-[#2f333d] transition-colors">
              <i className="fa-solid fa-times text-xs" />
            </button>
          </div>
          {children}
        </div>
      </div>
    );
  };

  return (
    <>
      {/* Spawn Vehicle Modal */}
      <Modal
        isOpen={showSpawnVehicleModal}
        onClose={() => setShowSpawnVehicleModal(false)}
        title="Spawn Vehicle"
      >
        <div className="p-4 space-y-4">
          <div>
            <label className="block text-[13px] text-[#9ca3af] mb-2">Vehicle Model</label>
            <input
              type="text"
              value={vehicleModel}
              onChange={(e) => setVehicleModel(e.target.value)}
              placeholder="e.g., adder, zentorno, banshee"
              className="w-full px-3 py-2 bg-[#252a32] border border-[#2f333d] rounded text-white text-[13px] placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049]"
            />
          </div>
          <div className="flex gap-2 justify-end">
            <button
              onClick={() => setShowSpawnVehicleModal(false)}
              className="px-3 py-1.5 text-[13px] rounded text-[#9ca3af] hover:text-white hover:bg-[#2f333d] transition-colors"
            >
              Cancel
            </button>
            <button
              onClick={handleSpawnVehicle}
              disabled={!vehicleModel.trim()}
              className="px-3 py-1.5 text-[13px] rounded bg-emerald-500 hover:bg-emerald-400 text-white transition-colors disabled:opacity-50"
            >
              Spawn Vehicle
            </button>
          </div>
        </div>
      </Modal>

      {/* Confirm Delete Vehicle Modal */}
      <Modal
        isOpen={showConfirmDeleteVehicleModal}
        onClose={() => setShowConfirmDeleteVehicleModal(false)}
        title="Delete Vehicle"
      >
        <div className="p-4 space-y-4">
          <div className="flex items-start gap-3">
            <i className="fa-solid fa-triangle-exclamation text-rose-400 mt-0.5" />
            <div>
              <p className="text-[13px] text-white">Are you sure you want to delete this vehicle?</p>
              <div className="mt-2 p-2 bg-[#252a32] rounded text-[12px]">
                <div className="text-[#9ca3af]">Model: <span className="text-white">{vehicleToDelete?.model}</span></div>
                <div className="text-[#9ca3af]">Plate: <span className="text-white">{vehicleToDelete?.plate}</span></div>
              </div>
            </div>
          </div>
          <div className="flex gap-2 justify-end">
            <button
              onClick={() => setShowConfirmDeleteVehicleModal(false)}
              className="px-3 py-1.5 text-[13px] rounded text-[#9ca3af] hover:text-white hover:bg-[#2f333d] transition-colors"
            >
              Cancel
            </button>
            <button
              onClick={handleDeleteVehicle}
              className="px-3 py-1.5 text-[13px] rounded bg-rose-500 hover:bg-rose-400 text-white transition-colors"
            >
              Delete Vehicle
            </button>
          </div>
        </div>
      </Modal>

      {/* Delete Character Modal */}
      <Modal
        isOpen={showConfirmDeleteCharacterModal}
        onClose={() => setShowConfirmDeleteCharacterModal(false)}
        title="Delete Character"
      >
        <div className="p-4 space-y-4">
          <div className="flex items-start gap-3">
            <i className="fa-solid fa-triangle-exclamation text-rose-400 mt-0.5" />
            <div>
              <p className="text-[13px] text-white">This will permanently delete {selectedPlayer.name}'s character data.</p>
              <p className="text-[12px] text-[#6b7280] mt-1">This action cannot be undone.</p>
            </div>
          </div>
          <div className="flex gap-2 justify-end">
            <button
              onClick={() => setShowConfirmDeleteCharacterModal(false)}
              className="px-3 py-1.5 text-[13px] rounded text-[#9ca3af] hover:text-white hover:bg-[#2f333d] transition-colors"
            >
              Cancel
            </button>
            <button
              onClick={() => { playerActions.handleDeleteCharacter(); setShowConfirmDeleteCharacterModal(false); }}
              className="px-3 py-1.5 text-[13px] rounded bg-rose-500 hover:bg-rose-400 text-white transition-colors"
            >
              Delete Character
            </button>
          </div>
        </div>
      </Modal>
    </>
  );
};

export default memo(PlayerManagementModals);
