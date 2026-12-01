import React, { createContext, useContext, useState, ReactNode } from 'react';

export interface SearchResult {
  id: string;
  title: string;
  description: string;
  category: string;
  path: string;
  icon: string;
  keywords: string[];
}

interface SearchContextType {
  searchQuery: string;
  setSearchQuery: (query: string) => void;
  searchResults: SearchResult[];
  isSearchOpen: boolean;
  setIsSearchOpen: (open: boolean) => void;
  performSearch: (query: string) => SearchResult[];
  clearSearch: () => void;
}

const SearchContext = createContext<SearchContextType | undefined>(undefined);

// Define all searchable items
const searchableItems: SearchResult[] = [
  // Self Options
  { id: 'noclip', title: 'NoClip', description: 'Toggle noclip mode', category: 'Self Options', path: '/selfoptions', icon: 'fas fa-ghost', keywords: ['noclip', 'fly', 'ghost', 'no clip', 'no-clip'] },
  { id: 'godmode', title: 'God Mode', description: 'Toggle invincibility', category: 'Self Options', path: '/selfoptions', icon: 'fas fa-shield-alt', keywords: ['god', 'godmode', 'invincible', 'immortal'] },
  { id: 'invisible', title: 'Invisible', description: 'Toggle invisibility', category: 'Self Options', path: '/selfoptions', icon: 'fas fa-eye-slash', keywords: ['invisible', 'hidden', 'stealth'] },
  { id: 'superjump', title: 'Super Jump', description: 'Toggle super jump ability', category: 'Self Options', path: '/selfoptions', icon: 'fas fa-arrow-up', keywords: ['jump', 'superjump', 'high jump'] },
  { id: 'teleport', title: 'Teleport', description: 'Teleport to coordinates or waypoint', category: 'Self Options', path: '/selfoptions', icon: 'fas fa-location-arrow', keywords: ['teleport', 'tp', 'goto', 'move'] },
  { id: 'vehicle', title: 'Vehicle Spawner', description: 'Spawn and manage vehicles', category: 'Self Options', path: '/selfoptions', icon: 'fas fa-car', keywords: ['vehicle', 'car', 'spawn', 'vehicle spawner'] },
  
  // Player Management
  { id: 'players', title: 'Player Management', description: 'Manage online players', category: 'Players', path: '/players', icon: 'fas fa-users', keywords: ['players', 'users', 'online', 'player list'] },
  { id: 'kick', title: 'Kick Player', description: 'Kick a player from the server', category: 'Players', path: '/players', icon: 'fas fa-boot', keywords: ['kick', 'disconnect', 'remove player'] },
  { id: 'ban', title: 'Ban Player', description: 'Ban a player from the server', category: 'Players', path: '/players', icon: 'fas fa-ban', keywords: ['ban', 'permanent', 'block'] },
  { id: 'warn', title: 'Warn Player', description: 'Send a warning to a player', category: 'Players', path: '/players', icon: 'fas fa-exclamation-triangle', keywords: ['warn', 'warning', 'caution'] },
  { id: 'spectate', title: 'Spectate Player', description: 'Spectate a player', category: 'Players', path: '/players', icon: 'fas fa-eye', keywords: ['spectate', 'watch', 'observe'] },
  { id: 'player-view', title: 'Player View', description: 'Monitor player screens in real-time', category: 'Players', path: '/player-view', icon: 'fas fa-eye', keywords: ['player view', 'monitor', 'screen', 'live view', 'real-time'] },
  { id: 'bring', title: 'Bring Player', description: 'Bring a player to your location', category: 'Players', path: '/players', icon: 'fas fa-hand-point-down', keywords: ['bring', 'teleport to me', 'summon'] },
  { id: 'goto', title: 'Go to Player', description: 'Teleport to a player', category: 'Players', path: '/players', icon: 'fas fa-hand-point-up', keywords: ['goto', 'go to', 'teleport to player'] },
  
  // Admin Management
  { id: 'admin-management', title: 'Admin Management', description: 'Manage admin permissions and roles', category: 'Administration', path: '/admin-management', icon: 'fas fa-user-shield', keywords: ['admin', 'permissions', 'roles', 'management'] },
  { id: 'permissions', title: 'Permissions', description: 'Manage user permissions', category: 'Administration', path: '/admin-management', icon: 'fas fa-key', keywords: ['permissions', 'access', 'rights', 'privileges'] },
  
  // Logs & History
  { id: 'logs', title: 'Admin Logs', description: 'View admin action history', category: 'Logs', path: '/logs', icon: 'fas fa-history', keywords: ['logs', 'history', 'actions', 'audit'] },
  { id: 'bans', title: 'Ban History', description: 'View and manage bans', category: 'Bans', path: '/bans', icon: 'fas fa-gavel', keywords: ['bans', 'banned', 'ban history', 'unban'] },
  
  // Dashboard
  { id: 'dashboard', title: 'Dashboard', description: 'Main admin dashboard', category: 'Main', path: '/', icon: 'fas fa-home', keywords: ['dashboard', 'home', 'main', 'overview'] },
  
  // Commands
  { id: 'noclip-cmd', title: '/noclip', description: 'Toggle noclip mode command', category: 'Commands', path: '/selfoptions', icon: 'fas fa-terminal', keywords: ['noclip', 'command', 'cmd', '/noclip'] },
  { id: 'spec-cmd', title: '/spec', description: 'Spectate player command', category: 'Commands', path: '/players', icon: 'fas fa-terminal', keywords: ['spec', 'spectate', 'command', '/spec'] },
  { id: 'goto-cmd', title: '/goto', description: 'Go to player command', category: 'Commands', path: '/players', icon: 'fas fa-terminal', keywords: ['goto', 'teleport', 'command', '/goto'] },
  { id: 'bring-cmd', title: '/bring', description: 'Bring player command', category: 'Commands', path: '/players', icon: 'fas fa-terminal', keywords: ['bring', 'summon', 'command', '/bring'] },
  { id: 'tpm-cmd', title: '/tpm', description: 'Teleport to marker command', category: 'Commands', path: '/selfoptions', icon: 'fas fa-terminal', keywords: ['tpm', 'teleport', 'marker', 'command', '/tpm'] },
];

