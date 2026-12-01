import React, { useState, useEffect } from 'react';
import useNuiEvent from '../useNuiEvent';
import CustomSelect, { SelectOption } from '../components/ui/CustomSelect';

interface AdminGroup {
  id: number;
  name: string;
  color: string;
  permissions: string[];
  frameworkGroup?: string;
  adminCount: number;
}

interface Admin {
  id: number;
  name: string;
  identifier: string;
  username?: string;
  hasPassword?: boolean;
  identifiers?: {
    steam?: string;
    discord?: string;
    license: string;
  };
  group: AdminGroup;
  addedBy: string;
  addedDate: string;
  lastActive: string;
  reportCount: number;
  banCount: number;
  warnCount: number;
  isOnline: boolean;
}

interface Permission {
  id: string;
  name: string;
  category: 'basic' | 'player_management' | 'vehicle_management' | 'inventory_management' | 'punishment_system' | 'report_management' | 'server_management' | 'admin_management' | 'development';
}

const tabOptions: SelectOption[] = [
  { value: 'groups', label: 'Groups', icon: 'fas fa-layer-group' },
  { value: 'admins', label: 'Admins', icon: 'fas fa-users' },
];

const colorOptions = [
  { value: '#ef4444', label: 'Red' },
  { value: '#f97316', label: 'Orange' },
  { value: '#eab308', label: 'Yellow' },
  { value: '#22c55e', label: 'Green' },
  { value: '#3b82f6', label: 'Blue' },
  { value: '#8b5cf6', label: 'Purple' },
  { value: '#ec4899', label: 'Pink' },
];

const namedGroupColors: Record<string, string> = {
  primary: '#3b82f6',
  default: '#3b82f6',
  attention: '#f97316',
  success: '#22c55e',
  warning: '#eab308',
  danger: '#ef4444',
  error: '#ef4444',
  info: '#06b6d4',
  purple: '#8b5cf6'
};

