import React, { useEffect, useState } from 'react';

interface ToastNotificationProps {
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

const ToastNotification: React.FC<ToastNotificationProps> = ({ isOpen, onClose, type, data }) => {
  const [isVisible, setIsVisible] = useState(false);

  useEffect(() => {
    if (isOpen) {
      setIsVisible(true);
      // Auto-close after 8 seconds
      const timer = setTimeout(() => {
        setIsVisible(false);
        setTimeout(onClose, 300); // Wait for fade out animation
      }, 8000);
      return () => clearTimeout(timer);
    } else {
      // Reset visibility when notification is closed externally
      setIsVisible(false);
    }
  }, [isOpen]); // Removed onClose from dependencies to prevent unnecessary re-runs

  if (!isOpen) return null;

  const isWarning = type === 'warning';
  const icon = isWarning ? 'fa-triangle-exclamation' : 'fa-message';
  const bgColor = isWarning ? 'bg-warning-600' : 'bg-primary-600';
  const borderColor = isWarning ? 'border-warning-500' : 'border-primary-500';
  const iconColor = isWarning ? 'text-warning-100' : 'text-primary-100';

  return (
    <div className="fixed top-4 left-1/2 transform -translate-x-1/2 z-50 w-full max-w-md">
      <div 
        className={`${bgColor} border ${borderColor} rounded-lg shadow-lg transition-all duration-300 ${
          isVisible ? 'translate-y-0 opacity-100' : '-translate-y-2 opacity-0'
        }`}
      >
        <div className="flex items-start p-4">
          <div className={`flex-shrink-0 w-8 h-8 rounded-full bg-white/20 flex items-center justify-center mr-3 ${iconColor}`}>
            <i className={`fa-solid ${icon} text-sm`}></i>
          </div>
          
          <div className="flex-1 min-w-0">
            <div className="flex items-center justify-between mb-1">
              <h4 className="text-white font-medium text-sm">
                {isWarning ? 'Warning Received' : 'Admin Message'}
              </h4>
              <button
                onClick={() => {
                  setIsVisible(false);
                  setTimeout(onClose, 300);
                }}
                className="text-white/70 hover:text-white transition-colors ml-2"
              >
                <i className="fa-solid fa-times text-xs"></i>
              </button>
            </div>
            
            <p className="text-white/90 text-xs mb-1">
              From: {data.admin}
            </p>
            
            {isWarning ? (
              <div className="space-y-1">
                <p className="text-white/80 text-xs">
                  <span className="font-medium">Reason:</span> {data.reason}
                </p>
                {data.duration && (
                  <p className="text-white/80 text-xs">
                    <span className="font-medium">Duration:</span> {data.duration}
                  </p>
                )}
              </div>
            ) : (
              <p className="text-white/80 text-xs whitespace-pre-wrap">
                {data.content}
              </p>
            )}
          </div>
        </div>
      </div>
    </div>
  );
};

export default ToastNotification; 