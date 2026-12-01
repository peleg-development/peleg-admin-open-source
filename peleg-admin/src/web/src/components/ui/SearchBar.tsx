import React, { useState, useRef, useEffect } from 'react';
import { useNavigate } from 'react-router-dom';
import { useSearch, SearchResult } from '../../contexts/SearchContext';

interface SearchBarProps {
  className?: string;
  placeholder?: string;
}

const SearchBar: React.FC<SearchBarProps> = ({
  className = '',
  placeholder = 'Search...',
}) => {
  const navigate = useNavigate();
  const { searchQuery, setSearchQuery, searchResults, performSearch, isSearchOpen, setIsSearchOpen, clearSearch } = useSearch();
  const [highlightedIndex, setHighlightedIndex] = useState(-1);
  const searchRef = useRef<HTMLDivElement>(null);
  const inputRef = useRef<HTMLInputElement>(null);

  const handleSearchChange = (e: React.ChangeEvent<HTMLInputElement>) => {
    const query = e.target.value;
    setSearchQuery(query);
    performSearch(query);
    setIsSearchOpen(true);
    setHighlightedIndex(-1);
  };

  useEffect(() => {
    const handleKeyDown = (e: KeyboardEvent) => {
      if (!isSearchOpen || searchResults.length === 0) return;
      switch (e.key) {
        case 'ArrowDown':
          e.preventDefault();
          setHighlightedIndex(prev => prev < searchResults.length - 1 ? prev + 1 : 0);
          break;
        case 'ArrowUp':
          e.preventDefault();
          setHighlightedIndex(prev => prev > 0 ? prev - 1 : searchResults.length - 1);
          break;
        case 'Enter':
          e.preventDefault();
          const result = searchResults[highlightedIndex >= 0 ? highlightedIndex : 0];
          if (result) handleResultClick(result);
          break;
        case 'Escape':
          clearSearch();
          inputRef.current?.blur();
          break;
      }
    };
    document.addEventListener('keydown', handleKeyDown);
    return () => document.removeEventListener('keydown', handleKeyDown);
  }, [isSearchOpen, highlightedIndex, searchResults, clearSearch]);

  useEffect(() => {
    const handleClickOutside = (event: MouseEvent) => {
      if (searchRef.current && !searchRef.current.contains(event.target as Node)) {
        setIsSearchOpen(false);
      }
    };
    document.addEventListener('mousedown', handleClickOutside);
    return () => document.removeEventListener('mousedown', handleClickOutside);
  }, [setIsSearchOpen]);

  const groupedResults = searchResults.reduce((acc, result) => {
    if (!acc[result.category]) acc[result.category] = [];
    acc[result.category].push(result);
    return acc;
  }, {} as Record<string, SearchResult[]>);

  const handleResultClick = (result: SearchResult) => {
    navigate(result.path);
    clearSearch();
  };

  return (
    <div ref={searchRef} className={`relative ${className}`}>
      <div className="relative">
        <i className="fa-solid fa-search absolute left-3 top-1/2 -translate-y-1/2 text-[11px] text-[#6b7280]" />
        <input
          ref={inputRef}
          type="text"
          data-search-input="true"
          value={searchQuery}
          onChange={handleSearchChange}
          onFocus={() => searchQuery.trim() && setIsSearchOpen(true)}
          placeholder={placeholder}
          className="search-input w-full pl-8 pr-7 py-1.5 text-[13px] rounded bg-[#1e2128] border border-[#2f333d] text-white placeholder:text-[#6b7280] outline-none focus:border-[#2f333d] transition-colors"
        />
        {searchQuery && (
          <button
            onClick={clearSearch}
            className="absolute right-2 top-1/2 -translate-y-1/2 w-4 h-4 flex items-center justify-center text-[#6b7280] hover:text-[#9ca3af] transition-colors"
          >
            <i className="fa-solid fa-times text-[10px]" />
          </button>
        )}
      </div>

      {isSearchOpen && searchQuery.trim() && (
        <div className="absolute z-50 w-80 mt-1 rounded border border-[#3d424d] bg-[#1e2128] shadow-xl overflow-hidden">
          {searchResults.length === 0 ? (
            <div className="px-3 py-6 text-center text-[#6b7280] text-[13px]">
              No results
            </div>
          ) : (
            <div className="max-h-72 overflow-y-auto custom-scrollbar">
              {Object.entries(groupedResults).map(([category, results]) => (
                <div key={category}>
                  <div className="px-3 py-1.5 bg-white/[0.02] text-[10px] uppercase tracking-wider text-[#6b7280]">
                    {category}
                  </div>
                  {results.map((result) => {
                    const globalIndex = searchResults.findIndex(r => r.id === result.id);
                    const isHighlighted = highlightedIndex === globalIndex;
                    return (
                      <button
                        key={result.id}
                        onClick={() => handleResultClick(result)}
                        onMouseEnter={() => setHighlightedIndex(globalIndex)}
                        className={`w-full flex items-center gap-2 px-3 py-2 text-left border-b border-[#2f333d] last:border-0 transition-colors ${
                          isHighlighted ? 'bg-[#2a2e36]' : ''
                        }`}
                      >
                        <i className={`${result.icon} text-[12px] w-4 text-center text-[#6b7280]`} />
                        <span className="text-[13px] text-[#d1d5db]">{result.title}</span>
                      </button>
                    );
                  })}
                </div>
              ))}
            </div>
          )}
        </div>
      )}
    </div>
  );
};

export default SearchBar;
