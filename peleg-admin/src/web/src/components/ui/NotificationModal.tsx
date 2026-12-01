import React, { useEffect, useState } from 'react';

interface NotificationModalProps {
  isOpen: boolean;
  onClose: () => void;
  type: 'warning' | 'message';
  data: {
    reason?: string;
    admin: string;
    duration?: string;
    timestamp: string;
    content?: string;
  };
}

const NotificationModal: React.FC<NotificationModalProps> = ({ isOpen, onClose, type, data }) => {
  const [isVisible, setIsVisible] = useState(false);

  useEffect(() => {
    if (isOpen) {
      setIsVisible(true);
      // Auto-close after 10 seconds
      const timer = setTimeout(() => {
        setIsVisible(false);
        setTimeout(onClose, 300); // Wait for fade out animation
      }, 10000);
      return () => clearTimeout(timer);
    } else {
      // Reset visibility when notification is closed externally
      setIsVisible(false);
    }
  }, [isOpen]); // Removed onClose from dependencies to prevent unnecessary re-runs

  if (!isOpen) return null;

  const isWarning = type === 'warning';
  const icon = isWarning ? 'fa-triangle-exclamation' : 'fa-message';
  const title = isWarning ? 'Warning Received' : 'Admin Message';
  const bgColor = isWarning ? 'bg-warning-900/90' : 'bg-primary-900/90';
  const borderColor = isWarning ? 'border-warning-700' : 'border-primary-700';
  const iconColor = isWarning ? 'text-warning-400' : 'text-primary-400';

  return (
    <div 
      className="fixed inset-0 z-50 flex items-center justify-center p-4"
      data-modal="true"
      data-open={isOpen.toString()}
    >
      {/* Backdrop */}
      <div 
        className={`absolute inset-0 bg-black/50 transition-opacity duration-300 ${isVisible ? 'opacity-100' : 'opacity-0'}`}
        onClick={onClose}
      />
      
      {/* Modal */}
      <div className={`relative w-full max-w-md ${bgColor} border ${borderColor} rounded-lg shadow-2xl transition-all duration-300 ${isVisible ? 'scale-100 opacity-100' : 'scale-95 opacity-0'}`}>
        {/* Header */}
        <div className="flex items-center justify-between p-4 border-b border-gray-700">
          <div className="flex items-center">
            <div className={`w-10 h-10 rounded-lg bg-gray-800 flex items-center justify-center mr-3 ${iconColor}`}>
              <i className={`fa-solid ${icon} text-lg`}></i>
            </div>
            <div>
              <h3 className="text-white font-semibold">{title}</h3>
              <p className="text-gray-400 text-sm">From: {data.admin}</p>
            </div>
          </div>
          <button
            onClick={onClose}
            className="text-gray-400 hover:text-white transition-colors"
          >
            <i className="fa-solid fa-times text-lg"></i>
          </button>
        </div>

        {/* Content */}
        <div className="p-4">
          {isWarning ? (
            <div className="space-y-3">
              <div>
                <label className="block text-gray-300 text-sm font-medium mb-1">Reason</label>
                <div className="bg-gray-800 rounded-md p-3 text-white">
                  {data.reason}
                </div>
              </div>
              {data.duration && (
                <div>
                  <label className="block text-gray-300 text-sm font-medium mb-1">Duration</label>
                  <div className="bg-gray-800 rounded-md p-3 text-white">
                    {data.duration}
                  </div>
                </div>
              )}
            </div>
          ) : (
            <div>
              <label className="block text-gray-300 text-sm font-medium mb-1">Message</label>
              <div className="bg-gray-800 rounded-md p-3 text-white whitespace-pre-wrap">
                {data.content}
              </div>
            </div>
          )}
          
          <div className="mt-4 pt-3 border-t border-gray-700">
            <p className="text-gray-400 text-xs">
              Received: {data.timestamp}
            </p>
          </div>
        </div>

        {/* Footer */}
        <div className="flex justify-end p-4 border-t border-gray-700">
          <button
            onClick={onClose}
            className="px-4 py-2 bg-gray-700 hover:bg-gray-600 text-white rounded-md transition-colors text-sm"
          >
            Close
          </button>
        </div>
      </div>
    </div>
  );
};

export default NotificationModal; 