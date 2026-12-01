import { useEffect, useMemo, useRef } from 'react';
import { Link, useLocation } from 'react-router-dom';
import { CustomAdminPage } from '../../types/ui';

interface SidebarProps {
  sidebarOpen: boolean;
  setSidebarOpen: (open: boolean) => void;
  sidebarMinimized?: boolean;
  setSidebarMinimized?: (minimized: boolean) => void;
  customPages?: CustomAdminPage[];
}

interface SidebarNavItem {
  name: string;
  href: string;
  icon: string;
}

const navItems: SidebarNavItem[] = [
  { name: 'Dashboard', href: '/', icon: 'fa-solid fa-house' },
  { name: 'Players', href: '/players', icon: 'fa-solid fa-users' },
  { name: 'Player View', href: '/player-view', icon: 'fa-solid fa-eye' },
  { name: 'Reports', href: '/reports', icon: 'fa-solid fa-flag' },
  { name: 'Logs', href: '/logs', icon: 'fa-solid fa-file-lines' },
  { name: 'Bans', href: '/bans', icon: 'fa-solid fa-ban' },
  { name: 'Console', href: '/console', icon: 'fa-solid fa-terminal' },
  { name: 'Admins', href: '/admin-management', icon: 'fa-solid fa-user-shield' },
  { name: 'Self Options', href: '/selfoptions', icon: 'fa-solid fa-sliders' },
];

const Sidebar = ({ 
  sidebarOpen, 
  setSidebarOpen, 
  sidebarMinimized = false, 
  setSidebarMinimized,
  customPages = [],
}: SidebarProps) => {
  const location = useLocation();
  const hoverTimeoutRef = useRef<NodeJS.Timeout | null>(null);
  const combinedNavItems = useMemo(() => {
    const dynamicItems: SidebarNavItem[] = [...customPages]
      .sort((a, b) => {
        if (a.order === b.order) {
          return a.label.localeCompare(b.label);
        }
        return a.order - b.order;
      })
      .map((page) => ({
        name: page.label,
        href: page.route,
        icon: page.icon || 'fa-solid fa-puzzle-piece'
      }));

    return [...navItems, ...dynamicItems];
  }, [customPages]);

  const handleMouseEnter = () => {
    if (sidebarMinimized && setSidebarMinimized) {
      if (hoverTimeoutRef.current) clearTimeout(hoverTimeoutRef.current);
      hoverTimeoutRef.current = setTimeout(() => setSidebarMinimized(false), 150);
    }
  };

  const handleMouseLeave = () => {
    if (setSidebarMinimized) {
      if (hoverTimeoutRef.current) clearTimeout(hoverTimeoutRef.current);
      setSidebarMinimized(true);
    }
  };

  useEffect(() => {
    return () => {
      if (hoverTimeoutRef.current) clearTimeout(hoverTimeoutRef.current);
    };
  }, []);

  useEffect(() => {
    const handleClickOutside = (event: MouseEvent) => {
      if (sidebarOpen && (event.target as HTMLElement).closest('#sidebar') === null) {
        setSidebarOpen(false);
      }
    };
    document.addEventListener('mousedown', handleClickOutside);
    return () => document.removeEventListener('mousedown', handleClickOutside);
  }, [sidebarOpen, setSidebarOpen]);

  return (
    <>
      {sidebarOpen && (
        <div
          className="fixed inset-0 z-40 bg-black/60 backdrop-blur-sm lg:hidden"
          onClick={() => setSidebarOpen(false)}
        />
      )}

      <aside
        id="sidebar"
        className={`
          fixed lg:static inset-y-0 left-0 z-50
          flex flex-col
          bg-[#16181e]
          border-r border-[#252830]
          transition-all duration-200 ease-out
          ${sidebarMinimized ? 'w-16' : 'w-52'}
          ${sidebarOpen ? 'translate-x-0' : '-translate-x-full lg:translate-x-0'}
        `}
        onMouseEnter={handleMouseEnter}
        onMouseLeave={handleMouseLeave}
      >
        {/* Logo */}
        <div className={`flex items-center h-14 shrink-0 border-b border-[#252830] ${sidebarMinimized ? 'justify-center' : 'px-4 gap-2.5'}`}>
          <img 
            src="nui://peleg-admin/src/web/build/logo.png" 
            alt="Logo" 
            className="w-7 h-7 rounded"
          />
          {!sidebarMinimized && (
            <span className="text-[13px] font-semibold text-white tracking-tight">Admin Panel</span>
          )}
        </div>

        {/* Nav */}
        <nav className="flex-1 px-2 py-3 overflow-y-auto no-scrollbar">
          <div className="space-y-0.5">
            {combinedNavItems.map((item) => {
              const isActive = location.pathname === item.href;
              return (
                <Link
                  key={item.href}
                  to={item.href}
                  className={`
                    relative flex items-center gap-3 px-3 h-9 rounded-md transition-all duration-150
                    ${sidebarMinimized ? 'justify-center' : ''}
                    ${isActive 
                      ? 'bg-[#2a2e36] text-white' 
                      : 'text-[#6b7280] hover:text-[#d1d5db] hover:bg-[#1a1d22]'
                    }
                  `}
                  title={sidebarMinimized ? item.name : undefined}
                >
                  <i className={`${item.icon} text-[13px] w-4 text-center ${isActive ? 'text-white' : ''}`} />
                  {!sidebarMinimized && (
                    <span className="text-[13px] font-medium">{item.name}</span>
                  )}
                </Link>
              );
            })}
          </div>
        </nav>
      </aside>
    </>
  );
};

export default Sidebar;
