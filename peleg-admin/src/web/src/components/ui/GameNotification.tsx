import React, { useEffect, useState } from 'react';

interface GameNotificationProps {
  isOpen: boolean;
  onClose: () => void;
  type: 'success' | 'error' | 'info' | 'warning';
  message: string;
}

const GameNotification: React.FC<GameNotificationProps> = ({ isOpen, onClose, type, message }) => {
  const [isVisible, setIsVisible] = useState(false);

  useEffect(() => {
    if (isOpen) {
      setIsVisible(true);
      // Auto-close after 4 seconds
      const timer = setTimeout(() => {
        setIsVisible(false);
        setTimeout(onClose, 300); // Wait for fade out animation
      }, 4000);
      return () => clearTimeout(timer);
    } else {
      // Reset visibility when notification is closed externally
      setIsVisible(false);
    }
  }, [isOpen]); // Removed onClose from dependencies to prevent unnecessary re-runs

  if (!isOpen) return null;

  const getTypeStyles = () => {
    switch (type) {
      case 'success':
        return {
          bg: 'bg-success-600',
          border: 'border-success-500',
          icon: 'fa-check-circle',
          iconColor: 'text-success-100'
        };
      case 'error':
        return {
          bg: 'bg-danger-600',
          border: 'border-danger-500',
          icon: 'fa-exclamation-circle',
          iconColor: 'text-danger-100'
        };
      case 'warning':
        return {
          bg: 'bg-warning-600',
          border: 'border-warning-500',
          icon: 'fa-triangle-exclamation',
          iconColor: 'text-warning-100'
        };
      case 'info':
      default:
        return {
          bg: 'bg-primary-600',
          border: 'border-primary-500',
          icon: 'fa-info-circle',
          iconColor: 'text-primary-100'
        };
    }
  };

  const styles = getTypeStyles();

  return (
    <div className="fixed top-4 right-4 z-[9999] w-72 max-w-sm">
      <div 
        className={`${styles.bg} border ${styles.border} rounded-md shadow-lg ${
          isVisible ? 'animate-slideInRight' : 'animate-slideOutRight'
        }`}
      >
        <div className="flex items-center p-3">
          <div className={`flex-shrink-0 w-6 h-6 rounded-full bg-white/20 flex items-center justify-center mr-3 ${styles.iconColor}`}>
            <i className={`fa-solid ${styles.icon} text-xs`}></i>
          </div>
          
          <div className="flex-1 min-w-0">
            <p className="text-white/95 text-sm font-medium">
              {message}
            </p>
          </div>
        </div>
      </div>
    </div>
  );
};

export default GameNotification;
