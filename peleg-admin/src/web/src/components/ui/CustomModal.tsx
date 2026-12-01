import React from 'react';

interface CustomModalProps {
  isOpen: boolean;
  onClose: () => void;
  title: React.ReactNode;
  children: React.ReactNode;
}

const CustomModal: React.FC<CustomModalProps> = ({ isOpen, onClose, title, children }) => {
  if (!isOpen) return null;
  
  // ---@param e - The click event to stop propagation
  const stopPropagation = (e: React.MouseEvent) => {
    e.stopPropagation();
  };
  
  return (
    <div 
      className="fixed inset-0 z-50 flex items-center justify-center animate-fadeIn" 
      onClick={stopPropagation}
      data-modal="true"
      data-open={isOpen.toString()}
    >
      <div className="absolute inset-0 bg-black/80" onClick={onClose}></div>
      <div className="relative bg-secondary-800/95 rounded-xl shadow-xl overflow-hidden w-full max-w-3xl max-h-[90vh] border border-secondary-700/50 animate-slideUp" onClick={stopPropagation}>
        <div className="bg-secondary-900/70 flex items-center justify-between px-5 py-4 border-b border-secondary-700/50">
          <h3 className="text-lg font-semibold text-white">{title}</h3>
          <button 
            onClick={(e) => {
              e.stopPropagation();
              onClose();
            }}
            className="w-8 h-8 rounded-md flex items-center justify-center text-secondary-400 hover:text-white hover:bg-secondary-700/70 transition-colors"
          >
            <i className="fa-solid fa-xmark"></i>
          </button>
        </div>
        <div className="overflow-y-auto max-h-[calc(90vh-60px)] custom-scrollbar always-show-scrollbar"
             style={{ scrollbarWidth: 'thin', scrollbarColor: 'rgba(80, 85, 110, 0.8) rgba(30, 33, 43, 0.5)' }}>
          {children}
        </div>
      </div>
    </div>
  );
};

export default CustomModal;