const resolveGroupColor = (rawColor: unknown): string => {
  const value = String(rawColor || '').trim();
  if (!value) return '#3b82f6';
  const lowered = value.toLowerCase();

  if (/^#[0-9a-f]{3}$/i.test(value)) {
    return `#${value[1]}${value[1]}${value[2]}${value[2]}${value[3]}${value[3]}`;
  }
  if (/^#[0-9a-f]{6}$/i.test(value)) return value;
  if (/^[0-9a-f]{6}$/i.test(value)) return `#${value}`;
  if (namedGroupColors[lowered]) return namedGroupColors[lowered];

  return '#3b82f6';
};

const AdminManagement: React.FC = () => {
  const [groups, setGroups] = useState<AdminGroup[]>([]);
  const [selectedGroup, setSelectedGroup] = useState<AdminGroup | null>(null);
  const [showAddGroupModal, setShowAddGroupModal] = useState(false);
  const [showEditGroupModal, setShowEditGroupModal] = useState(false);
  const [showDeleteGroupModal, setShowDeleteGroupModal] = useState(false);
  const [newGroupName, setNewGroupName] = useState('');
  const [newGroupColor, setNewGroupColor] = useState('#3b82f6');
  const [newGroupFrameworkGroup, setNewGroupFrameworkGroup] = useState('');
  const [selectedPermissions, setSelectedPermissions] = useState<string[]>([]);
  const [editGroupPermissions, setEditGroupPermissions] = useState<string[]>([]);
  const [frameworkGroupOptions, setFrameworkGroupOptions] = useState<SelectOption[]>([]);

  const [admins, setAdmins] = useState<Admin[]>([]);
  const [selectedAdmin, setSelectedAdmin] = useState<Admin | null>(null);
  const [showAddAdminModal, setShowAddAdminModal] = useState(false);
  const [showEditAdminModal, setShowEditAdminModal] = useState(false);
  const [showRemoveAdminModal, setShowRemoveAdminModal] = useState(false);
  const [newAdminIdentifier, setNewAdminIdentifier] = useState('');
  const [newAdminGroup, setNewAdminGroup] = useState<number | null>(null);
  const [editAdminUsername, setEditAdminUsername] = useState('');
  const [editAdminPassword, setEditAdminPassword] = useState('');

  const [permissions, setPermissions] = useState<Permission[]>([]);
  const [myPermissions, setMyPermissions] = useState<string[]>([]);
  const [searchTerm, setSearchTerm] = useState('');
  const [activeTab, setActiveTab] = useState<'groups' | 'admins'>('groups');
  const canManageCredentials = myPermissions.includes('*') || myPermissions.includes('web.passwords');

  useEffect(() => {
    const handleKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        const hasOpenModals = showAddGroupModal || showEditGroupModal || showDeleteGroupModal || 
                             showAddAdminModal || showEditAdminModal || showRemoveAdminModal;
        if (hasOpenModals) {
          e.preventDefault();
          e.stopPropagation();
          if (showAddGroupModal) setShowAddGroupModal(false);
          else if (showEditGroupModal) setShowEditGroupModal(false);
          else if (showDeleteGroupModal) setShowDeleteGroupModal(false);
          else if (showAddAdminModal) setShowAddAdminModal(false);
          else if (showEditAdminModal) setShowEditAdminModal(false);
          else if (showRemoveAdminModal) setShowRemoveAdminModal(false);
        }
      }
    };
    window.addEventListener('keydown', handleKeyDown);
    return () => window.removeEventListener('keydown', handleKeyDown);
  }, [showAddGroupModal, showEditGroupModal, showDeleteGroupModal, showAddAdminModal, showEditAdminModal, showRemoveAdminModal]);

  const fetchPermissions = async () => {
    try {
      const response = await fetch('https://peleg-admin/getPermissions', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({}),
      });
      const data = await response.json();
      if (data.status === 'ok' && data.permissions) setPermissions(data.permissions);
    } catch (error) {
      console.error('Failed to fetch permissions:', error);
    }
  };

  const fetchMyPermissions = async () => {
    try {
      const resp = await fetch('https://peleg-admin/getMyPermissions', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify({})
      });
      const data = await resp.json().catch(() => null);
      if (data?.status === 'ok' && Array.isArray(data.permissions)) setMyPermissions(data.permissions);
    } catch {}
  };

  const fetchFrameworkPermissionGroups = async () => {
    try {
      const response = await fetch('https://peleg-admin/getFrameworkPermissionGroups', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify({})
      });
      const data = await response.json().catch(() => null);
      const rawGroups = Array.isArray(data?.groups) ? data.groups : [];
      const normalizedGroups = rawGroups
        .map((group: any) => String(group || '').trim())
        .filter((group: string, index: number, arr: string[]) => group.length > 0 && arr.indexOf(group) === index);

      setFrameworkGroupOptions(normalizedGroups.map((group: string) => ({
        value: group,
        label: group,
        icon: 'fa-solid fa-link'
      })));
    } catch {
      setFrameworkGroupOptions([]);
    }
  };

  useNuiEvent<{ permissions: Permission[] }>('updatePermissions', (data) => {
    if (data.permissions) setPermissions(data.permissions);
  });

  useNuiEvent<{ permissions: string[] }>('updateMyPermissions', (data) => {
    if (Array.isArray(data.permissions)) setMyPermissions(data.permissions);
  });

  useEffect(() => {
    fetchPermissions();
    fetchMyPermissions();
    fetchFrameworkPermissionGroups();
    
    fetch('https://peleg-admin/getAdminGroups', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
    })
    .then(response => response.json())
    .then(data => {
      const list = (data?.groups || (Array.isArray(data) ? data : [])) || [];
      if (Array.isArray(list)) {
        setGroups(list.map((group: any) => ({
          id: group.id,
          name: group.name,
          color: resolveGroupColor(group.color),
          permissions: group.permissions || [],
          frameworkGroup: String(group.frameworkGroup || group.framework_group || '').trim(),
          adminCount: 0
        })));
      }
    })
    .catch(console.error);
    
    fetch('https://peleg-admin/getAdminList', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
    })
    .then(response => response.json())
    .then(data => {
      if (Array.isArray(data)) {
        const adminList = data.map((admin: any) => ({
          id: admin.id || 0,
          name: admin.name || 'Unknown',
          identifier: admin.identifier,
          username: admin.username,
          hasPassword: !!admin.hasPassword,
          group: {
            id: admin.group?.id || 0,
            name: admin.level || admin.group?.name || 'Unknown',
            color: resolveGroupColor(admin.group?.color),
            permissions: admin.group?.permissions || [],
            adminCount: 0
          },
          addedBy: admin.addedBy || 'System',
          addedDate: admin.addedDate || new Date().toISOString(),
          lastActive: admin.lastActive || new Date().toISOString(),
          reportCount: admin.reportCount || 0,
          banCount: admin.banCount || 0,
          warnCount: admin.warnCount || 0,
          isOnline: admin.isOnline || false
        }));
        
        setAdmins(adminList);
        setGroups(prevGroups => {
          const updatedGroups = [...prevGroups];
          for (const group of updatedGroups) {
            group.adminCount = adminList.filter((admin: any) => admin.group.name === group.name).length;
          }
          return updatedGroups;
        });
      }
    })
    .catch(console.error);
  }, []);

  useEffect(() => {
    const handleAdminListUpdate = (event: CustomEvent) => {
      const adminList = event.detail.map((admin: any) => ({
        id: admin.id || 0,
        name: admin.name || 'Unknown',
        identifier: admin.identifier,
        username: admin.username,
        hasPassword: !!admin.hasPassword,
        group: {
          id: admin.group?.id || 0,
          name: admin.level || admin.group?.name || 'Unknown',
          color: resolveGroupColor(admin.group?.color),
          permissions: admin.group?.permissions || [],
          adminCount: 0
        },
        addedBy: admin.addedBy || 'System',
        addedDate: admin.addedDate || new Date().toISOString(),
        lastActive: admin.lastActive || new Date().toISOString(),
        reportCount: admin.reportCount || 0,
        banCount: admin.banCount || 0,
        warnCount: admin.warnCount || 0,
        isOnline: admin.isOnline || false
      }));
      
      setAdmins(adminList);
      setGroups(prevGroups => {
        const updatedGroups = [...prevGroups];
        for (const group of updatedGroups) {
          group.adminCount = adminList.filter((admin: any) => admin.group.name === group.name).length;
        }
        return updatedGroups;
      });
    };

    window.addEventListener('updateAdminList', handleAdminListUpdate as EventListener);
    return () => window.removeEventListener('updateAdminList', handleAdminListUpdate as EventListener);
  }, []);

  const formatTimeAgo = (isoString: string) => {
    const date = new Date(isoString);
    const now = new Date();
    const seconds = Math.floor((now.getTime() - date.getTime()) / 1000);
    if (seconds < 60) return `${seconds}s ago`;
    const minutes = Math.floor(seconds / 60);
    if (minutes < 60) return `${minutes}m ago`;
    const hours = Math.floor(minutes / 60);
    if (hours < 24) return `${hours}h ago`;
    return `${Math.floor(hours / 24)}d ago`;
  };

  useEffect(() => {
    if (selectedGroup) {
      setNewGroupName(selectedGroup.name);
      setNewGroupColor(selectedGroup.color);
      setNewGroupFrameworkGroup(String(selectedGroup.frameworkGroup || '').trim());
      setSelectedPermissions([...selectedGroup.permissions]);
      setEditGroupPermissions([...selectedGroup.permissions]);
    } else {
      setNewGroupName('');
      setNewGroupColor('#3b82f6');
      setNewGroupFrameworkGroup('');
      setSelectedPermissions([]);
      setEditGroupPermissions([]);
    }
  }, [selectedGroup]);

  const handleAddGroup = () => {
    if (!newGroupName) return;
    fetch('https://peleg-admin/createAdminGroup', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({
        name: newGroupName,
        permissions: selectedPermissions,
        color: newGroupColor,
        frameworkGroup: newGroupFrameworkGroup
      })
    })
    .then(() => fetch('https://peleg-admin/getAdminGroups', { method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }}))
    .then(r => r.json())
    .then(data => {
      const list = (data?.groups || (Array.isArray(data) ? data : [])) || [];
      if (Array.isArray(list)) {
        setGroups(list.map((group: any) => ({
          id: group.id,
          name: group.name,
          color: resolveGroupColor(group.color),
          permissions: group.permissions || [],
          frameworkGroup: String(group.frameworkGroup || group.framework_group || '').trim(),
          adminCount: 0
        })));
      }
    })
    .catch(console.error);
    setNewGroupName('');
    setNewGroupColor('#3b82f6');
    setNewGroupFrameworkGroup('');
    setSelectedPermissions([]);
    setShowAddGroupModal(false);
  };

  const handleEditGroup = () => {
    if (!selectedGroup) return;
    fetch('https://peleg-admin/editAdminGroup', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({
        groupId: selectedGroup.id,
        name: newGroupName,
        permissions: editGroupPermissions,
        color: newGroupColor,
        frameworkGroup: newGroupFrameworkGroup
      })
    })
    .then(() => fetch('https://peleg-admin/getAdminGroups', { method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }}))
    .then(r => r.json())
    .then(data => {
      const list = (data?.groups || (Array.isArray(data) ? data : [])) || [];
      if (Array.isArray(list)) {
        setGroups(list.map((group: any) => ({
          id: group.id,
          name: group.name,
          color: resolveGroupColor(group.color),
          permissions: group.permissions || [],
          frameworkGroup: String(group.frameworkGroup || group.framework_group || '').trim(),
          adminCount: 0
        })));
      }
    })
    .catch(console.error);
    setShowEditGroupModal(false);
  };

  const handleDeleteGroup = () => {
    if (!selectedGroup) return;
    fetch('https://peleg-admin/deleteAdminGroup', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({ groupId: selectedGroup.id })
    })
    .then(() => {
      setGroups(groups.filter(group => group.id !== selectedGroup.id));
    })
    .catch(console.error);
    setShowDeleteGroupModal(false);
  };

  const handleAddAdmin = () => {
    if (!newAdminIdentifier || !newAdminGroup) return;
    const group = groups.find(g => g.id === newAdminGroup);
    if (!group) return;
    fetch('https://peleg-admin/addAdmin', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({ identifier: newAdminIdentifier, level: group.name })
    })
    .then(() => fetch('https://peleg-admin/getAdminList', { method: 'POST', headers: { 'Content-Type': 'application/json; charset=UTF-8' }}))
    .then(r => r.json())
    .then(data => {
      if (Array.isArray(data)) {
        const adminList = data.map((admin: any) => ({
          id: admin.id || 0, name: admin.name || 'Unknown', identifier: admin.identifier, username: admin.username, hasPassword: !!admin.hasPassword,
          group: { id: 0, name: admin.level || 'Unknown', color: resolveGroupColor(admin.group?.color), permissions: [], adminCount: 0 },
          addedBy: admin.addedBy || 'System', addedDate: admin.addedDate || new Date().toISOString(), lastActive: admin.lastActive || new Date().toISOString(),
          reportCount: admin.reportCount || 0, banCount: admin.banCount || 0, warnCount: admin.warnCount || 0, isOnline: admin.isOnline || false
        }));
        setAdmins(adminList);
      }
    })
    .catch(console.error);
    setNewAdminIdentifier('');
    setNewAdminGroup(null);
    setShowAddAdminModal(false);
  };

  const handleRemoveAdmin = () => {
    if (!selectedAdmin) return;
    fetch('https://peleg-admin/removeAdmin', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({ identifier: selectedAdmin.identifier })
    })
    .then(() => {
      setAdmins(admins.filter(admin => admin.identifier !== selectedAdmin.identifier));
    })
    .catch(console.error);
    setShowRemoveAdminModal(false);
  };

  const handleEditAdmin = async () => {
    if (!selectedAdmin || !newAdminGroup) return;
    const group = groups.find(g => g.id === newAdminGroup);
    if (!group) return;
    try {
      const response = await fetch('https://peleg-admin/updateAdminLevel', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify({ identifier: selectedAdmin.identifier, level: group.name })
      });
      const data = await response.json();
      if (data.status === 'ok') {
        setAdmins(prevAdmins => prevAdmins.map(admin => 
          admin.identifier === selectedAdmin.identifier ? { ...admin, group: { ...group, adminCount: group.adminCount } } : admin
        ));
      }
    } catch (error) {
      console.error('Error updating admin level:', error);
    }
    if (canManageCredentials) {
      const usernameValue = editAdminUsername.trim();
      const passwordValue = editAdminPassword.trim();
      if (usernameValue || passwordValue) {
        await fetch('https://peleg-admin/updateAdminCredentials', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json; charset=UTF-8' },
          body: JSON.stringify({ identifier: selectedAdmin.identifier, ...(usernameValue && { username: usernameValue }), ...(passwordValue && { password: passwordValue }) })
        });
      }
    }
    setShowEditAdminModal(false);
  };

  useEffect(() => {
    if (selectedAdmin) {
      setNewAdminIdentifier(selectedAdmin.identifier);
      setNewAdminGroup(selectedAdmin.group.id);
      setEditAdminUsername(selectedAdmin.username || '');
      setEditAdminPassword('');
    } else {
      setNewAdminIdentifier('');
      setNewAdminGroup(null);
      setEditAdminUsername('');
      setEditAdminPassword('');
    }
  }, [selectedAdmin]);

  const toggleEditGroupPermission = (permissionId: string) => {
    setEditGroupPermissions(prev => prev.includes(permissionId) ? prev.filter(id => id !== permissionId) : [...prev, permissionId]);
  };

  const togglePermission = (permissionId: string) => {
    setSelectedPermissions(prev => prev.includes(permissionId) ? prev.filter(id => id !== permissionId) : [...prev, permissionId]);
  };

  const filteredGroups = groups.filter(group => {
    if (group.permissions?.[0] === '*') return false;
    if (myPermissions.length === 0) return true;
    return group.permissions.every(p => myPermissions.includes('*') || myPermissions.includes(p));
  });

  const filteredAdmins = admins.filter(admin => 
    admin.name.toLowerCase().includes(searchTerm.toLowerCase()) ||
    admin.identifier.toLowerCase().includes(searchTerm.toLowerCase())
  );

  return (
    <div className="h-full flex flex-col">
      {/* Header */}
      <div className="flex items-center justify-between mb-4">
        <h1 className="text-2xl font-bold text-white">Admin Management</h1>
        <div className="flex items-center gap-2">
          <button 
            onClick={() => setShowAddAdminModal(true)}
            className="px-3 py-2 bg-white hover:bg-gray-200 text-black rounded transition-colors flex items-center gap-2 text-sm"
          >
            <i className="fas fa-user-plus"></i>
            Add Admin
          </button>
          <button 
            onClick={() => setShowAddGroupModal(true)}
            className="px-3 py-2 bg-[#252a32] hover:bg-[#2f333d] text-white rounded transition-colors flex items-center gap-2 text-sm border border-[#2f333d]"
          >
            <i className="fas fa-users-gear"></i>
            Add Group
          </button>
        </div>
      </div>

      {/* Stats Cards */}
      <div className="grid grid-cols-2 lg:grid-cols-4 gap-3 mb-4">
        <div className="bg-[#1e2128] rounded border border-[#2f333d] p-3">
          <div className="flex items-center gap-3">
            <i className="fas fa-user-shield text-white text-lg"></i>
            <div>
              <div className="text-xs text-[#6b7280] uppercase">Total Admins</div>
              <div className="text-xl font-bold text-white">{admins.length}</div>
            </div>
          </div>
        </div>
        <div className="bg-[#1e2128] rounded border border-[#2f333d] p-3">
          <div className="flex items-center gap-3">
            <i className="fas fa-signal text-emerald-400 text-lg"></i>
            <div>
              <div className="text-xs text-[#6b7280] uppercase">Online</div>
              <div className="text-xl font-bold text-white">{admins.filter(a => a.isOnline).length}</div>
            </div>
          </div>
        </div>
        <div className="bg-[#1e2128] rounded border border-[#2f333d] p-3">
          <div className="flex items-center gap-3">
            <i className="fas fa-layer-group text-[#3b82f6] text-lg"></i>
            <div>
              <div className="text-xs text-[#6b7280] uppercase">Groups</div>
              <div className="text-xl font-bold text-white">{groups.length}</div>
            </div>
          </div>
        </div>
        <div className="bg-[#1e2128] rounded border border-[#2f333d] p-3">
          <div className="flex items-center gap-3">
            <i className="fas fa-lock text-purple-400 text-lg"></i>
            <div>
              <div className="text-xs text-[#6b7280] uppercase">Permissions</div>
              <div className="text-xl font-bold text-white">{permissions.length}</div>
            </div>
          </div>
        </div>
      </div>

      {/* Tabs and Search */}
      <div className="flex items-center gap-3 mb-4">
        <CustomSelect
          options={tabOptions}
          value={activeTab}
          onChange={(v) => setActiveTab(v as 'groups' | 'admins')}
          size="sm"
          className="w-36"
        />
        <div className="relative flex-1 max-w-md">
          <input
            type="text"
            placeholder={`Search ${activeTab}...`}
            value={searchTerm}
            onChange={(e) => setSearchTerm(e.target.value)}
            className="w-full px-3 py-2 pl-9 bg-[#252a32] border border-[#2f333d] rounded text-white text-sm placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049]"
          />
          <i className="fas fa-search absolute left-3 top-1/2 transform -translate-y-1/2 text-[#6b7280] text-sm"></i>
        </div>
      </div>

      {/* Content */}
      <div className="flex-1 bg-[#1e2128] rounded border border-[#2f333d] overflow-hidden flex flex-col min-h-0">
        {activeTab === 'groups' ? (
          <div className="overflow-auto custom-scrollbar p-4">
            <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-3">
              {filteredGroups.map(group => (
                <div key={group.id} className="bg-[#16181e] rounded border border-[#2f333d] p-4 hover:border-[#3a4049] transition-colors">
                  <div className="flex items-center justify-between mb-3">
                    <div className="flex items-center gap-2">
                      <span className="w-2.5 h-2.5 rounded-full border border-black/20" style={{ backgroundColor: group.color }}></span>
                      <h3 className="font-medium text-white">{group.name}</h3>
                    </div>
                    <div className="flex items-center gap-1">
                      <button
                        onClick={() => { setSelectedGroup(group); setShowEditGroupModal(true); }}
                        className="p-1.5 text-[#9ca3af] hover:text-white rounded transition-colors"
                      >
                        <i className="fas fa-pen text-xs"></i>
                      </button>
                      <button
                        onClick={() => { setSelectedGroup(group); setShowDeleteGroupModal(true); }}
                        className="p-1.5 text-[#9ca3af] hover:text-rose-400 rounded transition-colors"
                      >
                        <i className="fas fa-trash text-xs"></i>
                      </button>
                    </div>
                  </div>
                  <div className="flex items-center justify-between text-sm">
                    <span className="text-[#6b7280]">{group.adminCount} members</span>
                    <span className="text-[#6b7280]">{group.permissions.length} permissions</span>
                  </div>
                  {!!group.frameworkGroup && (
                    <div className="mt-2 text-xs text-[#93c5fd]">
                      Framework: {group.frameworkGroup}
                    </div>
                  )}
                </div>
              ))}
            </div>
          </div>
        ) : (
          <div className="overflow-auto flex-1 custom-scrollbar">
            <table className="w-full">
              <thead className="bg-[#16181e] sticky top-0 z-10">
                <tr className="border-b border-[#2f333d]">
                  <th className="px-3 py-2 text-left text-xs font-medium text-[#6b7280]">Admin</th>
                  <th className="px-3 py-2 text-left text-xs font-medium text-[#6b7280]">Group</th>
                  <th className="px-3 py-2 text-left text-xs font-medium text-[#6b7280]">Added By</th>
                  <th className="px-3 py-2 text-left text-xs font-medium text-[#6b7280]">Last Active</th>
                  <th className="px-3 py-2 text-center text-xs font-medium text-[#6b7280]">Actions</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-[#2f333d]">
                {filteredAdmins.map(admin => (
                  <tr key={admin.id} className="hover:bg-[#252a32]/30 transition-colors">
                    <td className="px-3 py-2.5">
                      <div className="flex items-center gap-3">
                        <div className="w-8 h-8 rounded bg-[#252a32] flex items-center justify-center text-white text-xs font-bold">
                          {admin.name.substring(0, 2).toUpperCase()}
                        </div>
                        <div>
                          <div className="flex items-center gap-2">
                            <span className="text-sm font-medium text-white">{admin.name}</span>
                            {admin.isOnline && (
                              <span className="px-1.5 py-0.5 rounded text-xs bg-emerald-500/20 text-emerald-400">Online</span>
                            )}
                          </div>
                          <div className="flex items-center gap-1.5">
                            <span className="text-xs text-[#6b7280] font-mono truncate max-w-[180px]">{admin.identifier}</span>
                            <button
                              onClick={() => window.postMessage({ action: 'copyToClipboard', data: admin.identifier }, '*')}
                              className="text-[#6b7280] hover:text-white"
                            >
                              <i className="fas fa-copy text-xs"></i>
                            </button>
                          </div>
                        </div>
                      </div>
                    </td>
                    <td className="px-3 py-2.5">
                      <span className="px-2 py-1 rounded text-xs font-medium" style={{ backgroundColor: `${admin.group.color}20`, color: admin.group.color }}>
                        {admin.group.name}
                      </span>
                    </td>
                    <td className="px-3 py-2.5 text-sm text-[#9ca3af]">{admin.addedBy}</td>
                    <td className="px-3 py-2.5 text-sm text-[#9ca3af]">{formatTimeAgo(admin.lastActive)}</td>
                    <td className="px-3 py-2.5">
                      <div className="flex items-center justify-center gap-1">
                        <button 
                          onClick={() => { setSelectedAdmin(admin); setShowEditAdminModal(true); }}
                          className="p-1.5 text-[#9ca3af] hover:text-white rounded transition-colors"
                        >
                          <i className="fas fa-pen text-xs"></i>
                        </button>
                        <button 
                          onClick={() => { setSelectedAdmin(admin); setShowRemoveAdminModal(true); }}
                          className="p-1.5 text-[#9ca3af] hover:text-rose-400 rounded transition-colors"
                        >
                          <i className="fas fa-user-minus text-xs"></i>
                        </button>
                      </div>
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>

      {/* Add Group Modal */}
      {showAddGroupModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center">
          <div className="fixed inset-0 bg-black/75"></div>
          <div className="relative bg-[#1e2128] rounded border border-[#2f333d] shadow-xl w-full max-w-2xl mx-4 max-h-[85vh] overflow-hidden flex flex-col">
            <div className="flex items-center justify-between p-4 border-b border-[#2f333d] bg-[#16181e]">
              <h3 className="text-lg font-semibold text-white">Add New Group</h3>
              <button onClick={() => setShowAddGroupModal(false)} className="w-8 h-8 flex items-center justify-center rounded text-[#9ca3af] hover:text-white hover:bg-[#252a32] transition-colors">
                <i className="fas fa-times"></i>
              </button>
            </div>
            <div className="flex-1 overflow-y-auto custom-scrollbar p-4">
              <div className="space-y-4">
                <div>
                  <label className="block text-xs text-[#6b7280] mb-1.5">Group Name</label>
                  <input
                    type="text"
                    value={newGroupName}
                    onChange={(e) => setNewGroupName(e.target.value)}
                    placeholder="Enter group name"
                    className="w-full px-3 py-2 bg-[#252a32] border border-[#2f333d] rounded text-white text-sm focus:outline-none focus:border-[#3a4049]"
                  />
                </div>
                <div>
                  <label className="block text-xs text-[#6b7280] mb-1.5">Color</label>
                  <div className="flex gap-2">
                    {colorOptions.map(color => (
                      <button
                        key={color.value}
                        onClick={() => setNewGroupColor(color.value)}
                        className={`w-8 h-8 rounded-full border-2 transition-all ${newGroupColor === color.value ? 'border-[#3a4049] scale-110' : 'border-transparent hover:border-[#4a5362]'}`}
                        style={{ backgroundColor: color.value }}
                      />
                    ))}
                  </div>
                </div>
                <div>
                  <label className="block text-xs text-[#6b7280] mb-1.5">Framework Equivalent Group</label>
                  <CustomSelect
                    options={[{ value: '', label: 'None', icon: 'fa-solid fa-minus' }, ...frameworkGroupOptions]}
                    value={newGroupFrameworkGroup}
                    onChange={setNewGroupFrameworkGroup}
                    placeholder="Select framework group (optional)"
                    searchable={true}
                    size="sm"
                  />
                </div>
                <div>
                  <div className="flex items-center justify-between mb-2">
                    <label className="text-xs text-[#6b7280]">Permissions ({selectedPermissions.length})</label>
                    <div className="flex gap-2">
                      <button onClick={() => setSelectedPermissions(permissions.map(p => p.id))} className="text-xs text-blue-400 hover:text-blue-300">Select All</button>
                      <button onClick={() => setSelectedPermissions([])} className="text-xs text-rose-400 hover:text-rose-300">Clear</button>
                    </div>
                  </div>
                  <div className="grid grid-cols-2 gap-2 max-h-60 overflow-y-auto custom-scrollbar">
                    {permissions.map(permission => (
                      <button
                        key={permission.id}
                        onClick={() => togglePermission(permission.id)}
                        className={`p-2 rounded text-left text-xs transition-colors ${selectedPermissions.includes(permission.id) ? 'bg-[#1f2733] text-[#dbeafe] border border-[#3b82f6]/60' : 'bg-[#252a32] text-[#9ca3af] border border-[#2f333d]'}`}
                      >
                        {permission.name}
                      </button>
                    ))}
                  </div>
                </div>
              </div>
            </div>
            <div className="flex justify-end gap-2 p-4 border-t border-[#2f333d] bg-[#16181e]/50">
              <button onClick={() => setShowAddGroupModal(false)} className="px-4 py-2 bg-[#252a32] hover:bg-[#2f333d] text-white rounded text-sm transition-colors">Cancel</button>
              <button onClick={handleAddGroup} disabled={!newGroupName} className="px-4 py-2 bg-white hover:bg-gray-200 disabled:bg-[#252a32] disabled:text-[#6b7280] text-black rounded text-sm transition-colors">Create</button>
            </div>
          </div>
        </div>
      )}

      {/* Edit Group Modal */}
      {showEditGroupModal && selectedGroup && (
        <div className="fixed inset-0 z-50 flex items-center justify-center">
          <div className="fixed inset-0 bg-black/75"></div>
          <div className="relative bg-[#1e2128] rounded border border-[#2f333d] shadow-xl w-full max-w-2xl mx-4 max-h-[85vh] overflow-hidden flex flex-col">
            <div className="flex items-center justify-between p-4 border-b border-[#2f333d] bg-[#16181e]">
              <h3 className="text-lg font-semibold text-white">Edit Group: {selectedGroup.name}</h3>
              <button onClick={() => setShowEditGroupModal(false)} className="w-8 h-8 flex items-center justify-center rounded text-[#9ca3af] hover:text-white hover:bg-[#252a32] transition-colors">
                <i className="fas fa-times"></i>
              </button>
            </div>
            <div className="flex-1 overflow-y-auto custom-scrollbar p-4">
              <div className="space-y-4">
                <div>
                  <label className="block text-xs text-[#6b7280] mb-1.5">Group Name</label>
                  <input
                    type="text"
                    value={newGroupName}
                    onChange={(e) => setNewGroupName(e.target.value)}
                    className="w-full px-3 py-2 bg-[#252a32] border border-[#2f333d] rounded text-white text-sm focus:outline-none focus:border-[#3a4049]"
                  />
                </div>
                <div>
                  <label className="block text-xs text-[#6b7280] mb-1.5">Color</label>
                  <div className="flex gap-2">
                    {colorOptions.map(color => (
                      <button
                        key={color.value}
                        onClick={() => setNewGroupColor(color.value)}
                        className={`w-8 h-8 rounded-full border-2 transition-all ${newGroupColor === color.value ? 'border-[#3a4049] scale-110' : 'border-transparent hover:border-[#4a5362]'}`}
                        style={{ backgroundColor: color.value }}
                      />
                    ))}
                  </div>
                </div>
                <div>
                  <label className="block text-xs text-[#6b7280] mb-1.5">Framework Equivalent Group</label>
                  <CustomSelect
                    options={[{ value: '', label: 'None', icon: 'fa-solid fa-minus' }, ...frameworkGroupOptions]}
                    value={newGroupFrameworkGroup}
                    onChange={setNewGroupFrameworkGroup}
                    placeholder="Select framework group (optional)"
                    searchable={true}
                    size="sm"
                  />
                </div>
                <div>
                  <div className="flex items-center justify-between mb-2">
                    <label className="text-xs text-[#6b7280]">Permissions ({editGroupPermissions.length})</label>
                    <div className="flex gap-2">
                      <button onClick={() => setEditGroupPermissions(permissions.map(p => p.id))} className="text-xs text-blue-400 hover:text-blue-300">Select All</button>
                      <button onClick={() => setEditGroupPermissions([])} className="text-xs text-rose-400 hover:text-rose-300">Clear</button>
                    </div>
                  </div>
                  <div className="grid grid-cols-2 gap-2 max-h-60 overflow-y-auto custom-scrollbar">
                    {permissions.map(permission => (
                      <button
                        key={permission.id}
                        onClick={() => toggleEditGroupPermission(permission.id)}
                        className={`p-2 rounded text-left text-xs transition-colors ${editGroupPermissions.includes(permission.id) ? 'bg-[#1f2733] text-[#dbeafe] border border-[#3b82f6]/60' : 'bg-[#252a32] text-[#9ca3af] border border-[#2f333d]'}`}
                      >
                        {permission.name}
                      </button>
                    ))}
                  </div>
                </div>
              </div>
            </div>
            <div className="flex justify-end gap-2 p-4 border-t border-[#2f333d] bg-[#16181e]/50">
              <button onClick={() => setShowEditGroupModal(false)} className="px-4 py-2 bg-[#252a32] hover:bg-[#2f333d] text-white rounded text-sm transition-colors">Cancel</button>
              <button onClick={handleEditGroup} disabled={!newGroupName} className="px-4 py-2 bg-white hover:bg-gray-200 disabled:bg-[#252a32] disabled:text-[#6b7280] text-black rounded text-sm transition-colors">Save</button>
            </div>
          </div>
        </div>
      )}

      {/* Delete Group Modal */}
      {showDeleteGroupModal && selectedGroup && (
        <div className="fixed inset-0 z-50 flex items-center justify-center">
          <div className="fixed inset-0 bg-black/75"></div>
          <div className="relative bg-[#1e2128] rounded border border-[#2f333d] shadow-xl w-full max-w-sm mx-4 p-5">
            <div className="flex items-center gap-3 mb-4">
              <div className="w-10 h-10 rounded bg-rose-500/20 flex items-center justify-center">
                <i className="fas fa-exclamation-triangle text-rose-400"></i>
              </div>
              <h3 className="text-lg font-semibold text-white">Delete Group</h3>
            </div>
            <p className="text-sm text-[#9ca3af] mb-4">
              Delete <span className="text-white font-medium" style={{ color: selectedGroup.color }}>{selectedGroup.name}</span>? This cannot be undone.
            </p>
            {selectedGroup.adminCount > 0 && (
              <div className="p-3 bg-rose-500/10 border border-rose-500/20 rounded text-xs text-rose-400 mb-4">
                <i className="fas fa-exclamation-circle mr-1"></i>
                This group has {selectedGroup.adminCount} admin{selectedGroup.adminCount !== 1 ? 's' : ''} assigned.
              </div>
            )}
            <div className="flex justify-end gap-2">
              <button onClick={() => setShowDeleteGroupModal(false)} className="px-4 py-2 bg-[#252a32] hover:bg-[#2f333d] text-white rounded text-sm transition-colors">Cancel</button>
              <button onClick={handleDeleteGroup} className="px-4 py-2 bg-rose-500 hover:bg-rose-400 text-white rounded text-sm transition-colors">Delete</button>
            </div>
          </div>
        </div>
      )}

      {/* Add Admin Modal */}
      {showAddAdminModal && (
        <div className="fixed inset-0 z-50 flex items-center justify-center">
          <div className="fixed inset-0 bg-black/75"></div>
          <div className="relative bg-[#1e2128] rounded border border-[#2f333d] shadow-xl w-full max-w-md mx-4 max-h-[85vh] overflow-hidden flex flex-col">
            <div className="flex items-center justify-between p-4 border-b border-[#2f333d] bg-[#16181e]">
              <h3 className="text-lg font-semibold text-white">Add New Admin</h3>
              <button onClick={() => setShowAddAdminModal(false)} className="w-8 h-8 flex items-center justify-center rounded text-[#9ca3af] hover:text-white hover:bg-[#252a32] transition-colors">
                <i className="fas fa-times"></i>
              </button>
            </div>
            <div className="flex-1 overflow-y-auto custom-scrollbar p-4 space-y-4">
              <div>
                <label className="block text-xs text-[#6b7280] mb-1.5">Player Identifier</label>
                <input
                  type="text"
                  value={newAdminIdentifier}
                  onChange={(e) => setNewAdminIdentifier(e.target.value)}
                  placeholder="steam:1100001... or license:..."
                  className="w-full px-3 py-2 bg-[#252a32] border border-[#2f333d] rounded text-white text-sm placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049]"
                />
              </div>
              <div>
                <label className="block text-xs text-[#6b7280] mb-1.5">Select Group</label>
                <div className="grid grid-cols-1 gap-2 max-h-60 overflow-y-auto custom-scrollbar">
                  {filteredGroups.map(group => (
                    <button
                      key={group.id}
                      onClick={() => setNewAdminGroup(group.id)}
                      className={`p-3 rounded border text-left transition-colors ${newAdminGroup === group.id ? 'bg-[#2a2e36] border-[#3a4049]' : 'bg-[#252a32] border-[#2f333d] hover:border-[#3a4049]'}`}
                    >
                      <div className="flex items-center gap-2">
                        <span className="w-2.5 h-2.5 rounded-full border border-black/20" style={{ backgroundColor: group.color }}></span>
                        <span className="text-sm font-medium text-white">{group.name}</span>
                      </div>
                      <div className="text-xs text-[#6b7280] mt-1">{group.permissions.length} permissions • {group.adminCount} admins</div>
                    </button>
                  ))}
                </div>
              </div>
            </div>
            <div className="flex justify-end gap-2 p-4 border-t border-[#2f333d] bg-[#16181e]/50">
              <button onClick={() => setShowAddAdminModal(false)} className="px-4 py-2 bg-[#252a32] hover:bg-[#2f333d] text-white rounded text-sm transition-colors">Cancel</button>
              <button onClick={handleAddAdmin} disabled={!newAdminIdentifier || !newAdminGroup} className="px-4 py-2 bg-white hover:bg-gray-200 disabled:bg-[#252a32] disabled:text-[#6b7280] text-black rounded text-sm transition-colors">Add Admin</button>
            </div>
          </div>
        </div>
      )}

      {/* Edit Admin Modal */}
      {showEditAdminModal && selectedAdmin && (
        <div className="fixed inset-0 z-50 flex items-center justify-center">
          <div className="fixed inset-0 bg-black/75"></div>
          <div className="relative bg-[#1e2128] rounded border border-[#2f333d] shadow-xl w-full max-w-md mx-4">
            <div className="flex items-center justify-between p-4 border-b border-[#2f333d] bg-[#16181e]">
              <h3 className="text-lg font-semibold text-white">Edit Admin</h3>
              <button onClick={() => setShowEditAdminModal(false)} className="w-8 h-8 flex items-center justify-center rounded text-[#9ca3af] hover:text-white hover:bg-[#252a32] transition-colors">
                <i className="fas fa-times"></i>
              </button>
            </div>
            <div className="p-4 space-y-4">
              <div className="bg-[#16181e] rounded p-3 border border-[#2f333d]">
                <div className="text-xs text-[#6b7280] mb-1">Identifier</div>
                <div className="text-sm text-white font-mono">{selectedAdmin.identifier}</div>
              </div>
              <div>
                <label className="block text-xs text-[#6b7280] mb-1.5">Group</label>
                <div className="grid grid-cols-1 gap-2 max-h-40 overflow-y-auto custom-scrollbar">
                  {filteredGroups.map(group => (
                    <button
                      key={group.id}
                      onClick={() => setNewAdminGroup(group.id)}
                      className={`p-2 rounded border text-left transition-colors ${newAdminGroup === group.id ? 'bg-[#2a2e36] border-[#3a4049]' : 'bg-[#252a32] border-[#2f333d]'}`}
                    >
                      <div className="flex items-center gap-2">
                        <span className="w-2.5 h-2.5 rounded-full border border-black/20" style={{ backgroundColor: group.color }}></span>
                        <span className="text-sm text-white">{group.name}</span>
                      </div>
                    </button>
                  ))}
                </div>
              </div>
              {canManageCredentials && (
                <>
                  <div>
                    <label className="block text-xs text-[#6b7280] mb-1.5">Username</label>
                    <input
                      type="text"
                      value={editAdminUsername}
                      onChange={(e) => setEditAdminUsername(e.target.value)}
                      placeholder="Enter username"
                      className="w-full px-3 py-2 bg-[#252a32] border border-[#2f333d] rounded text-white text-sm focus:outline-none focus:border-[#3a4049]"
                    />
                  </div>
                  <div>
                    <label className="block text-xs text-[#6b7280] mb-1.5">New Password</label>
                    <input
                      type="password"
                      value={editAdminPassword}
                      onChange={(e) => setEditAdminPassword(e.target.value)}
                      placeholder="Leave empty to keep current"
                      className="w-full px-3 py-2 bg-[#252a32] border border-[#2f333d] rounded text-white text-sm focus:outline-none focus:border-[#3a4049]"
                    />
                  </div>
                </>
              )}
            </div>
            <div className="flex justify-end gap-2 p-4 border-t border-[#2f333d] bg-[#16181e]/50">
              <button onClick={() => setShowEditAdminModal(false)} className="px-4 py-2 bg-[#252a32] hover:bg-[#2f333d] text-white rounded text-sm transition-colors">Cancel</button>
              <button onClick={handleEditAdmin} disabled={!newAdminGroup} className="px-4 py-2 bg-white hover:bg-gray-200 disabled:bg-[#252a32] disabled:text-[#6b7280] text-black rounded text-sm transition-colors">Save</button>
            </div>
          </div>
        </div>
      )}

      {/* Remove Admin Modal */}
      {showRemoveAdminModal && selectedAdmin && (
        <div className="fixed inset-0 z-50 flex items-center justify-center">
          <div className="fixed inset-0 bg-black/75"></div>
          <div className="relative bg-[#1e2128] rounded border border-[#2f333d] shadow-xl w-full max-w-sm mx-4 p-5">
            <div className="flex items-center gap-3 mb-4">
              <div className="w-10 h-10 rounded bg-rose-500/20 flex items-center justify-center">
                <i className="fas fa-user-times text-rose-400"></i>
              </div>
              <h3 className="text-lg font-semibold text-white">Remove Admin</h3>
            </div>
            <div className="flex items-center gap-3 mb-4 p-3 bg-[#16181e] rounded border border-[#2f333d]">
              <div className="w-10 h-10 rounded bg-[#252a32] flex items-center justify-center text-white font-bold">
                {selectedAdmin.name.substring(0, 2).toUpperCase()}
              </div>
              <div>
                <div className="text-white font-medium">{selectedAdmin.name}</div>
                <div className="text-xs text-[#6b7280] font-mono">{selectedAdmin.identifier}</div>
              </div>
            </div>
            <p className="text-sm text-[#9ca3af] mb-4">
              This will remove all admin permissions. This action cannot be undone.
            </p>
            <div className="flex justify-end gap-2">
              <button onClick={() => setShowRemoveAdminModal(false)} className="px-4 py-2 bg-[#252a32] hover:bg-[#2f333d] text-white rounded text-sm transition-colors">Cancel</button>
              <button onClick={handleRemoveAdmin} className="px-4 py-2 bg-rose-500 hover:bg-rose-400 text-white rounded text-sm transition-colors">Remove</button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};

export default AdminManagement;
