import React, { useState, useRef, useEffect, useMemo } from 'react';
import { createPortal } from 'react-dom';

export interface SelectOption {
  value: string;
  label: string;
  icon?: string;
  description?: string;
  disabled?: boolean;
  image?: string;
}

export interface CustomSelectProps {
  options: SelectOption[];
  value: string;
  onChange: (value: string) => void;
  placeholder?: string;
  searchable?: boolean;
  disabled?: boolean;
  className?: string;
  size?: 'sm' | 'md' | 'lg';
  variant?: 'filled' | 'outlined';
  onSearchChange?: (query: string) => void;
  onOpen?: () => void;
  loading?: boolean;
  emptyMessage?: string;
}

const CustomSelect: React.FC<CustomSelectProps> = ({
  options,
  value,
  onChange,
  placeholder = 'Select an option...',
  searchable = false,
  disabled = false,
  className = '',
  size = 'md',
  onSearchChange,
  onOpen,
  loading = false,
  emptyMessage = 'No options found'
}) => {
  const [isOpen, setIsOpen] = useState(false);
  const [searchQuery, setSearchQuery] = useState('');
  const [highlightedIndex, setHighlightedIndex] = useState(-1);
  const [dropdownStyle, setDropdownStyle] = useState<React.CSSProperties>({});
  const [activeTheme, setActiveTheme] = useState('default');
  const [lastKnownSelected, setLastKnownSelected] = useState<SelectOption | null>(null);
  const selectRef = useRef<HTMLDivElement>(null);
  const dropdownRef = useRef<HTMLDivElement>(null);
  const inputRef = useRef<HTMLInputElement>(null);
  const searchChangeRef = useRef<((query: string) => void) | undefined>(onSearchChange);

  useEffect(() => {
    searchChangeRef.current = onSearchChange;
  }, [onSearchChange]);

  const selectedOption = options.find((option) => option.value === value);

  useEffect(() => {
    if (selectedOption) {
      setLastKnownSelected(selectedOption);
      return;
    }
    if (!value) {
      setLastKnownSelected(null);
    }
  }, [selectedOption, value]);

  const displayOption = selectedOption || (lastKnownSelected?.value === value ? lastKnownSelected : null);

  const sizeClasses = {
    sm: 'h-[30px] px-2.5 text-xs',
    md: 'h-[36px] px-3 text-sm',
    lg: 'h-[42px] px-4 text-base'
  };

  const optionSizeClasses = size === 'sm' ? 'px-3 py-2 text-xs' : size === 'lg' ? 'px-4 py-3 text-base' : 'px-4 py-2.5 text-sm';
  const searchInputClass = size === 'sm' ? 'px-2.5 py-1.5 text-xs' : 'px-3 py-2 text-sm';

  const shouldFilterLocally = searchable && !onSearchChange;
  const filteredOptions = useMemo(() => {
    if (!shouldFilterLocally) return options;
    const query = searchQuery.toLowerCase();
    return options.filter((option) => {
      const label = (option.label || '').toLowerCase();
      const desc = (option.description || '').toLowerCase();
      return label.includes(query) || desc.includes(query);
    });
  }, [options, searchQuery, shouldFilterLocally]);

  useEffect(() => {
    const themeNode = selectRef.current?.closest('[class*="theme-"]');
    if (!themeNode) return;
    const classList = Array.from(themeNode.classList);
    const foundThemeClass = classList.find((cls) =>
      /^theme-(default|premium|emerald|sunset|crimson|ocean)$/.test(cls)
    );
    if (foundThemeClass) {
      setActiveTheme(foundThemeClass.replace('theme-', ''));
    }
  }, [isOpen]);

  useEffect(() => {
    if (!isOpen || !searchable || !searchChangeRef.current) return;
    searchChangeRef.current(searchQuery);
  }, [isOpen, searchable, searchQuery]);

  useEffect(() => {
    const handleKeyDown = (e: KeyboardEvent) => {
      if (!isOpen) return;
      switch (e.key) {
        case 'ArrowDown':
          e.preventDefault();
          setHighlightedIndex((prev) => (prev < filteredOptions.length - 1 ? prev + 1 : 0));
          break;
        case 'ArrowUp':
          e.preventDefault();
          setHighlightedIndex((prev) => (prev > 0 ? prev - 1 : filteredOptions.length - 1));
          break;
        case 'Enter':
          e.preventDefault();
          if (highlightedIndex >= 0 && filteredOptions[highlightedIndex]) {
            handleSelect(filteredOptions[highlightedIndex].value);
          }
          break;
        case 'Escape':
          e.preventDefault();
          setIsOpen(false);
          setSearchQuery('');
          setHighlightedIndex(-1);
          break;
      }
    };

    if (isOpen) {
      document.addEventListener('keydown', handleKeyDown);
      return () => document.removeEventListener('keydown', handleKeyDown);
    }
  }, [filteredOptions, highlightedIndex, isOpen]);

  useEffect(() => {
    const handleClickOutside = (event: MouseEvent) => {
      const target = event.target as Node;
      const clickedInsideSelect = !!selectRef.current?.contains(target);
      const clickedInsideDropdown = !!dropdownRef.current?.contains(target);
      if (!clickedInsideSelect && !clickedInsideDropdown) {
        setIsOpen(false);
        setSearchQuery('');
        setHighlightedIndex(-1);
      }
    };

    if (isOpen) {
      document.addEventListener('mousedown', handleClickOutside);
      return () => document.removeEventListener('mousedown', handleClickOutside);
    }
  }, [isOpen]);

  useEffect(() => {
    if (isOpen && searchable && inputRef.current) {
      window.setTimeout(() => inputRef.current?.focus(), 10);
    }
  }, [isOpen, searchable]);

  const handleSelect = (selectedValue: string) => {
    onChange(selectedValue);
    setIsOpen(false);
    setSearchQuery('');
    setHighlightedIndex(-1);
  };

  const handleToggle = () => {
    if (disabled) return;
    if (!isOpen) {
      if (selectRef.current) {
        const rect = selectRef.current.getBoundingClientRect();
        setDropdownStyle({
          position: 'fixed',
          top: rect.bottom + 4,
          left: rect.left,
          width: Math.max(rect.width, 200),
          maxWidth: '460px',
          zIndex: 9999
        });
      }
      setSearchQuery('');
      setHighlightedIndex(-1);
      onOpen?.();
      setIsOpen(true);
      return;
    }
    setIsOpen(false);
    setSearchQuery('');
    setHighlightedIndex(-1);
  };

  return (
    <div ref={selectRef} className={`relative ${className}`} data-no-translate>
      <button
        type="button"
        onMouseDown={(event) => event.stopPropagation()}
        onClick={(event) => {
          event.stopPropagation();
          handleToggle();
        }}
        disabled={disabled}
        className={`
          w-full flex items-center justify-between rounded transition-colors duration-150
          bg-[#252a32] border border-[#2f333d] text-white hover:bg-[#2a2e36]
          focus:outline-none focus:ring-0 focus-visible:outline-none focus-visible:ring-0 focus-visible:border-[#2f333d]
          active:outline-none active:ring-0
          ${sizeClasses[size]}
          ${disabled ? 'opacity-50 cursor-not-allowed' : 'cursor-pointer'}
        `}
      >
        <div className="flex items-center min-w-0 flex-1">
          {displayOption?.image ? (
            <img src={displayOption.image} alt={displayOption.label} className="w-4 h-4 rounded-sm object-contain mr-2" />
          ) : displayOption?.icon ? (
            <i className={`${displayOption.icon} mr-2 text-[#6b7280]`}></i>
          ) : null}
          <span className={`truncate ${displayOption ? 'text-white' : 'text-[#6b7280]'}`}>
            {displayOption?.label || placeholder}
          </span>
        </div>
        <i className={`fas fa-chevron-down ml-2 text-[#6b7280] transition-transform duration-200 ${isOpen ? 'rotate-180' : ''}`}></i>
      </button>

      {isOpen && createPortal(
        <div ref={dropdownRef} className={`theme-global theme-scope theme-${activeTheme}`} data-select-dropdown data-no-translate>
          <div
            className="rounded shadow-xl max-h-60 overflow-hidden bg-[#1e2128] border border-[#2f333d]"
            onMouseDown={(event) => event.stopPropagation()}
            onClick={(event) => event.stopPropagation()}
            style={dropdownStyle}
          >
            {searchable && (
              <div className="p-2 border-b border-[#2f333d]">
                <input
                  ref={inputRef}
                  type="text"
                  value={searchQuery}
                  onChange={(e) => setSearchQuery(e.target.value)}
                  onKeyDown={(e) => {
                    if (e.key === 'ArrowDown' || e.key === 'ArrowUp' || e.key === 'Enter') {
                      e.stopPropagation();
                    }
                  }}
                  placeholder="Search..."
                  className={`w-full rounded bg-[#252a32] border border-[#2f333d] text-white placeholder-[#6b7280] focus:outline-none focus:ring-0 focus-visible:outline-none focus-visible:ring-0 focus:border-[#2f333d] ${searchInputClass}`}
                />
              </div>
            )}

            <div className="max-h-52 overflow-y-auto custom-scrollbar">
              {loading ? (
                <div className="px-4 py-3 text-sm text-[#9ca3af]">Loading...</div>
              ) : filteredOptions.length === 0 ? (
                <div className="px-4 py-3 text-sm text-[#6b7280]">{emptyMessage}</div>
              ) : (
                filteredOptions.map((option, index) => (
                  <button
                    key={option.value}
                    type="button"
                    onMouseDown={(event) => event.stopPropagation()}
                    onClick={(event) => {
                      event.stopPropagation();
                      if (!option.disabled) {
                        handleSelect(option.value);
                      }
                    }}
                    disabled={option.disabled}
                    onMouseEnter={() => setHighlightedIndex(index)}
                    className={`
                      w-full flex items-center text-left transition-colors duration-150
                      focus:outline-none focus:ring-0 focus-visible:outline-none focus-visible:ring-0
                      ${optionSizeClasses}
                      ${option.disabled ? 'opacity-50 cursor-not-allowed' : 'cursor-pointer hover:bg-[#2f333d]'}
                      ${option.value === value ? 'bg-white/10 text-white' : highlightedIndex === index ? 'bg-[#2f333d] text-white' : 'text-[#9ca3af]'}
                    `}
                  >
                    {option.image ? (
                      <img src={option.image} alt={option.label} className="w-4 h-4 rounded-sm object-contain mr-2.5 shrink-0" />
                    ) : option.icon ? (
                      <i className={`${option.icon} mr-2.5 w-4 text-center text-[#6b7280] shrink-0`}></i>
                    ) : null}
                    <div className="flex-1 min-w-0">
                      <div className="font-medium truncate">{option.label}</div>
                      {option.description && (
                        <div className="text-[11px] mt-0.5 text-[#9ca3af] truncate">{option.description}</div>
                      )}
                    </div>
                    {option.value === value && <i className="fas fa-check ml-2 text-white text-xs"></i>}
                  </button>
                ))
              )}
            </div>
          </div>
        </div>,
        document.body
      )}
    </div>
  );
};

export default CustomSelect;