export const SearchProvider: React.FC<{ children: ReactNode }> = ({ children }) => {
  const [searchQuery, setSearchQuery] = useState('');
  const [searchResults, setSearchResults] = useState<SearchResult[]>([]);
  const [isSearchOpen, setIsSearchOpen] = useState(false);

  const performSearch = (query: string): SearchResult[] => {
    if (!query.trim()) return [];
    
    const lowerQuery = query.toLowerCase();
    const results = searchableItems.filter(item => {
      // Check title, description, and keywords
      const titleMatch = item.title.toLowerCase().includes(lowerQuery);
      const descMatch = item.description.toLowerCase().includes(lowerQuery);
      const keywordMatch = item.keywords.some(keyword => 
        keyword.toLowerCase().includes(lowerQuery)
      );
      
      return titleMatch || descMatch || keywordMatch;
    });

    // Sort by relevance (exact matches first, then partial matches)
    const sortedResults = results.sort((a, b) => {
      const aTitleExact = a.title.toLowerCase() === lowerQuery;
      const bTitleExact = b.title.toLowerCase() === lowerQuery;
      
      if (aTitleExact && !bTitleExact) return -1;
      if (!aTitleExact && bTitleExact) return 1;
      
      return a.title.localeCompare(b.title);
    });

    setSearchResults(sortedResults);
    return sortedResults;
  };

  const clearSearch = () => {
    setSearchQuery('');
    setSearchResults([]);
    setIsSearchOpen(false);
  };

  return (
    <SearchContext.Provider value={{
      searchQuery,
      setSearchQuery,
      searchResults,
      isSearchOpen,
      setIsSearchOpen,
      performSearch,
      clearSearch,
    }}>
      {children}
    </SearchContext.Provider>
  );
};

export const useSearch = () => {
  const context = useContext(SearchContext);
  if (context === undefined) {
    throw new Error('useSearch must be used within a SearchProvider');
  }
  return context;
}; 