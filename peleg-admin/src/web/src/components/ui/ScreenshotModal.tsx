import React from 'react';
import { UITheme } from '../../types/ui';

interface ScreenshotModalProps {
  isOpen: boolean;
  onClose: () => void;
  screenshotUrl: string | null;
  theme?: UITheme;
}

const ScreenshotModal: React.FC<ScreenshotModalProps> = ({ isOpen, onClose, screenshotUrl, theme = 'default' }) => {
  if (!isOpen || !screenshotUrl) return null;

  const stopPropagation = (e: React.MouseEvent) => {
    e.stopPropagation();
  };

  const isBase64Image = screenshotUrl.startsWith('data:image');

  return (
    <div 
      className="fixed inset-0 z-[70] flex items-center justify-center animate-fadeIn" 
      onClick={stopPropagation}
      data-modal="true"
      data-open={isOpen.toString()}
    >
      <div 
        className="absolute inset-0 bg-black/80 backdrop-blur-sm" 
        onClick={onClose}
      ></div>
      <div 
        className={`relative rounded-xl shadow-2xl overflow-hidden w-full max-w-5xl max-h-[95vh] border animate-slideUp ${
          theme === 'premium' 
            ? 'bg-surface-1 border-border-outline' 
            : 'bg-secondary-800/95 border-secondary-700/50'
        }`}
        onClick={stopPropagation}
        style={{
          backgroundColor: theme === 'premium' ? 'var(--surface-1)' : undefined,
          borderColor: theme === 'premium' ? 'var(--border-outline)' : undefined,
        }}
      >
        <div 
          className={`flex items-center justify-between px-5 py-4 border-b ${
            theme === 'premium' 
              ? 'bg-surface-2 border-border-outline' 
              : 'bg-secondary-900/70 border-secondary-700/50'
          }`}
          style={{
            backgroundColor: theme === 'premium' ? 'var(--surface-2)' : undefined,
            borderColor: theme === 'premium' ? 'var(--border-outline)' : undefined,
          }}
        >
          <div className="flex items-center space-x-3">
            <i 
              className="fa-solid fa-camera text-lg"
              style={{ color: theme === 'premium' ? 'var(--accent-primary)' : '#60a5fa' }}
            ></i>
            <h3 
              className={`text-lg font-semibold ${
                theme === 'premium' ? 'text-primary' : 'text-white'
              }`}
              style={{ color: theme === 'premium' ? 'var(--text-primary)' : undefined }}
            >
              Screenshot Preview
            </h3>
          </div>
          <button 
            onClick={(e) => {
              e.stopPropagation();
              onClose();
            }}
            className={`w-8 h-8 rounded-md flex items-center justify-center transition-colors ${
              theme === 'premium'
                ? 'text-secondary hover:text-primary hover:bg-surface-hover'
                : 'text-secondary-400 hover:text-white hover:bg-secondary-700/70'
            }`}
            style={{
              color: theme === 'premium' ? 'var(--text-secondary)' : undefined,
            }}
            onMouseEnter={(e) => {
              if (theme === 'premium') {
                e.currentTarget.style.color = 'var(--text-primary)';
                e.currentTarget.style.backgroundColor = 'var(--surface-hover)';
              }
            }}
            onMouseLeave={(e) => {
              if (theme === 'premium') {
                e.currentTarget.style.color = 'var(--text-secondary)';
                e.currentTarget.style.backgroundColor = 'transparent';
              }
            }}
          >
            <i className="fa-solid fa-xmark"></i>
          </button>
        </div>
        
        <div className="p-4 overflow-auto max-h-[calc(95vh-80px)]" style={{ scrollbarWidth: 'thin' }}>
          <div className="flex justify-center items-center bg-secondary-900/30 rounded-lg p-4" style={{ 
            backgroundColor: theme === 'premium' ? 'var(--surface-3)' : undefined,
            minHeight: '400px'
          }}>
            {isBase64Image || screenshotUrl.match(/^https?:\/\//) ? (
              <img
                src={screenshotUrl}
                alt="Screenshot"
                className="max-w-full max-h-[calc(95vh-150px)] rounded-lg shadow-lg"
                style={{ objectFit: 'contain' }}
                onError={(e) => {
                  console.error('Failed to load screenshot:', screenshotUrl);
                  (e.target as HTMLImageElement).style.display = 'none';
                }}
              />
            ) : (
              <div className="text-center py-8">
                <i className="fa-solid fa-image text-4xl mb-4" style={{ color: theme === 'premium' ? 'var(--text-muted)' : '#9ca3af' }}></i>
                <p style={{ color: theme === 'premium' ? 'var(--text-muted)' : '#9ca3af' }}>Invalid screenshot format</p>
              </div>
            )}
          </div>
        </div>

        <div 
          className={`flex items-center justify-end px-5 py-4 border-t ${
            theme === 'premium' 
              ? 'bg-surface-2 border-border-outline' 
              : 'bg-secondary-900/70 border-secondary-700/50'
          }`}
          style={{
            backgroundColor: theme === 'premium' ? 'var(--surface-2)' : undefined,
            borderColor: theme === 'premium' ? 'var(--border-outline)' : undefined,
          }}
        >
          <button
            onClick={onClose}
            className={`px-5 py-2 rounded-lg transition-all duration-200 font-medium ${
              theme === 'premium'
                ? 'bg-accent-primary text-white hover:brightness-110'
                : 'bg-blue-600 hover:bg-blue-700 text-white'
            }`}
            style={{
              backgroundColor: theme === 'premium' ? 'var(--accent-primary)' : undefined,
            }}
          >
            Close
          </button>
        </div>
      </div>
    </div>
  );
};

export default ScreenshotModal;
