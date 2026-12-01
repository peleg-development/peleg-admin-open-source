import React from 'react';

interface ActionButtonProps {
  onClick: () => void;
  color?: 'primary' | 'secondary' | 'success' | 'danger' | 'warning';
  label: string;
  /**
   * Full icon class string, e.g. "fa-solid fa-car".
   * (Fixed) Pass the full class — we won't prepend anything.
   */
  icon: string;
  size?: 'sm' | 'md' | 'lg';
  disabled?: boolean;
  /** Visual style of the button */
  variant?: 'solid' | 'soft' | 'outline';
  /** Layout: inline = compact pill; tile = bigger, stacked with large icon */
  layout?: 'inline' | 'tile';
  /** Optional helper text shown below label (tile layout) */
  sublabel?: string;
  /** Make the button expand to container width */
  fullWidth?: boolean;
  /** Loading state (disables click and shows spinner) */
  loading?: boolean;
  /** Icon position for inline layout */
  iconPosition?: 'left' | 'right';
}

const tone = {
  primary: {
    solid: 'bg-primary-600 hover:bg-primary-700 text-white',
    soft: 'bg-primary-500/15 hover:bg-primary-500/20 text-primary-200 border border-primary-500/30',
    outline: 'border border-primary-600 text-primary-200 hover:bg-primary-600/10'
  },
  secondary: {
    solid: 'bg-secondary-600 hover:bg-secondary-700 text-white',
    soft: 'bg-secondary-900/50 hover:bg-secondary-800/50 text-secondary-200 border border-secondary-700/50',
    outline: 'border border-secondary-600 text-secondary-200 hover:bg-secondary-700/30'
  },
  success: {
    solid: 'bg-success-600 hover:bg-success-700 text-white',
    soft: 'bg-green-500/15 hover:bg-green-500/20 text-green-200 border border-green-500/30',
    outline: 'border border-green-600 text-green-200 hover:bg-green-600/10'
  },
  danger: {
    solid: 'bg-danger-600 hover:bg-danger-700 text-white',
    soft: 'bg-red-500/15 hover:bg-red-500/20 text-red-200 border border-red-500/30',
    outline: 'border border-red-600 text-red-200 hover:bg-red-600/10'
  },
  warning: {
    solid: 'bg-warning-600 hover:bg-warning-700 text-white',
    soft: 'bg-yellow-500/15 hover:bg-yellow-500/20 text-yellow-900 border border-yellow-500/30',
    outline: 'border border-yellow-600 text-yellow-300 hover:bg-yellow-600/10'
  }
} as const;

const sizeMap = {
  sm: {
    inline: 'text-xs h-8 px-3',
    tile: 'text-xs p-3'
  },
  md: {
    inline: 'text-sm h-9 px-3.5',
    tile: 'text-sm p-4'
  },
  lg: {
    inline: 'text-base h-11 px-4',
    tile: 'text-base p-5'
  }
} as const;

const iconSize = {
  sm: 'text-base',
  md: 'text-xl',
  lg: 'text-2xl'
} as const;

const ActionButton: React.FC<ActionButtonProps> = ({
  onClick,
  color = 'secondary',
  label,
  icon,
  size = 'md',
  disabled = false,
  variant = 'soft',
  layout = 'tile',
  sublabel,
  fullWidth,
  loading = false,
  iconPosition = 'left'
}) => {
  const baseCommon = [
    'rounded-xl',
    'transition-all',
    'focus:outline-none',
    'focus-visible:ring-2',
    'focus-visible:ring-primary-500',
    'focus-visible:ring-offset-0',
    'disabled:cursor-not-allowed',
    'select-none',
    'shadow-sm',
  ].join(' ');

  const toneCls = tone[color][variant];
  const sizeCls = sizeMap[size][layout];
  const widthCls = fullWidth ? 'w-full' : '';

  if (layout === 'inline') {
    return (
      <button
        type="button"
        onClick={disabled || loading ? undefined : onClick}
        disabled={disabled || loading}
        aria-disabled={disabled || loading}
        aria-busy={loading}
        className={`${baseCommon} ${toneCls} ${sizeCls} ${widthCls} inline-flex items-center justify-center gap-2`}
        title={label}
      >
        {iconPosition === 'left' && (
          loading ? (
            <i className={`fa-solid fa-circle-notch animate-spin`} aria-hidden="true"/>
          ) : (
            <i className={`${icon}`} aria-hidden="true"/>
          )
        )}
        <span className="font-medium">{label}</span>
        {iconPosition === 'right' && (
          loading ? (
            <i className={`fa-solid fa-circle-notch animate-spin`} aria-hidden="true"/>
          ) : (
            <i className={`${icon}`} aria-hidden="true"/>
          )
        )}
      </button>
    );
  }

  // Tile layout: bigger target, stacked icon + labels
  return (
    <button
      type="button"
      onClick={disabled || loading ? undefined : onClick}
      disabled={disabled || loading}
      aria-disabled={disabled || loading}
      aria-busy={loading}
      className={`${baseCommon} ${toneCls} ${sizeCls} ${widthCls} flex items-center gap-3 text-left`}
      title={label}
    >
      <div className={`shrink-0 ${iconSize[size]} ${loading ? 'opacity-75' : ''}`}>
        {loading ? (
          <i className={`fa-solid fa-circle-notch animate-spin`} aria-hidden="true"/>
        ) : (
          <i className={`${icon}`} aria-hidden="true"/>
        )}
      </div>
      <div className="min-w-0">
        <div className="font-semibold text-white truncate">{label}</div>
        {sublabel && (
          <div className="text-xs text-secondary-300 truncate">{sublabel}</div>
        )}
      </div>
    </button>
  );
};

export default ActionButton;
