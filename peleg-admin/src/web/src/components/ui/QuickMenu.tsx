import React, { useState, useEffect, useRef, useMemo, useCallback } from 'react';
import useNuiEvent from '../../useNuiEvent';
import { Player } from '../../types/player';
import CustomSelect, { SelectOption } from './CustomSelect';
import { UITheme } from '../../types/ui';
import { getPlayerDisplayId } from '../../utils/playerDisplay';

interface Command {
  id: string;
  name: string;
  description?: string;
  icon: string;
  category: 'player' | 'utility';
  action: () => void;
  isToggle?: boolean;
  enabled?: boolean;
}

interface QuickMenuProps {
  isVisible: boolean;
  onClose: () => void;
  theme?: UITheme;
}

type QuickGiveAction = 'item' | 'money' | 'vehicle';
type MoneyType = 'cash' | 'bank' | 'crypto';
type PlayerActionId =
  | 'spectate'
  | 'cuff'
  | 'teleport'
  | 'goto'
  | 'bring'
  | 'freeze'
  | 'kill'
  | 'revive'
  | 'ban'
  | 'kick'
  | 'warn'
  | 'adminjail'
  | 'comserve';
type TargetedUtilityCommandId = 'heal' | 'revive' | 'armor' | 'suicide' | 'repair' | 'clean' | 'fuel' | 'teleport';
type InlineCommandId = 'quickGiveItem' | 'quickGiveMoney' | 'quickGiveVehicle' | TargetedUtilityCommandId;

const QUICK_MENU_WIDTH = 500;
const QUICK_MENU_HEIGHT = 760;
const QUICK_MENU_MARGIN = 12;
const SELECT_FETCH_LIMIT = 40;
const playerActionItems: PlayerActionId[] = [
  'spectate',
  'cuff',
  'teleport',
  'goto',
  'bring',
  'freeze',
  'kill',
  'revive',
  'ban',
  'kick',
  'warn',
  'adminjail',
  'comserve'
];

const QuickMenu: React.FC<QuickMenuProps> = ({ isVisible, onClose, theme = 'default' }) => {
  const [activeTab, setActiveTab] = useState<'all' | 'player' | 'utility' | 'favorites'>('all');
  const [searchQuery, setSearchQuery] = useState('');
  const [favorites, setFavorites] = useState<string[]>([]);
  const [expandedCommand, setExpandedCommand] = useState<string | null>(null);
  const [selectedIndex, setSelectedIndex] = useState(0);
  const [currentCategory, setCurrentCategory] = useState<string | null>(null);
  const [onlinePlayers, setOnlinePlayers] = useState<Player[]>([]);
  const [selectedPlayer, setSelectedPlayer] = useState<Player | null>(null);
  const [playerToggleStates, setPlayerToggleStates] = useState<{[key: string]: boolean}>({});
  const [hoveredPlayer, setHoveredPlayer] = useState<Player | null>(null);
  const [hoveredPlayerMoney, setHoveredPlayerMoney] = useState<{cash?: number; bank?: number; crypto?: number}>({});
  const [playerScreenshots, setPlayerScreenshots] = useState<{[playerId: number]: string}>({});
  const hoverPanelRef = useRef<HTMLDivElement>(null);
  
  type PlayerState = {
    health: number;
    armor: number;
    coords: { x: number; y: number; z: number };
    heading: number;
    playerName?: string;
    adminLevel?: string;
  };
  const [, setPlayerState] = useState<PlayerState>({
    health: 100,
    armor: 0,
    coords: { x: 0, y: 0, z: 0 },
    heading: 0,
    playerName: '',
    adminLevel: ''
  });
  
  const [toggleStates, setToggleStates] = useState<{[key: string]: boolean}>({
    noclip: false,
    godmode: false,
    invisible: false,
    superJump: false,
    fastRun: false,
    infiniteAmmo: false,
    noRagdoll: false,
    nightVision: false,
    thermalVision: false,
    showCoords: false
  });
  const selectedVectorType: 'Vector2' | 'Vector3' | 'Vector4' = 'Vector2';
  const [showTeleportModal, setShowTeleportModal] = useState(false);
  const [teleportCoords, setTeleportCoords] = useState({ x: '', y: '', z: '' });
  
  // Action popup modals
  const [showBanModal, setShowBanModal] = useState(false);
  const [showWarnModal, setShowWarnModal] = useState(false);
  const [showKickModal, setShowKickModal] = useState(false);
  const [showAdminJailModal, setShowAdminJailModal] = useState(false);
  const [showComserveModal, setShowComserveModal] = useState(false);
  const [comserveApplyClothing, setComserveApplyClothing] = useState(false);
  const [pendingDeleteConfirm, setPendingDeleteConfirm] = useState<'vehicles' | 'objects' | null>(null);
  const modalOpen = showTeleportModal || showBanModal || showWarnModal || showKickModal || showAdminJailModal || showComserveModal || pendingDeleteConfirm !== null;
  
  // Action form data
  const [actionFormData, setActionFormData] = useState({
    reason: '',
    duration: '1d',
    playerId: 0,
    playerName: ''
  });
  
  const menuRef = useRef<HTMLDivElement>(null);
  const contentRef = useRef<HTMLDivElement>(null);
  const searchInputRef = useRef<HTMLInputElement>(null);
  const dragOffsetRef = useRef({ x: 0, y: 0 });

  const [menuPosition, setMenuPosition] = useState(() => ({
    x: Math.max(QUICK_MENU_MARGIN, (window.innerWidth - QUICK_MENU_WIDTH) / 2),
    y: Math.max(QUICK_MENU_MARGIN, (window.innerHeight - QUICK_MENU_HEIGHT) / 2)
  }));
  const [isDragging, setIsDragging] = useState(false);

  const [onlineQuickGiveAction, setOnlineQuickGiveAction] = useState<QuickGiveAction>('item');
  const [onlineQuickItemName, setOnlineQuickItemName] = useState('');
  const [onlineQuickItemAmount, setOnlineQuickItemAmount] = useState('1');
  const [onlineQuickMoneyType, setOnlineQuickMoneyType] = useState<MoneyType>('cash');
  const [onlineQuickMoneyAmount, setOnlineQuickMoneyAmount] = useState('1');
  const [onlineQuickVehicleModel, setOnlineQuickVehicleModel] = useState('');
  const [onlineQuickVehiclePlate, setOnlineQuickVehiclePlate] = useState('');
  const [onlineQuickVehicleGarage, setOnlineQuickVehicleGarage] = useState('Legion Square');
  const [isOnlineQuickGiveSubmitting, setIsOnlineQuickGiveSubmitting] = useState(false);
  const [activeCommandPanel, setActiveCommandPanel] = useState<InlineCommandId | null>(null);
  const [allItemOptions, setAllItemOptions] = useState<SelectOption[]>([]);
  const [allVehicleOptions, setAllVehicleOptions] = useState<SelectOption[]>([]);
  const [isItemOptionsLoading, setIsItemOptionsLoading] = useState(false);
  const [isVehicleOptionsLoading, setIsVehicleOptionsLoading] = useState(false);
  const [utilityTargetSource, setUtilityTargetSource] = useState('');
  const [utilityItemName, setUtilityItemName] = useState('');
  const [utilityItemAmount, setUtilityItemAmount] = useState('1');
  const [utilityMoneyType, setUtilityMoneyType] = useState<MoneyType>('cash');
  const [utilityMoneyAmount, setUtilityMoneyAmount] = useState('1');
  const [utilityVehicleSource, setUtilityVehicleSource] = useState('');
  const [utilityVehicleModel, setUtilityVehicleModel] = useState('');
  const [utilityActionTargets, setUtilityActionTargets] = useState<Record<TargetedUtilityCommandId, string>>({
    heal: '',
    revive: '',
    armor: '',
    suicide: '',
    repair: '',
    clean: '',
    fuel: '',
    teleport: ''
  });
  const [isInlineCommandSubmitting, setIsInlineCommandSubmitting] = useState(false);
  const itemSearchDebounceRef = useRef<number | null>(null);
  const vehicleSearchDebounceRef = useRef<number | null>(null);
  const itemSearchRequestRef = useRef(0);
  const vehicleSearchRequestRef = useRef(0);
  const lastHoverPlayerIdRef = useRef<number | null>(null);
  const lastInlinePlayersFetchAtRef = useRef(0);

  // Load favorites from localStorage
  useEffect(() => {
    const saved = localStorage.getItem('quickMenuFavorites');
    if (saved) {
      try {
        setFavorites(JSON.parse(saved));
      } catch {}
    }
  }, []);

  // Save favorites to localStorage
  useEffect(() => {
    localStorage.setItem('quickMenuFavorites', JSON.stringify(favorites));
  }, [favorites]);

  const toggleFavorite = (commandId: string) => {
    setFavorites(prev => 
      prev.includes(commandId) 
        ? prev.filter(id => id !== commandId)
        : [...prev, commandId]
    );
  };

  const clampMenuPosition = useCallback((x: number, y: number) => {
    const maxX = Math.max(QUICK_MENU_MARGIN, window.innerWidth - QUICK_MENU_WIDTH - QUICK_MENU_MARGIN);
    const maxY = Math.max(QUICK_MENU_MARGIN, window.innerHeight - QUICK_MENU_HEIGHT - QUICK_MENU_MARGIN);
    return {
      x: Math.min(Math.max(QUICK_MENU_MARGIN, x), maxX),
      y: Math.min(Math.max(QUICK_MENU_MARGIN, y), maxY)
    };
  }, []);

  const quickGiveActionOptions: SelectOption[] = [
    { value: 'item', label: 'Give Item', icon: 'fa-solid fa-gift' },
    { value: 'money', label: 'Give Money', icon: 'fa-solid fa-money-bill-wave' },
    { value: 'vehicle', label: 'Give Vehicle', icon: 'fa-solid fa-car' }
  ];

  const quickGiveMoneyTypeOptions: SelectOption[] = [
    { value: 'cash', label: 'Cash', icon: 'fa-solid fa-money-bill-wave' },
    { value: 'bank', label: 'Bank', icon: 'fa-solid fa-building-columns' },
    { value: 'crypto', label: 'Crypto', icon: 'fa-solid fa-bitcoin-sign' }
  ];
  const inlineCommandIds: InlineCommandId[] = [
    'heal',
    'revive',
    'armor',
    'suicide',
    'repair',
    'clean',
    'fuel',
    'teleport',
    'quickGiveItem',
    'quickGiveMoney',
    'quickGiveVehicle'
  ];

  const targetedUtilityLabels: Record<TargetedUtilityCommandId, string> = {
    heal: 'Heal',
    revive: 'Revive',
    armor: 'Give Armor',
    suicide: 'Suicide',
    repair: 'Repair Vehicle',
    clean: 'Clean Vehicle',
    fuel: 'Fuel Vehicle',
    teleport: 'Teleport'
  };

  const onlinePlayerOptions = useMemo<SelectOption[]>(() => (
    onlinePlayers.map((player) => ({
      value: String(player.id),
      label: `${player.name} (ID: ${getPlayerDisplayId(player)})`,
      icon: 'fa-solid fa-user'
    }))
  ), [onlinePlayers]);

  const sourceSelectOptions = useMemo<SelectOption[]>(() => (
    [
      { value: '', label: 'Self', icon: 'fa-solid fa-user-shield' },
      ...onlinePlayerOptions
    ]
  ), [onlinePlayerOptions]);

  const canSubmitOnlineQuickGive = useMemo(() => {
    if (!selectedPlayer) return false;
    if (onlineQuickGiveAction === 'item') {
      const amount = Number.parseInt(onlineQuickItemAmount, 10);
      return onlineQuickItemName.trim().length > 0 && Number.isFinite(amount) && amount > 0;
    }

    if (onlineQuickGiveAction === 'money') {
      const amount = Number.parseFloat(onlineQuickMoneyAmount);
      return Number.isFinite(amount) && amount > 0;
    }

    return onlineQuickVehicleModel.trim().length > 0;
  }, [
    onlineQuickGiveAction,
    onlineQuickItemAmount,
    onlineQuickItemName,
    onlineQuickMoneyAmount,
    onlineQuickVehicleModel,
    selectedPlayer
  ]);

  const withSelectedPlayerFallback = (options: SelectOption[], selectedValue: string) => {
    const value = String(selectedValue || '').trim();
    if (!value) return options;
    if (options.some((option) => option.value === value)) return options;
    return [{ value, label: `Player ID: ${value}`, icon: 'fa-solid fa-user' }, ...options];
  };

  const parseSourceInput = (value: string) => {
    const parsed = Number.parseInt(value, 10);
    return Number.isFinite(parsed) && parsed > 0 ? parsed : undefined;
  };

  const toServerId = (value: unknown): number | undefined => {
    const parsed = Number.parseInt(String(value ?? ''), 10);
    return Number.isFinite(parsed) && parsed > 0 ? parsed : undefined;
  };

  const isSamePlayerId = (left: unknown, right: unknown): boolean => {
    const leftId = toServerId(left);
    const rightId = toServerId(right);
    return typeof leftId === 'number' && typeof rightId === 'number' && leftId === rightId;
  };

  const normalizeHoverPlayerData = (raw: any): Player => {
    const normalizedId = toServerId(raw?.id ?? raw?.source) || 0;
    const trustScoreRaw = Number(raw?.trustScore ?? raw?.trust_score);
    const playtimeRaw = Number(raw?.playtime ?? raw?.play_time);

    return {
      ...(raw || {}),
      id: normalizedId,
      source: toServerId(raw?.source) || normalizedId,
      trustScore: Number.isFinite(trustScoreRaw) ? trustScoreRaw : undefined,
      playtime: Number.isFinite(playtimeRaw) ? playtimeRaw : (raw?.playtime ?? 0)
    } as Player;
  };

  const resolveItemImageUrl = (item: any) => {
    const raw = String(item?.image || item?.icon || item?.imagePath || '').trim();
    if (!raw) return undefined;
    if (/^(https?:\/\/|data:|nui:\/\/|\/)/i.test(raw)) return raw;

    const fileName = raw.includes('.') ? raw : `${raw}.png`;
    const preferredRoots = [
      'https://cfx-nui-qb-inventory/html/images/',
      'https://cfx-nui-lj-inventory/html/images/',
      'https://cfx-nui-ps-inventory/html/images/',
      'https://cfx-nui-qs-inventory/html/images/',
      'https://cfx-nui-ox_inventory/web/images/'
    ];

    return `${preferredRoots[0]}${fileName}`;
  };

  const fetchAllItems = async (search = '') => {
    const requestId = ++itemSearchRequestRef.current;
    setIsItemOptionsLoading(true);
    try {
      const response = await fetch('https://peleg-admin/getAllItems', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify({ search, limit: SELECT_FETCH_LIMIT })
      });
      if (!response.ok) return;
      const data = await response.json();
      const rawItems = Array.isArray(data?.items) ? data.items : [];
      const options: SelectOption[] = rawItems
        .map((item: any) => {
          const name = String(item?.name || '').trim();
          if (!name) return null;
          const label = String(item?.label || name).trim() || name;
          return {
            value: name,
            label,
            icon: 'fa-solid fa-box',
            description: item?.weight ? `Weight: ${item.weight}` : undefined,
            image: resolveItemImageUrl(item)
          } as SelectOption;
        })
        .filter((option: SelectOption | null): option is SelectOption => option !== null);
      if (requestId !== itemSearchRequestRef.current) return;
      setAllItemOptions(options);
    } catch (error) {
      console.error('Failed to fetch item list:', error);
    } finally {
      if (requestId === itemSearchRequestRef.current) {
        setIsItemOptionsLoading(false);
      }
    }
  };

  const fetchAllVehicles = async (search = '') => {
    const requestId = ++vehicleSearchRequestRef.current;
    setIsVehicleOptionsLoading(true);
    try {
      const response = await fetch('https://peleg-admin/getAllVehicles', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify({ search, limit: SELECT_FETCH_LIMIT })
      });
      if (!response.ok) return;
      const data = await response.json();
      const rawVehicles = Array.isArray(data?.vehicles) ? data.vehicles : [];
      const options: SelectOption[] = rawVehicles
        .map((vehicle: any) => {
          const model = String(vehicle?.model || '').trim();
          if (!model) return null;
          const name = String(vehicle?.name || model).trim() || model;
          const brand = String(vehicle?.brand || '').trim();
          const category = String(vehicle?.category || '').trim();
          const details = [brand, category].filter(Boolean).join(' | ');
          return {
            value: model,
            label: `${name} (${model})`,
            icon: 'fa-solid fa-car',
            description: details || undefined
          } as SelectOption;
        })
        .filter((option: SelectOption | null): option is SelectOption => option !== null);
      if (requestId !== vehicleSearchRequestRef.current) return;
      setAllVehicleOptions(options);
    } catch (error) {
      console.error('Failed to fetch vehicle list:', error);
    } finally {
      if (requestId === vehicleSearchRequestRef.current) {
        setIsVehicleOptionsLoading(false);
      }
    }
  };

  const queueItemSearch = (query: string) => {
    if (itemSearchDebounceRef.current) {
      window.clearTimeout(itemSearchDebounceRef.current);
    }
    itemSearchDebounceRef.current = window.setTimeout(() => {
      void fetchAllItems(query);
    }, 180);
  };

  const queueVehicleSearch = (query: string) => {
    if (vehicleSearchDebounceRef.current) {
      window.clearTimeout(vehicleSearchDebounceRef.current);
    }
    vehicleSearchDebounceRef.current = window.setTimeout(() => {
      void fetchAllVehicles(query);
    }, 180);
  };

  const toggleInlineCommandPanel = (commandId: InlineCommandId) => {
    setActiveCommandPanel((prev) => {
      const nextPanel = prev === commandId ? null : commandId;
      if (nextPanel) {
        const now = Date.now();
        if (onlinePlayers.length === 0 || now - lastInlinePlayersFetchAtRef.current > 2500) {
          lastInlinePlayersFetchAtRef.current = now;
          void fetchOnlinePlayers();
        }
      }
      if (nextPanel === 'quickGiveItem' && allItemOptions.length === 0) {
        void fetchAllItems('');
      }
      if (nextPanel === 'quickGiveVehicle' && allVehicleOptions.length === 0) {
        void fetchAllVehicles('');
      }
      return nextPanel;
    });
  };

  const submitInlineGiveItem = async () => {
    if (isInlineCommandSubmitting || utilityItemName.trim() === '') return;
    const amount = Math.max(1, Number.parseInt(utilityItemAmount, 10) || 1);
    setIsInlineCommandSubmitting(true);
    try {
      await fetch('https://peleg-admin/giveItem', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify({
          playerId: parseSourceInput(utilityTargetSource),
          itemName: utilityItemName.trim(),
          amount
        })
      });
    } catch (error) {
      console.error('Failed to run inline give item:', error);
    } finally {
      setIsInlineCommandSubmitting(false);
    }
  };

  const submitInlineGiveMoney = async () => {
    if (isInlineCommandSubmitting) return;
    const amount = Number.parseFloat(utilityMoneyAmount);
    const normalizedAmount = Number.isFinite(amount) && amount > 0 ? amount : 1;
    setIsInlineCommandSubmitting(true);
    try {
      await fetch('https://peleg-admin/giveMoney', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify({
          playerId: parseSourceInput(utilityTargetSource),
          moneyType: utilityMoneyType,
          amount: normalizedAmount
        })
      });
    } catch (error) {
      console.error('Failed to run inline give money:', error);
    } finally {
      setIsInlineCommandSubmitting(false);
    }
  };

  const submitInlineGiveVehicle = async () => {
    if (isInlineCommandSubmitting || utilityVehicleModel.trim() === '') return;
    setIsInlineCommandSubmitting(true);
    try {
      await fetch('https://peleg-admin/addPlayerVehicle', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify({
          playerId: parseSourceInput(utilityVehicleSource),
          model: utilityVehicleModel.trim(),
          plate: '',
          garage: 'Legion Square'
        })
      });
    } catch (error) {
      console.error('Failed to run inline give vehicle:', error);
    } finally {
      setIsInlineCommandSubmitting(false);
    }
  };

  const getOnlineQuickGiveButtonLabel = () => {
    if (onlineQuickGiveAction === 'money') return 'Give Money';
    if (onlineQuickGiveAction === 'vehicle') return 'Give Vehicle';
    return 'Give Item';
  };

  const selectOnlineQuickGiveAction = (action: QuickGiveAction) => {
    setOnlineQuickGiveAction(action);
    if (action === 'item' && allItemOptions.length === 0) {
      void fetchAllItems('');
    }
    if (action === 'vehicle' && allVehicleOptions.length === 0) {
      void fetchAllVehicles('');
    }
  };

  const handleOnlineQuickGiveAction = async (playerId: number, playerIdentifier?: string) => {
    if (isOnlineQuickGiveSubmitting || !canSubmitOnlineQuickGive) return;

    setIsOnlineQuickGiveSubmitting(true);
    try {
      if (onlineQuickGiveAction === 'item') {
        const amount = Math.max(1, Number.parseInt(onlineQuickItemAmount, 10) || 1);
        await fetch('https://peleg-admin/giveItem', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json; charset=UTF-8' },
          body: JSON.stringify({
            playerId,
            identifier: playerIdentifier,
            itemName: onlineQuickItemName.trim(),
            amount
          })
        });
      } else if (onlineQuickGiveAction === 'money') {
        const amount = Number.parseFloat(onlineQuickMoneyAmount);
        const normalizedAmount = Number.isFinite(amount) && amount > 0 ? amount : 1;
        await fetch('https://peleg-admin/giveMoney', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json; charset=UTF-8' },
          body: JSON.stringify({
            playerId,
            identifier: playerIdentifier,
            moneyType: onlineQuickMoneyType,
            amount: normalizedAmount
          })
        });
      } else {
        await fetch('https://peleg-admin/addPlayerVehicle', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json; charset=UTF-8' },
          body: JSON.stringify({
            playerId,
            identifier: playerIdentifier,
            model: onlineQuickVehicleModel.trim(),
            plate: onlineQuickVehiclePlate.trim().toUpperCase(),
            garage: onlineQuickVehicleGarage.trim() || 'Legion Square'
          })
        });
      }
    } catch (error) {
      console.error('Failed online quick give action:', error);
    } finally {
      setIsOnlineQuickGiveSubmitting(false);
    }
  };

  const submitTargetedUtilityAction = async (commandId: TargetedUtilityCommandId) => {
    if (isInlineCommandSubmitting) return;

    const targetId = parseSourceInput(utilityActionTargets[commandId] || '');
    const isTargeted = typeof targetId === 'number' && targetId > 0;
    let endpoint = '';
    let payload: Record<string, any> = {};

    if (commandId === 'heal') {
      endpoint = isTargeted ? 'healPlayer' : 'healSelf';
      payload = isTargeted ? { playerId: targetId } : {};
    } else if (commandId === 'revive') {
      endpoint = isTargeted ? 'revivePlayer' : 'reviveSelf';
      payload = isTargeted ? { playerId: targetId } : {};
    } else if (commandId === 'armor') {
      endpoint = 'giveArmor';
      payload = isTargeted ? { playerId: targetId } : {};
    } else if (commandId === 'suicide') {
      endpoint = 'suicide';
      payload = isTargeted ? { playerId: targetId } : {};
    } else if (commandId === 'repair') {
      endpoint = 'repairVehicle';
      payload = isTargeted ? { playerId: targetId } : {};
    } else if (commandId === 'clean') {
      endpoint = 'cleanVehicle';
      payload = isTargeted ? { playerId: targetId } : {};
    } else if (commandId === 'fuel') {
      endpoint = 'fuelVehicle';
      payload = isTargeted ? { playerId: targetId } : {};
    } else if (commandId === 'teleport') {
      if (!isTargeted) {
        openTeleport();
        return;
      }
      endpoint = 'teleportToPlayer';
      payload = { playerId: targetId };
    }

    if (!endpoint) return;

    setIsInlineCommandSubmitting(true);
    try {
      await fetch(`https://peleg-admin/${endpoint}`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify(payload)
      });
    } catch (error) {
      console.error(`Failed to run utility action ${commandId}:`, error);
    } finally {
      setIsInlineCommandSubmitting(false);
    }
  };

  const handleDragStart = (event: React.MouseEvent<HTMLDivElement>) => {
    event.preventDefault();
    const offsetX = event.clientX - menuPosition.x;
    const offsetY = event.clientY - menuPosition.y;
    dragOffsetRef.current = { x: offsetX, y: offsetY };
    setIsDragging(true);
  };

  // Define commands
  const commands: Command[] = [
    // Player commands
    { id: 'noclip', name: 'Noclip', description: 'Toggle noclip mode', icon: 'fa-ghost', category: 'player', action: () => toggleNoclip(), isToggle: true, enabled: toggleStates.noclip },
    { id: 'godmode', name: 'God Mode', description: 'Become invincible', icon: 'fa-shield-halved', category: 'player', action: () => toggleGodMode(), isToggle: true, enabled: toggleStates.godmode },
    { id: 'invisible', name: 'Invisible', description: 'Become invisible to others', icon: 'fa-eye-slash', category: 'player', action: () => toggleInvisible(), isToggle: true, enabled: toggleStates.invisible },
    { id: 'superJump', name: 'Super Jump', description: 'Jump higher than normal', icon: 'fa-arrow-up', category: 'player', action: () => toggleSuperJump(), isToggle: true, enabled: toggleStates.superJump },
    { id: 'fastRun', name: 'Fast Run', description: 'Run at increased speed', icon: 'fa-person-running', category: 'player', action: () => toggleFastRun(), isToggle: true, enabled: toggleStates.fastRun },
    { id: 'noRagdoll', name: 'No Ragdoll', description: 'Prevent falling over', icon: 'fa-user-slash', category: 'player', action: () => toggleNoRagdoll(), isToggle: true, enabled: toggleStates.noRagdoll },
    { id: 'infiniteAmmo', name: 'Infinite Ammo', description: 'Never run out of ammo', icon: 'fa-infinity', category: 'player', action: () => toggleInfiniteAmmo(), isToggle: true, enabled: toggleStates.infiniteAmmo },
    { id: 'nightVision', name: 'Night Vision', description: 'See in the dark', icon: 'fa-moon', category: 'player', action: () => toggleNightVision(), isToggle: true, enabled: toggleStates.nightVision },
    { id: 'thermalVision', name: 'Thermal Vision', description: 'See heat signatures', icon: 'fa-temperature-half', category: 'player', action: () => toggleThermalVision(), isToggle: true, enabled: toggleStates.thermalVision },
    { id: 'revive', name: 'Revive', description: 'Select source, defaults to self', icon: 'fa-heart-pulse', category: 'player', action: () => toggleInlineCommandPanel('revive') },
    { id: 'heal', name: 'Heal', description: 'Select source, defaults to self', icon: 'fa-kit-medical', category: 'player', action: () => toggleInlineCommandPanel('heal') },
    { id: 'armor', name: 'Give Armor', description: 'Select source, defaults to self', icon: 'fa-shield', category: 'player', action: () => toggleInlineCommandPanel('armor') },
    { id: 'suicide', name: 'Suicide', description: 'Select source, defaults to self', icon: 'fa-skull', category: 'player', action: () => toggleInlineCommandPanel('suicide') },
    
    // Utility commands
    { id: 'repair', name: 'Repair Vehicle', description: 'Select source, defaults to self', icon: 'fa-wrench', category: 'utility', action: () => toggleInlineCommandPanel('repair') },
    { id: 'clean', name: 'Clean Vehicle', description: 'Select source, defaults to self', icon: 'fa-spray-can', category: 'utility', action: () => toggleInlineCommandPanel('clean') },
    { id: 'fuel', name: 'Fuel Vehicle', description: 'Select source, defaults to self', icon: 'fa-gas-pump', category: 'utility', action: () => toggleInlineCommandPanel('fuel') },
    { id: 'teleport', name: 'Teleport', description: 'Select source (self opens coords modal)', icon: 'fa-location-arrow', category: 'utility', action: () => toggleInlineCommandPanel('teleport') },
    { id: 'coords', name: 'Copy Coords', description: 'Copy current coordinates', icon: 'fa-copy', category: 'utility', action: () => copyCoords() },
    { id: 'vector2', name: 'Copy Vector2', description: 'Copy Vector2 coordinates', icon: 'fa-vector-square', category: 'utility', action: () => copySelectedVector() },
    { id: 'waypoint', name: 'TP to Waypoint', description: 'Teleport to map waypoint', icon: 'fa-flag', category: 'utility', action: () => teleportToWaypoint() },
    { id: 'deleteVehicles', name: 'Delete Vehicles', description: 'Delete nearby vehicles', icon: 'fa-car', category: 'utility', action: () => setPendingDeleteConfirm('vehicles') },
    { id: 'deleteObjects', name: 'Delete Objects', description: 'Delete nearby objects', icon: 'fa-cube', category: 'utility', action: () => setPendingDeleteConfirm('objects') },
    { id: 'deletePeds', name: 'Delete Peds', description: 'Delete nearby peds', icon: 'fa-user', category: 'utility', action: () => deletePeds() },
    { id: 'showCoords', name: 'Show Coords', description: 'Display coordinates on screen', icon: 'fa-map-marker-alt', category: 'utility', action: () => toggleShowCoords(), isToggle: true, enabled: toggleStates.showCoords },
    { id: 'quickGiveItem', name: 'Give Item', description: 'Expand and send an item to a source (defaults to self)', icon: 'fa-gift', category: 'utility', action: () => toggleInlineCommandPanel('quickGiveItem') },
    { id: 'quickGiveMoney', name: 'Give Money', description: 'Expand and send money to a source (defaults to self)', icon: 'fa-money-bill-wave', category: 'utility', action: () => toggleInlineCommandPanel('quickGiveMoney') },
    { id: 'quickGiveVehicle', name: 'Give Vehicle', description: 'Expand and send a vehicle to a source (defaults to self)', icon: 'fa-car-side', category: 'utility', action: () => toggleInlineCommandPanel('quickGiveVehicle') },
    
  ];

  // Filter commands based on tab and search
  const filteredCommands = useMemo(() => {
    let result = commands;
    
    if (activeTab === 'favorites') {
      result = commands.filter(cmd => favorites.includes(cmd.id));
    } else if (activeTab !== 'all') {
      result = commands.filter(cmd => cmd.category === activeTab);
    }
    
    if (searchQuery.trim()) {
      const query = searchQuery.toLowerCase();
      result = result.filter(cmd => 
        cmd.name.toLowerCase().includes(query) || 
        cmd.description?.toLowerCase().includes(query)
      );
    }
    
    return result;
  }, [activeTab, searchQuery, favorites, commands, toggleStates]);

  // Command action handlers
  const requestPlayerState = useCallback(() => {
    try {
      fetch('https://peleg-admin/getPlayerState', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify({})
      });
    } catch {}
  }, []);

  const toggleSelfState = useCallback(
    async (key: keyof typeof toggleStates, endpoint: string) => {
      const previousState = !!toggleStates[key];
      const nextState = !previousState;

      setToggleStates((prev) => ({ ...prev, [key]: nextState }));

      try {
        const response = await fetch(`https://peleg-admin/${endpoint}`, {
          method: 'POST',
          headers: { 'Content-Type': 'application/json; charset=UTF-8' },
          body: JSON.stringify({ enabled: nextState })
        });

        let payload: any = null;
        try {
          payload = await response.json();
        } catch {}

        const failed =
          !response.ok ||
          (payload && typeof payload === 'object' && payload.status && payload.status !== 'ok');

        if (failed) {
          setToggleStates((prev) => ({ ...prev, [key]: previousState }));
        }
      } catch {
        setToggleStates((prev) => ({ ...prev, [key]: previousState }));
      } finally {
        if (key !== 'showCoords') {
          requestPlayerState();
        }
      }
    },
    [requestPlayerState, toggleStates]
  );

  const toggleNoclip = () => { void toggleSelfState('noclip', 'toggleNoclip'); };
  const toggleGodMode = () => { void toggleSelfState('godmode', 'toggleGodmode'); };
  const toggleInvisible = () => { void toggleSelfState('invisible', 'toggleInvisible'); };
  const toggleSuperJump = () => { void toggleSelfState('superJump', 'toggleSuperJump'); };
  const toggleFastRun = () => { void toggleSelfState('fastRun', 'toggleFastRun'); };
  const toggleInfiniteAmmo = () => { void toggleSelfState('infiniteAmmo', 'toggleInfiniteAmmo'); };
  const toggleNoRagdoll = () => { void toggleSelfState('noRagdoll', 'toggleNoRagdoll'); };
  const toggleNightVision = () => { void toggleSelfState('nightVision', 'toggleNightVision'); };
  const toggleThermalVision = () => { void toggleSelfState('thermalVision', 'toggleThermalVision'); };
  const toggleShowCoords = () => { void toggleSelfState('showCoords', 'toggleShowCoords'); };

  const openTeleport = () => {
    setShowTeleportModal(true);
    fetch('https://peleg-admin/setNuiFocus', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({ enabled: true, mouse: true })
    });
  };

  const copyCoords = () => {
    fetch('https://peleg-admin/copyCoords', { method: 'POST' });
  };

  const copySelectedVector = () => {
    const endpoint = selectedVectorType === 'Vector2' ? 'copyVector2' : 
                    selectedVectorType === 'Vector3' ? 'copyVector3' : 'copyVector4';
    fetch(`https://peleg-admin/${endpoint}`, { method: 'POST' });
  };

  const teleportToWaypoint = () => {
    fetch('https://peleg-admin/teleportToWaypoint', { method: 'POST' });
  };

  const deleteVehicles = () => {
    fetch('https://peleg-admin/deleteAllVehicles', { method: 'POST' });
  };

  const deleteObjects = () => {
    fetch('https://peleg-admin/deleteAllObjects', { method: 'POST' });
  };

  const deletePeds = () => {
    fetch('https://peleg-admin/deleteAllPeds', { method: 'POST' });
  };

  const confirmPendingDelete = () => {
    if (pendingDeleteConfirm === 'vehicles') {
      deleteVehicles();
    } else if (pendingDeleteConfirm === 'objects') {
      deleteObjects();
    }
    setPendingDeleteConfirm(null);
  };

  // Handle teleport to coords
  const handleTeleportToCoords = () => {
    const x = parseFloat(teleportCoords.x);
    const y = parseFloat(teleportCoords.y);
    const z = parseFloat(teleportCoords.z);
    
    if (!isNaN(x) && !isNaN(y) && !isNaN(z)) {
      fetch('https://peleg-admin/teleportToCoords', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify({ x, y, z })
      });
      setShowTeleportModal(false);
      setTeleportCoords({ x: '', y: '', z: '' });
    }
  };

  const playerActionLabels: Record<PlayerActionId, string> = {
    spectate: 'Spectate',
    cuff: 'Cuff',
    teleport: 'Teleport to Player',
    goto: 'Go to Player',
    bring: 'Bring Player',
    freeze: 'Freeze',
    kill: 'Kill',
    revive: 'Revive',
    ban: 'Ban',
    kick: 'Kick',
    warn: 'Warn',
    adminjail: 'Admin Jail',
    comserve: 'Comserve'
  };

  // Player action handlers
  const spectatePlayer = (playerId: number) => {
    const key = `spectate_${playerId}`;
    const newState = !playerToggleStates[key];
    setPlayerToggleStates(prev => ({ ...prev, [key]: newState }));
    fetch('https://peleg-admin/spectatePlayer', { 
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ playerId, enabled: newState })
    });
  };

  const cuffPlayer = (playerId: number) => {
    fetch('https://peleg-admin/cuffPlayer', { 
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ playerId })
    });
  };

  const teleportToPlayer = (playerId: number) => {
    fetch('https://peleg-admin/teleportToPlayer', { 
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ playerId })
    });
  };

  const bringPlayer = (playerId: number) => {
    fetch('https://peleg-admin/bringPlayer', { 
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ playerId })
    });
  };

  const freezePlayer = (playerId: number) => {
    const key = `freeze_${playerId}`;
    const newState = !playerToggleStates[key];
    setPlayerToggleStates(prev => ({ ...prev, [key]: newState }));
    fetch('https://peleg-admin/freezePlayer', { 
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ playerId, enabled: newState })
    });
  };

  const killPlayer = (playerId: number) => {
    fetch('https://peleg-admin/killPlayer', { 
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ playerId })
    });
  };

  const revivePlayer = (playerId: number) => {
    fetch('https://peleg-admin/revivePlayer', { 
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ playerId })
    });
  };

  const banPlayer = (playerId: number) => {
    const player = onlinePlayers.find(p => p.id === playerId);
    setActionFormData({
      reason: '',
      duration: '1d',
      playerId,
      playerName: player?.name || 'Unknown Player'
    });
    setShowBanModal(true);
    fetch('https://peleg-admin/setNuiFocus', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({ enabled: true, mouse: true })
    });
  };

  const kickPlayer = (playerId: number) => {
    const player = onlinePlayers.find(p => p.id === playerId);
    setActionFormData({
      reason: '',
      duration: '',
      playerId,
      playerName: player?.name || 'Unknown Player'
    });
    setShowKickModal(true);
    fetch('https://peleg-admin/setNuiFocus', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({ enabled: true, mouse: true })
    });
  };

  const warnPlayer = (playerId: number) => {
    const player = onlinePlayers.find(p => p.id === playerId);
    setActionFormData({
      reason: '',
      duration: '1d',
      playerId,
      playerName: player?.name || 'Unknown Player'
    });
    setShowWarnModal(true);
    fetch('https://peleg-admin/setNuiFocus', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({ enabled: true, mouse: true })
    });
  };

  const adminJailPlayer = (playerId: number) => {
    const player = onlinePlayers.find(p => p.id === playerId);
    setActionFormData({
      reason: '',
      duration: '1d',
      playerId,
      playerName: player?.name || 'Unknown Player'
    });
    setShowAdminJailModal(true);
    fetch('https://peleg-admin/setNuiFocus', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({ enabled: true, mouse: true })
    });
  };

  const comservePlayer = (playerId: number) => {
    const player = onlinePlayers.find(p => p.id === playerId);
    setComserveApplyClothing(false);
    setActionFormData({
      reason: '',
      duration: '10',
      playerId,
      playerName: player?.name || 'Unknown Player'
    });
    setShowComserveModal(true);
    fetch('https://peleg-admin/setNuiFocus', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({ enabled: true, mouse: true })
    });
  };

  // Action execution handlers
  const executeBan = () => {
    if (!actionFormData.reason.trim()) return;
    
    let duration: string | number = actionFormData.duration;
    
    if (duration !== 'permanent') {
      const unit = duration.charAt(duration.length - 1);
      const value = parseInt(duration.slice(0, -1));
      
      if (unit === 'h') {
        duration = value;
      } else if (unit === 'd') {
        duration = value * 24;
      }
    } else {
      duration = 0;
    }
    
    fetch('https://peleg-admin/banPlayer', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        playerId: actionFormData.playerId,
        reason: actionFormData.reason,
        duration: duration
      })
    });
    
    setShowBanModal(false);
    setActionFormData({ reason: '', duration: '1d', playerId: 0, playerName: '' });
    fetch('https://peleg-admin/setNuiFocusKeepInput', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({ enabled: true })
    });
  };

  const executeWarn = () => {
    if (!actionFormData.reason.trim()) return;
    
    let duration: string | number = actionFormData.duration;
    
    if (duration !== 'permanent') {
      const unit = duration.charAt(duration.length - 1);
      const value = parseInt(duration.slice(0, -1));
      
      if (unit === 'h') {
        duration = value;
      } else if (unit === 'd') {
        duration = value * 24;
      }
    } else {
      duration = 0;
    }
    
    fetch('https://peleg-admin/warnPlayer', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        playerId: actionFormData.playerId,
        reason: actionFormData.reason,
        duration: duration
      })
    });
    
    setShowWarnModal(false);
    setActionFormData({ reason: '', duration: '1d', playerId: 0, playerName: '' });
    fetch('https://peleg-admin/setNuiFocusKeepInput', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({ enabled: true })
    });
  };

  const executeKick = () => {
    if (!actionFormData.reason.trim()) return;
    
    fetch('https://peleg-admin/kickPlayer', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        playerId: actionFormData.playerId,
        reason: actionFormData.reason
      })
    });
    
    setShowKickModal(false);
    setActionFormData({ reason: '', duration: '', playerId: 0, playerName: '' });
    fetch('https://peleg-admin/setNuiFocusKeepInput', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({ enabled: true })
    });
  };

  const executeAdminJail = () => {
    if (!actionFormData.reason.trim()) return;
    
    let duration: string | number = actionFormData.duration;
    
    if (duration !== 'permanent') {
      const unit = duration.charAt(duration.length - 1);
      const value = parseInt(duration.slice(0, -1));

      if (unit === 'm') {
        duration = value;
      } else if (unit === 'h') {
        duration = value * 60;
      } else if (unit === 'd') {
        duration = value * 24 * 60;
      }
    } else {
      duration = 0;
    }
    
    fetch('https://peleg-admin/adminJailPlayer', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        playerId: actionFormData.playerId,
        reason: actionFormData.reason,
        duration: duration
      })
    });
    
    setShowAdminJailModal(false);
    setActionFormData({ reason: '', duration: '1d', playerId: 0, playerName: '' });
    fetch('https://peleg-admin/setNuiFocusKeepInput', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({ enabled: true })
    });
  };

  const executeComserve = () => {
    if (!actionFormData.reason.trim()) return;

    const tasks = Math.max(1, Number.parseInt(actionFormData.duration || '1', 10) || 1);
    fetch('https://peleg-admin/comservePlayer', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        playerId: actionFormData.playerId,
        reason: actionFormData.reason,
        tasks,
        applyClothing: comserveApplyClothing
      })
    });

    setShowComserveModal(false);
    setComserveApplyClothing(false);
    setActionFormData({ reason: '', duration: '10', playerId: 0, playerName: '' });
    fetch('https://peleg-admin/setNuiFocusKeepInput', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json; charset=UTF-8' },
      body: JSON.stringify({ enabled: true })
    });
  };

  const filterOnlinePlayers = useCallback((players: Player[]) => {
    return players
      .filter((player) => {
        if (!player) return false;
        if ((player as any).isOnline === false) return false;
        const id = Number((player as any).id ?? (player as any).source ?? 0);
        return Number.isFinite(id) && id > 0;
      })
      .map((player) => ({
        ...player,
        id: Number((player as any).id ?? (player as any).source ?? 0)
      }));
  }, []);

  const arePlayersEquivalent = useCallback((a: Player[], b: Player[]) => {
    if (a === b) return true;
    if (a.length !== b.length) return false;

    for (let i = 0; i < a.length; i += 1) {
      const left = a[i] as any;
      const right = b[i] as any;
      if (!left || !right) return false;
      if (Number(left.id) !== Number(right.id)) return false;
      if (String(left.name || '') !== String(right.name || '')) return false;
      if (Number(left.ping || 0) !== Number(right.ping || 0)) return false;
      if (Number(left.health || 0) !== Number(right.health || 0)) return false;
      if (Number(left.armor || 0) !== Number(right.armor || 0)) return false;
      if (Boolean(left.isOnline !== false) !== Boolean(right.isOnline !== false)) return false;
    }

    return true;
  }, []);

  const applyIncomingPlayers = useCallback((players: unknown) => {
    if (!Array.isArray(players)) return;
    const normalized = filterOnlinePlayers(players as Player[]);
    setOnlinePlayers((prev) => (arePlayersEquivalent(prev, normalized) ? prev : normalized));
  }, [arePlayersEquivalent, filterOnlinePlayers]);

  // NUI Event handlers
  useNuiEvent('updatePlayerList', (data: any) => {
    const players = data?.players || data;
    applyIncomingPlayers(players);
  });

  useNuiEvent('setPlayers', (data: any) => {
    const players = data?.players || data;
    applyIncomingPlayers(players);
  });

  useNuiEvent('updatePlayerState', (data: any) => {
    const state = data?.playerState || data;
    if (state && typeof state === 'object') {
      setPlayerState(prev => ({ ...prev, ...state }));
      setToggleStates(prev => ({
        ...prev,
        noclip: !!state.noclip,
        godmode: !!state.godmode,
        invisible: !!state.invisible,
        superJump: !!state.superJump,
        fastRun: !!state.fastRun,
        infiniteAmmo: !!state.infiniteAmmo,
        noRagdoll: !!state.noRagdoll,
        nightVision: !!state.nightVision,
        thermalVision: !!state.thermalVision
      }));
    }
  });

  useNuiEvent('updateSpectateState', (data: any) => {
    try {
      const active = !!data?.active;
      const targetId = Number(data?.targetId || 0);
      if (!Number.isFinite(targetId) || targetId <= 0) return;
      const key = `spectate_${targetId}`;
      setPlayerToggleStates(prev => ({ ...prev, [key]: active }));
    } catch {}
  });

  useNuiEvent('updatePlayer', (data: Player) => {
    setOnlinePlayers((prev) => {
      const next = prev
        .map((p) => (p.id === data.id ? data : p))
        .filter((p) => (p as any).isOnline !== false);
      return arePlayersEquivalent(prev, next) ? prev : next;
    });
  });

  useNuiEvent('updatePlayerMoney', (data: any) => {
    if (!data) return;
    const incomingPlayerId = toServerId(data.playerId ?? data.id ?? data.source);
    if (!incomingPlayerId) return;

    setHoveredPlayer((prev) => {
      if (!prev || !isSamePlayerId(prev.id ?? (prev as any).source, incomingPlayerId)) return prev;
      const moneyData = data.money || {};
      return {
        ...prev,
        cash: Number.isFinite(Number(moneyData.cash)) ? Number(moneyData.cash) : prev.cash,
        bank: Number.isFinite(Number(moneyData.bank)) ? Number(moneyData.bank) : prev.bank
      };
    });

    if (hoveredPlayer && isSamePlayerId(hoveredPlayer.id ?? hoveredPlayer.source, incomingPlayerId)) {
      setHoveredPlayerMoney(data.money || {});
    }
  });

  useNuiEvent('updatePlayerData', (data: any) => {
    if (!data) return;
    const incomingPlayerRaw = data.player || data;
    const incomingPlayer = normalizeHoverPlayerData(incomingPlayerRaw);
    const incomingPlayerId = toServerId(incomingPlayer.id ?? incomingPlayer.source);
    if (!incomingPlayerId) return;

    setHoveredPlayer((prev) => {
      if (!prev || !isSamePlayerId(prev.id ?? (prev as any).source, incomingPlayerId)) return prev;
      return { ...prev, ...incomingPlayer };
    });

    const incomingMoney = (incomingPlayerRaw && incomingPlayerRaw.money) || {};
    if (hoveredPlayer && isSamePlayerId(hoveredPlayer.id ?? hoveredPlayer.source, incomingPlayerId) && Object.keys(incomingMoney).length > 0) {
      setHoveredPlayerMoney({
        cash: Number.isFinite(Number(incomingMoney.cash)) ? Number(incomingMoney.cash) : hoveredPlayerMoney.cash,
        bank: Number.isFinite(Number(incomingMoney.bank)) ? Number(incomingMoney.bank) : hoveredPlayerMoney.bank,
        crypto: Number.isFinite(Number(incomingMoney.crypto)) ? Number(incomingMoney.crypto) : hoveredPlayerMoney.crypto
      });
    }
  });

  // Fetch online players
  const fetchOnlinePlayers = useCallback(async () => {
    try {
      const response = await fetch('https://peleg-admin/getOnlinePlayers', { method: 'POST' });
      if (!response.ok) return;
      
      const text = await response.text();
      if (!text) return;
      
      const data = JSON.parse(text);
      const players = data?.players || data;
      applyIncomingPlayers(players);
    } catch (error) {
      console.error('Failed to fetch online players:', error);
    }
  }, [applyIncomingPlayers]);

  const fetchHoveredPlayerMoney = (player: Player) => {
    try {
      fetch('https://peleg-admin/getPlayerMoney', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify({ playerId: player.id, isOffline: false })
      })
        .then(async (response) => {
          try {
            return await response.json();
          } catch {
            return null;
          }
        })
        .then((payload) => {
          if (!payload || payload.status !== 'ok' || !payload.money) return;
          setHoveredPlayer((prev) => {
            if (!prev || !isSamePlayerId(prev.id ?? (prev as any).source, player.id)) return prev;
            return {
              ...prev,
              cash: Number.isFinite(Number(payload.money.cash)) ? Number(payload.money.cash) : prev.cash,
              bank: Number.isFinite(Number(payload.money.bank)) ? Number(payload.money.bank) : prev.bank
            };
          });
          setHoveredPlayerMoney({
            cash: Number(payload.money.cash) || 0,
            bank: Number(payload.money.bank) || 0,
            crypto: Number(payload.money.crypto) || 0
          });
        })
        .catch(() => {});
    } catch {}
  };

  const fetchHoveredPlayerData = (player: Player) => {
    try {
      fetch('https://peleg-admin/getPlayerData', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify({ playerId: player.id, isOffline: false })
      })
        .then(async (response) => {
          try {
            return await response.json();
          } catch {
            return null;
          }
        })
        .then((payload) => {
          const rawPlayer = payload?.player || payload;
          if (!rawPlayer || payload?.status === 'error') return;
          const normalized = normalizeHoverPlayerData(rawPlayer);
          setHoveredPlayer((prev) => {
            if (!prev || !isSamePlayerId(prev.id ?? (prev as any).source, player.id)) return prev;
            return { ...prev, ...normalized };
          });

          const money = rawPlayer.money || {};
          if (Object.keys(money).length > 0) {
            setHoveredPlayerMoney({
              cash: Number.isFinite(Number(money.cash)) ? Number(money.cash) : (Number(rawPlayer.cash) || 0),
              bank: Number.isFinite(Number(money.bank)) ? Number(money.bank) : (Number(rawPlayer.bank) || 0),
              crypto: Number.isFinite(Number(money.crypto)) ? Number(money.crypto) : (Number(rawPlayer.dirty_money) || 0)
            });
          }
        })
        .catch(() => {});
    } catch {}
  };

  const takePlayerScreenshot = (player: Player) => {
    if (playerScreenshots[player.id]) return;

    const spectateKey = `spectate_${player.id}`;
    const isSpectatingTarget = !!playerToggleStates[spectateKey];

    const setScreenshot = (url: string) => {
      setPlayerScreenshots(prev => ({ ...prev, [player.id]: url }));
    };

    const fetchServerScreenshot = () => {
      try {
        fetch('https://peleg-admin/screenshotPlayer', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json; charset=UTF-8' },
          body: JSON.stringify({ playerId: player.id })
        })
          .then(async response => {
            try {
              return await response.json();
            } catch {
              return null;
            }
          })
          .then(data => {
            if (data?.status === 'ok' && typeof data.url === 'string' && data.url.length > 0) {
              setScreenshot(data.url);
            }
          })
          .catch(err => console.error('Error taking player screenshot:', err));
      } catch {}
    };

    if (isSpectatingTarget) {
      const requestRendererScreenshot = async () => {
        try {
          const mr = (window as any).MainRender;
          if (!mr?.requestScreenshot) return null;
          const result = await mr.requestScreenshot();
          if (typeof result === 'string' && result.length > 0) return result;
        } catch {}
        return null;
      };
      requestRendererScreenshot()
        .then(url => { if (url) setScreenshot(url); else fetchServerScreenshot(); })
        .catch(() => fetchServerScreenshot());
      return;
    }

    fetchServerScreenshot();
  };

  useEffect(() => {
    if (!isVisible) return;
    setMenuPosition(prev => clampMenuPosition(prev.x, prev.y));
  }, [isVisible, clampMenuPosition]);

  useEffect(() => {
    const handleResize = () => {
      setMenuPosition(prev => clampMenuPosition(prev.x, prev.y));
    };

    window.addEventListener('resize', handleResize);
    return () => window.removeEventListener('resize', handleResize);
  }, [clampMenuPosition]);

  useEffect(() => {
    if (!isDragging) return;

    const handleMouseMove = (event: MouseEvent) => {
      const x = event.clientX - dragOffsetRef.current.x;
      const y = event.clientY - dragOffsetRef.current.y;
      setMenuPosition(clampMenuPosition(x, y));
    };

    const handleMouseUp = () => setIsDragging(false);

    document.addEventListener('mousemove', handleMouseMove);
    document.addEventListener('mouseup', handleMouseUp);
    return () => {
      document.removeEventListener('mousemove', handleMouseMove);
      document.removeEventListener('mouseup', handleMouseUp);
    };
  }, [clampMenuPosition, isDragging]);

  useEffect(() => {
    if (!selectedPlayer) return;
    setOnlineQuickGiveAction('item');
    setOnlineQuickItemName('');
    setOnlineQuickItemAmount('1');
    setOnlineQuickMoneyType('cash');
    setOnlineQuickMoneyAmount('1');
    setOnlineQuickVehicleModel('');
    setOnlineQuickVehiclePlate('');
    setOnlineQuickVehicleGarage('Legion Square');
    setIsOnlineQuickGiveSubmitting(false);
  }, [selectedPlayer?.id]);

  // Handle menu visibility
  useEffect(() => {
    if (isVisible) {
      fetch('https://peleg-admin/setNuiFocusKeepInput', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json; charset=UTF-8' },
        body: JSON.stringify({ enabled: true })
      });
      void fetchOnlinePlayers();
    }
  }, [fetchOnlinePlayers, isVisible]);

  useEffect(() => () => {
    if (itemSearchDebounceRef.current) window.clearTimeout(itemSearchDebounceRef.current);
    if (vehicleSearchDebounceRef.current) window.clearTimeout(vehicleSearchDebounceRef.current);
    itemSearchRequestRef.current += 1;
    vehicleSearchRequestRef.current += 1;
  }, []);

  // Drive the hover panel from keyboard
  useEffect(() => {
    if (!isVisible) return;
    if (currentCategory === 'players' && !selectedPlayer) {
      const p = onlinePlayers[selectedIndex];
      setHoveredPlayer((prev) => {
        if (!p) return null;
        const normalizedBase = normalizeHoverPlayerData(p);
        if (!prev || !isSamePlayerId(prev.id ?? (prev as any).source, normalizedBase.id ?? (normalizedBase as any).source)) {
          return normalizedBase;
        }
        return { ...prev, ...normalizedBase };
      });
      if (p) {
        const shouldRefreshHoverDetails = lastHoverPlayerIdRef.current !== p.id;
        lastHoverPlayerIdRef.current = p.id;
        if (!shouldRefreshHoverDetails) return;
        fetchHoveredPlayerMoney(p); 
        fetchHoveredPlayerData(p);
        takePlayerScreenshot(p);
      }
    } else {
      lastHoverPlayerIdRef.current = null;
      setHoveredPlayer(null);
      setHoveredPlayerMoney({});
    }
  }, [isVisible, currentCategory, selectedIndex, selectedPlayer, onlinePlayers]);

  useEffect(() => {
    if (!isVisible) return;
    
    setCurrentCategory(null);
    setSelectedIndex(0);
    setSelectedPlayer(null);
    setActiveCommandPanel(null);
    setActiveTab('all');
    setSearchQuery('');
    setUtilityTargetSource('');
    setUtilityItemName('');
    setUtilityItemAmount('1');
    setUtilityMoneyType('cash');
    setUtilityMoneyAmount('1');
    setUtilityVehicleSource('');
    setUtilityVehicleModel('');

    requestPlayerState();

    const interval = setInterval(() => {
      requestPlayerState();
    }, 5000);

    return () => clearInterval(interval);
  }, [isVisible, requestPlayerState]);

  // Focus search input when tab changes
  useEffect(() => {
    if (isVisible && !currentCategory) {
      searchInputRef.current?.focus();
    }
  }, [activeTab, isVisible, currentCategory]);

  // Reset selected index when filters change
  useEffect(() => {
    setSelectedIndex(0);
  }, [activeTab, searchQuery]);

  // Scroll to selected item
  const scrollToSelected = (index: number) => {
    if (!contentRef.current) return;
    const items = contentRef.current.querySelectorAll('[data-item-index]');
    const selectedItem = items[index] as HTMLElement;
    if (selectedItem) {
      selectedItem.scrollIntoView({ behavior: 'smooth', block: 'nearest' });
    }
  };

  // Fetch players when players category is opened
  useEffect(() => {
    if (currentCategory === 'players') {
      fetchOnlinePlayers();
    }
  }, [currentCategory, fetchOnlinePlayers]);

  // Keyboard navigation
  useEffect(() => {
    if (!isVisible || modalOpen) return;

    const handleKeyDown = (e: KeyboardEvent) => {
      if (modalOpen) return;

      const target = e.target as HTMLElement | null;
      const isTypingTarget = !!target && (
        target.tagName === 'INPUT' ||
        target.tagName === 'TEXTAREA' ||
        target.tagName === 'SELECT' ||
        target.isContentEditable
      );

      // Keep normal typing behavior inside form fields.
      if (isTypingTarget && e.key !== 'Escape') {
        return;
      }
      
      const currentItems = currentCategory === 'players' 
        ? (selectedPlayer ? playerActionItems : onlinePlayers)
        : filteredCommands;

      switch (e.key) {
        case 'ArrowUp':
          e.preventDefault();
          setSelectedIndex(prev => {
            const newIndex = prev > 0 ? prev - 1 : currentItems.length - 1;
            setTimeout(() => scrollToSelected(newIndex), 0);
            return newIndex;
          });
          break;
        case 'ArrowDown':
          e.preventDefault();
          setSelectedIndex(prev => {
            const newIndex = prev < currentItems.length - 1 ? prev + 1 : 0;
            setTimeout(() => scrollToSelected(newIndex), 0);
            return newIndex;
          });
          break;
        case 'PageUp':
          e.preventDefault();
          setSelectedIndex(prev => {
            const newIndex = Math.max(0, prev - 5);
            setTimeout(() => scrollToSelected(newIndex), 0);
            return newIndex;
          });
          break;
        case 'PageDown':
          e.preventDefault();
          setSelectedIndex(prev => {
            const newIndex = Math.min(currentItems.length - 1, prev + 5);
            setTimeout(() => scrollToSelected(newIndex), 0);
            return newIndex;
          });
          break;
        case 'Enter':
          e.preventDefault();
          if (currentCategory === 'players') {
            if (selectedPlayer) {
              const action = currentItems[selectedIndex] as PlayerActionId;
              const playerId = selectedPlayer.id;
              switch (action) {
                case 'spectate': spectatePlayer(playerId); break;
                case 'cuff': cuffPlayer(playerId); break;
                case 'teleport': teleportToPlayer(playerId); break;
                case 'goto': teleportToPlayer(playerId); break;
                case 'bring': bringPlayer(playerId); break;
                case 'freeze': freezePlayer(playerId); break;
                case 'kill': killPlayer(playerId); break;
                case 'revive': revivePlayer(playerId); break;
                case 'ban': banPlayer(playerId); break;
                case 'kick': kickPlayer(playerId); break;
                case 'warn': warnPlayer(playerId); break;
                case 'adminjail': adminJailPlayer(playerId); break;
                case 'comserve': comservePlayer(playerId); break;
              }
            } else {
              const player = currentItems[selectedIndex] as Player;
              if (player) {
                setSelectedPlayer(player);
                setSelectedIndex(0);
              }
            }
          } else {
            const command = currentItems[selectedIndex] as Command;
            if (command) {
              command.action();
            }
          }
          break;
        case 'Backspace':
          e.preventDefault();
          if (currentCategory === 'players' && selectedPlayer) {
            setSelectedPlayer(null);
            setSelectedIndex(0);
          } else if (currentCategory) {
            setCurrentCategory(null);
            setSelectedIndex(0);
          }
          break;
        case 'Escape':
          e.preventDefault();
          if (currentCategory) {
            setCurrentCategory(null);
            setSelectedIndex(0);
          } else {
            onClose();
          }
          break;
      }
    };

    document.addEventListener('keydown', handleKeyDown);
    return () => document.removeEventListener('keydown', handleKeyDown);
  }, [isVisible, modalOpen, selectedIndex, currentCategory, selectedPlayer, onlinePlayers, filteredCommands, onClose]);

  useEffect(() => {
    if (!isVisible) return;
    const idx = selectedIndex;
    setTimeout(() => scrollToSelected(idx), 0);
  }, [selectedIndex, currentCategory, selectedPlayer, isVisible]);

  const tabs = [
    { id: 'all', label: 'All', icon: 'fa-list' },
    { id: 'player', label: 'Player', icon: 'fa-user' },
    { id: 'utility', label: 'Utility', icon: 'fa-tools' },
    { id: 'favorites', label: 'Favorites', icon: 'fa-star' },
  ] as const;

  const hoverPanelPosition = useMemo(() => {
    const panelWidth = 288;
    const panelHeight = 360;
    const spacing = 12;
    const fallbackLeft = menuPosition.x - panelWidth - spacing;
    let left = menuPosition.x + QUICK_MENU_WIDTH + spacing;
    let top = menuPosition.y + 64;

    if (left + panelWidth > window.innerWidth - QUICK_MENU_MARGIN) {
      left = Math.max(QUICK_MENU_MARGIN, fallbackLeft);
    }

    if (top + panelHeight > window.innerHeight - QUICK_MENU_MARGIN) {
      top = Math.max(QUICK_MENU_MARGIN, window.innerHeight - panelHeight - QUICK_MENU_MARGIN);
    }

    return { left, top };
  }, [menuPosition.x, menuPosition.y]);

  if (!isVisible) return null;

  return (
    <div className={`theme-scope theme-${theme}`}>
      {/* Main Quick Menu */}
      <div
        ref={menuRef}
        className={`fixed z-50 theme-scope theme-${theme} quickmenu-theme bg-[#1a1d24] border border-[#2f333d] rounded shadow-2xl overflow-hidden flex flex-col`}
        style={{
          left: `${menuPosition.x}px`,
          top: `${menuPosition.y}px`,
          width: `${QUICK_MENU_WIDTH}px`,
          height: `${QUICK_MENU_HEIGHT}px`,
          userSelect: isDragging ? 'none' : 'auto'
        }}
      >
        <div
          className={`h-8 px-4 flex items-center justify-center border-b border-[#2f333d] bg-[#111318] text-[#9ca3af] text-xs tracking-wide ${isDragging ? 'cursor-grabbing' : 'cursor-grab'}`}
          onMouseDown={handleDragStart}
        >
          <i className="fa-solid fa-grip-lines mr-2 text-[10px]"></i>
          Drag Quick Menu
        </div>

        {/* Header with tabs */}
        <div className="flex items-center justify-between px-4 py-3 border-b border-[#2f333d] bg-[#16181e]">
          <div className="flex items-center space-x-1">
            {tabs.map((tab) => (
              <button
                key={tab.id}
                onClick={() => {
                  setActiveTab(tab.id);
                  setCurrentCategory(null);
                }}
                className={`px-3 py-1.5 text-xs font-medium rounded transition-colors ${
                  activeTab === tab.id && !currentCategory
                    ? 'bg-[#3a4049] text-white'
                    : 'text-[#9ca3af] hover:text-white hover:bg-[#2f333d]'
                }`}
              >
                {tab.label}
              </button>
            ))}
          </div>
          <button
            onClick={onClose}
            className="w-6 h-6 flex items-center justify-center text-[#6b7280] hover:text-white transition-colors"
          >
            <i className="fa-solid fa-xmark text-sm"></i>
          </button>
        </div>

        {/* Search bar */}
        {!currentCategory && (
          <div className="px-4 py-2 border-b border-[#2f333d] bg-[#1e2128]">
            <div className="relative">
              <i className="fa-solid fa-search absolute left-3 top-1/2 -translate-y-1/2 text-[#6b7280] text-xs"></i>
              <input
                ref={searchInputRef}
                type="text"
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                placeholder="Search commands..."
                className="w-full pl-8 pr-3 py-1.5 bg-[#16181e] border border-[#2f333d] rounded text-sm text-white placeholder-[#6b7280] focus:outline-none focus:border-[#3a4049]"
              />
            </div>
          </div>
        )}

        {/* Players category header */}
        {currentCategory === 'players' && (
          <div className="px-4 py-2 border-b border-[#2f333d] bg-[#1e2128] flex items-center justify-between">
            <div className="flex items-center space-x-2">
              <button
                onClick={() => {
                  setCurrentCategory(null);
                  setSelectedPlayer(null);
                }}
                className="text-[#9ca3af] hover:text-white transition-colors"
              >
                <i className="fa-solid fa-arrow-left text-sm"></i>
              </button>
              <span className="text-sm text-white font-medium">
                {selectedPlayer ? selectedPlayer.name : `Online Players (${onlinePlayers.length})`}
              </span>
            </div>
            {selectedPlayer && (
              <button
                onClick={() => setSelectedPlayer(null)}
                className="text-xs text-[#9ca3af] hover:text-white transition-colors"
              >
                Back to list
              </button>
            )}
          </div>
        )}

        {/* Content */}
        <div 
          ref={contentRef}
          className="flex-1 min-h-0 overflow-y-auto custom-scrollbar quickmenu-scrollbar"
        >
          {!currentCategory ? (
            // Command list
            <div className="py-1">
              {filteredCommands.length > 0 ? (
                filteredCommands.map((command, index) => {
                  const isSelected = selectedIndex === index;
                  const isExpanded = expandedCommand === command.id;
                  const isFavorite = favorites.includes(command.id);
                  const isEven = index % 2 === 0;
                  const isInlinePanelCommand = inlineCommandIds.includes(command.id as InlineCommandId);
                  const isInlinePanelOpen = activeCommandPanel === command.id;
                  
                  return (
                    <div
                      key={command.id}
                      data-item-index={index}
                      className={`${isEven ? 'bg-[#1a1d24]' : 'bg-[#1e2128]'} ${isSelected ? 'bg-[#252a33]' : ''}`}
                    >
                      <div
                        className="flex items-center px-4 py-3 cursor-pointer hover:bg-[#252a33] transition-colors"
                        onClick={() => {
                          setSelectedIndex(index);
                          command.action();
                        }}
                      >
                        {/* Star icon */}
                        <button
                          onClick={(e) => {
                            e.stopPropagation();
                            toggleFavorite(command.id);
                          }}
                          className={`mr-3 transition-colors ${isFavorite ? 'text-yellow-500' : 'text-[#3a4049] hover:text-yellow-500'}`}
                        >
                          <i className={`fa-${isFavorite ? 'solid' : 'regular'} fa-star text-xs`}></i>
                        </button>
                        
                        {/* Command icon */}
                        <div className="w-6 h-6 flex items-center justify-center mr-3">
                          <i className={`fa-solid ${command.icon} text-[#9ca3af] text-sm`}></i>
                        </div>
                        
                        {/* Command name */}
                        <span className="flex-1 text-[15px] text-white">{command.name}</span>
                        
                        {/* Toggle indicator */}
                        {command.isToggle && (
                          <div
                            className={`quick-toggle-track w-8 h-4 rounded-full mr-2 flex items-center ${command.enabled ? 'quick-toggle-track-on' : 'quick-toggle-track-off'}`}
                          >
                            <div
                              className={`quick-toggle-knob transition-transform ${command.enabled ? 'translate-x-4' : 'translate-x-0.5'}`}
                            ></div>
                          </div>
                        )}
                        
                        {/* Expand chevron */}
                        {command.description && !isInlinePanelCommand && (
                          <button
                            onClick={(e) => {
                              e.stopPropagation();
                              setExpandedCommand(isExpanded ? null : command.id);
                            }}
                            className="ml-2 text-[#6b7280] hover:text-white transition-colors"
                          >
                            <i className={`fa-solid fa-chevron-${isExpanded ? 'up' : 'down'} text-xs`}></i>
                          </button>
                        )}
                        {isInlinePanelCommand && (
                          <i className={`fa-solid fa-chevron-${isInlinePanelOpen ? 'up' : 'down'} text-xs text-[#6b7280] ml-2`}></i>
                        )}
                      </div>

                      {isInlinePanelOpen && command.id === 'quickGiveItem' && (
                        <div className="px-3 pb-3 pt-2 border-t border-[#2f333d] bg-[#16181e] space-y-2">
                          <CustomSelect
                            options={withSelectedPlayerFallback(sourceSelectOptions, utilityTargetSource)}
                            value={utilityTargetSource}
                            onChange={setUtilityTargetSource}
                            placeholder="Source (default: self)"
                            searchable={true}
                            size="sm"
                          />
                          <div className="grid grid-cols-2 gap-2">
                            <input
                              type="number"
                              min="1"
                              value={utilityItemAmount}
                              onChange={(e) => setUtilityItemAmount(e.target.value)}
                              className="px-2.5 py-1.5 bg-[#252a32] border border-[#2f333d] rounded text-xs text-white focus:outline-none focus:border-[#2f333d]"
                              placeholder="Amount (default: 1)"
                            />
                            <div className="text-[11px] text-[#9ca3af] flex items-center">Defaults: self / 1</div>
                          </div>
                          <CustomSelect
                            options={allItemOptions}
                            value={utilityItemName}
                            onChange={setUtilityItemName}
                            placeholder="Search item..."
                            searchable={true}
                            size="sm"
                            onOpen={() => { if (allItemOptions.length === 0) void fetchAllItems(''); }}
                            onSearchChange={queueItemSearch}
                            loading={isItemOptionsLoading}
                          />
                          <button
                            onClick={() => { void submitInlineGiveItem(); }}
                            disabled={isInlineCommandSubmitting || utilityItemName.trim() === ''}
                            className="w-full px-3 py-1.5 bg-white hover:bg-gray-200 text-black rounded text-xs font-medium transition-colors disabled:opacity-50 disabled:cursor-not-allowed"
                          >
                            Give Item
                          </button>
                        </div>
                      )}

                      {isInlinePanelOpen && command.id === 'quickGiveMoney' && (
                        <div className="px-3 pb-3 pt-2 border-t border-[#2f333d] bg-[#16181e] space-y-2">
                          <CustomSelect
                            options={withSelectedPlayerFallback(sourceSelectOptions, utilityTargetSource)}
                            value={utilityTargetSource}
                            onChange={setUtilityTargetSource}
                            placeholder="Source (default: self)"
                            searchable={true}
                            size="sm"
                          />
                          <div className="grid grid-cols-2 gap-2">
                            <input
                              type="number"
                              min="1"
                              value={utilityMoneyAmount}
                              onChange={(e) => setUtilityMoneyAmount(e.target.value)}
                              className="px-2.5 py-1.5 bg-[#252a32] border border-[#2f333d] rounded text-xs text-white focus:outline-none focus:border-[#2f333d]"
                              placeholder="Amount (default: 1)"
                            />
                            <CustomSelect
                              options={quickGiveMoneyTypeOptions}
                              value={utilityMoneyType}
                              onChange={(value) => setUtilityMoneyType(value as MoneyType)}
                              placeholder="Type"
                              searchable={false}
                              size="sm"
                            />
                          </div>
                          <button
                            onClick={() => { void submitInlineGiveMoney(); }}
                            disabled={isInlineCommandSubmitting}
                            className="w-full px-3 py-1.5 bg-white hover:bg-gray-200 text-black rounded text-xs font-medium transition-colors disabled:opacity-50 disabled:cursor-not-allowed"
                          >
                            Give Money
                          </button>
                        </div>
                      )}

                      {isInlinePanelOpen && command.id === 'quickGiveVehicle' && (
                        <div className="px-3 pb-3 pt-2 border-t border-[#2f333d] bg-[#16181e] space-y-2">
                          <CustomSelect
                            options={withSelectedPlayerFallback(sourceSelectOptions, utilityVehicleSource)}
                            value={utilityVehicleSource}
                            onChange={setUtilityVehicleSource}
                            placeholder="Source (default: self)"
                            searchable={true}
                            size="sm"
                          />
                          <CustomSelect
                            options={allVehicleOptions}
                            value={utilityVehicleModel}
                            onChange={setUtilityVehicleModel}
                            placeholder="Search vehicle model..."
                            searchable={true}
                            size="sm"
                            onOpen={() => { if (allVehicleOptions.length === 0) void fetchAllVehicles(''); }}
                            onSearchChange={queueVehicleSearch}
                            loading={isVehicleOptionsLoading}
                          />
                          <button
                            onClick={() => { void submitInlineGiveVehicle(); }}
                            disabled={isInlineCommandSubmitting || utilityVehicleModel.trim() === ''}
                            className="w-full px-3 py-1.5 bg-white hover:bg-gray-200 text-black rounded text-xs font-medium transition-colors disabled:opacity-50 disabled:cursor-not-allowed"
                          >
                            Give Vehicle
                          </button>
                        </div>
                      )}

                      {isInlinePanelOpen && (
                        command.id === 'heal' ||
                        command.id === 'revive' ||
                        command.id === 'armor' ||
                        command.id === 'suicide' ||
                        command.id === 'repair' ||
                        command.id === 'clean' ||
                        command.id === 'fuel' ||
                        command.id === 'teleport'
                      ) && (
                        <div className="px-3 pb-3 pt-2 border-t border-[#2f333d] bg-[#16181e] space-y-2">
                          <CustomSelect
                            options={withSelectedPlayerFallback(sourceSelectOptions, utilityActionTargets[command.id as TargetedUtilityCommandId] || '')}
                            value={utilityActionTargets[command.id as TargetedUtilityCommandId]}
                            onChange={(value) =>
                              setUtilityActionTargets((prev) => ({
                                ...prev,
                                [command.id as TargetedUtilityCommandId]: value
                              }))
                            }
                            placeholder="Source (default: self)"
                            searchable={true}
                            size="sm"
                          />
                          <button
                            onClick={() => { void submitTargetedUtilityAction(command.id as TargetedUtilityCommandId); }}
                            disabled={isInlineCommandSubmitting}
                            className="w-full px-3 py-1.5 bg-white hover:bg-gray-200 text-black rounded text-xs font-medium transition-colors disabled:opacity-50 disabled:cursor-not-allowed"
                          >
                            {command.id === 'teleport' ? 'Run Teleport' : `Run ${targetedUtilityLabels[command.id as TargetedUtilityCommandId]}`}
                          </button>
                        </div>
                      )}

                      {/* Expanded description */}
                      {isExpanded && command.description && (
                        <div className="px-4 pb-2 pl-[52px]">
                          <p className="text-xs text-[#6b7280]">{command.description}</p>
                        </div>
                      )}
                    </div>
                  );
                })
              ) : (
                <div className="py-8 text-center">
                  <i className="fa-solid fa-search text-2xl text-[#3a4049] mb-2"></i>
                  <p className="text-sm text-[#6b7280]">No commands found</p>
                </div>
              )}
            </div>
          ) : currentCategory === 'players' ? (
            // Players list
            <div className="py-1">
              {selectedPlayer ? (
                // Player actions
                <>
                  <div className="px-3 py-3 border-b border-[#2f333d] bg-[#16181e] space-y-3">
                    <div className="text-[11px] uppercase tracking-wide text-[#9ca3af]">Quick Give</div>
                    <CustomSelect
                      options={quickGiveActionOptions}
                      value={onlineQuickGiveAction}
                      onChange={(value) => selectOnlineQuickGiveAction(value as QuickGiveAction)}
                      placeholder="Select action..."
                      searchable={false}
                      size="sm"
                    />

                    {onlineQuickGiveAction === 'item' && (
                      <div className="grid grid-cols-2 gap-2">
                        <div className="col-span-2">
                          <CustomSelect
                            options={allItemOptions}
                            value={onlineQuickItemName}
                            onChange={setOnlineQuickItemName}
                            placeholder="Select item..."
                            searchable={true}
                            size="sm"
                            onOpen={() => { if (allItemOptions.length === 0) void fetchAllItems(''); }}
                            onSearchChange={queueItemSearch}
                            loading={isItemOptionsLoading}
                          />
                        </div>
                        <input
                          type="number"
                          min="1"
                          value={onlineQuickItemAmount}
                          onChange={(e) => setOnlineQuickItemAmount(e.target.value)}
                          className="col-span-2 px-3 py-2 bg-[#252a32] border border-[#2f333d] rounded text-sm text-white focus:outline-none focus:border-[#3a4049]"
                          placeholder="Amount"
                        />
                      </div>
                    )}

                    {onlineQuickGiveAction === 'money' && (
                      <div className="grid grid-cols-2 gap-2">
                        <div className="col-span-2">
                          <CustomSelect
                            options={quickGiveMoneyTypeOptions}
                            value={onlineQuickMoneyType}
                            onChange={(value) => setOnlineQuickMoneyType(value as MoneyType)}
                            placeholder="Money type"
                            searchable={false}
                            size="sm"
                          />
                        </div>
                        <input
                          type="number"
                          min="1"
                          value={onlineQuickMoneyAmount}
                          onChange={(e) => setOnlineQuickMoneyAmount(e.target.value)}
                          className="col-span-2 px-3 py-2 bg-[#252a32] border border-[#2f333d] rounded text-sm text-white focus:outline-none focus:border-[#3a4049]"
                          placeholder="Amount"
                        />
                      </div>
                    )}

                    {onlineQuickGiveAction === 'vehicle' && (
                      <div className="grid grid-cols-2 gap-2">
                        <div className="col-span-2">
                          <CustomSelect
                            options={allVehicleOptions}
                            value={onlineQuickVehicleModel}
                            onChange={setOnlineQuickVehicleModel}
                            placeholder="Select vehicle model..."
                            searchable={true}
                            size="sm"
                            onOpen={() => { if (allVehicleOptions.length === 0) void fetchAllVehicles(''); }}
                            onSearchChange={queueVehicleSearch}
                            loading={isVehicleOptionsLoading}
                          />
                        </div>
                        <input
                          type="text"
                          value={onlineQuickVehiclePlate}
                          onChange={(e) => setOnlineQuickVehiclePlate(e.target.value.toUpperCase())}
                          className="px-3 py-2 bg-[#252a32] border border-[#2f333d] rounded text-sm text-white focus:outline-none focus:border-[#3a4049]"
                          placeholder="Plate (optional)"
                        />
                        <input
                          type="text"
                          value={onlineQuickVehicleGarage}
                          onChange={(e) => setOnlineQuickVehicleGarage(e.target.value)}
                          className="px-3 py-2 bg-[#252a32] border border-[#2f333d] rounded text-sm text-white focus:outline-none focus:border-[#3a4049]"
                          placeholder="Garage"
                        />
                      </div>
                    )}

                    <button
                      onClick={() => { void handleOnlineQuickGiveAction(selectedPlayer.id, (selectedPlayer as any).identifier || (selectedPlayer as any).citizenid || selectedPlayer.identifiers?.license); }}
                      disabled={!canSubmitOnlineQuickGive || isOnlineQuickGiveSubmitting}
                      className="w-full px-3 py-2 bg-white hover:bg-gray-200 text-black rounded text-sm font-medium transition-colors disabled:opacity-50 disabled:cursor-not-allowed"
                    >
                      {isOnlineQuickGiveSubmitting ? 'Processing...' : getOnlineQuickGiveButtonLabel()}
                    </button>
                  </div>

                  {playerActionItems.map((action, index) => {
                    const isSelected = selectedIndex === index;
                    const isToggle = action === 'spectate' || action === 'freeze';
                    const playerId = selectedPlayer.id;
                    const toggleKey = `${action}_${playerId}`;
                    const isToggled = playerToggleStates[toggleKey] || false;
                    const isEven = index % 2 === 0;

                    return (
                      <div
                        key={action}
                        data-item-index={index}
                        className={`${isEven ? 'bg-[#1a1d24]' : 'bg-[#1e2128]'} ${isSelected ? 'bg-[#252a33]' : ''}`}
                      >
                        <div
                          className="flex items-center px-4 py-3 cursor-pointer hover:bg-[#252a33] transition-colors"
                          onClick={() => {
                            setSelectedIndex(index);
                            switch (action) {
                              case 'spectate': spectatePlayer(playerId); break;
                              case 'cuff': cuffPlayer(playerId); break;
                              case 'teleport': case 'goto': teleportToPlayer(playerId); break;
                              case 'bring': bringPlayer(playerId); break;
                              case 'freeze': freezePlayer(playerId); break;
                              case 'kill': killPlayer(playerId); break;
                              case 'revive': revivePlayer(playerId); break;
                              case 'ban': banPlayer(playerId); break;
                              case 'kick': kickPlayer(playerId); break;
                              case 'warn': warnPlayer(playerId); break;
                              case 'adminjail': adminJailPlayer(playerId); break;
                              case 'comserve': comservePlayer(playerId); break;
                            }
                          }}
                        >
                          <span className="flex-1 text-[15px] text-white">{playerActionLabels[action]}</span>
                          {isToggle && (
                            <div
                              className={`quick-toggle-track w-8 h-4 rounded-full flex items-center ${isToggled ? 'quick-toggle-track-on' : 'quick-toggle-track-off'}`}
                            >
                              <div
                                className={`quick-toggle-knob transition-transform ${isToggled ? 'translate-x-4' : 'translate-x-0.5'}`}
                              ></div>
                            </div>
                          )}
                        </div>
                      </div>
                    );
                  })}
                </>
              ) : onlinePlayers.length > 0 ? (
                onlinePlayers.map((player, index) => {
                  const isSelected = selectedIndex === index;
                  const isEven = index % 2 === 0;
                  
                  return (
                    <div
                      key={player.id}
                      data-item-index={index}
                      className={`${isEven ? 'bg-[#1a1d24]' : 'bg-[#1e2128]'} ${isSelected ? 'bg-[#252a33]' : ''}`}
                    >
                      <div
                        className="flex items-center px-4 py-3 cursor-pointer hover:bg-[#252a33] transition-colors"
                        onClick={() => {
                          setSelectedIndex(index);
                          setSelectedPlayer(player);
                          setSelectedIndex(0);
                        }}
                      >
                        <i className="fa-solid fa-user text-[#9ca3af] mr-3 text-sm"></i>
                        <span className="flex-1 text-[15px] text-white">{player.name}</span>
                        <span className="text-xs text-[#6b7280]">ID: {getPlayerDisplayId(player)}</span>
                      </div>
                    </div>
                  );
                })
              ) : (
                <div className="py-8 text-center">
                  <i className="fa-solid fa-users text-2xl text-[#3a4049] mb-2"></i>
                  <p className="text-sm text-[#6b7280]">No players online</p>
                </div>
              )}
            </div>
          ) : null}
        </div>

        {/* Footer with Players button */}
        {!currentCategory && (
          <div className="px-4 py-2 border-t border-[#2f333d] bg-[#16181e]">
            <button
              onClick={() => {
                setCurrentCategory('players');
                setSelectedIndex(0);
                fetchOnlinePlayers();
              }}
              className="w-full flex items-center justify-center space-x-2 py-2 bg-[#1e2128] hover:bg-[#252a33] border border-[#2f333d] rounded text-sm text-[#9ca3af] hover:text-white transition-colors"
            >
              <i className="fa-solid fa-users"></i>
              <span>Online Players ({onlinePlayers.length})</span>
            </button>
          </div>
        )}
      </div>

      {/* Hover Player Panel */}
      {hoveredPlayer && currentCategory === 'players' && !selectedPlayer && (
        <div
          ref={hoverPanelRef}
          className="fixed z-[60] w-72 rounded-xl border border-[#2f333d] shadow-xl bg-[#1a1d24] overflow-hidden"
          style={{ 
            top: `${hoverPanelPosition.top}px`,
            left: `${hoverPanelPosition.left}px`
          }}
        >
          {/* Large Image at Top with Name/ID Overlay */}
          <div className="relative w-full h-40 bg-[#16181e]">
            {playerScreenshots[hoveredPlayer.id] ? (
              <img 
                src={playerScreenshots[hoveredPlayer.id]} 
                alt={`${hoveredPlayer.name} screenshot`}
                className="w-full h-full object-cover"
              />
            ) : (
              <div className="w-full h-full flex items-center justify-center bg-[#1e2128]">
                <i className="fas fa-user text-[#6b7280] text-4xl"></i>
              </div>
            )}
            {/* Name and ID Overlay */}
            <div className="absolute inset-0 bg-gradient-to-t from-black/80 via-black/20 to-transparent flex flex-col justify-end p-3">
              <div className="text-base font-bold text-white truncate">{hoveredPlayer.name}</div>
              <div className="text-sm text-[#9ca3af]">ID: {getPlayerDisplayId(hoveredPlayer)}</div>
            </div>
          </div>
          
          {/* Stats Grid */}
          <div className="p-3 space-y-3">
            {(() => {
              const money = (hoveredPlayer as any).money || {};
              const cashValue = Number(hoveredPlayerMoney.cash ?? money.cash ?? hoveredPlayer.cash ?? 0);
              const bankValue = Number(hoveredPlayerMoney.bank ?? money.bank ?? hoveredPlayer.bank ?? 0);
              const trustScoreValueRaw = Number((hoveredPlayer as any).trustScore ?? (hoveredPlayer as any).trust_score ?? 0);
              const trustScoreValue = Number.isFinite(trustScoreValueRaw) ? trustScoreValueRaw : 0;
              const playtimeValueRaw = Number((hoveredPlayer as any).playtime ?? (hoveredPlayer as any).play_time ?? 0);
              const playtimeValue = Number.isFinite(playtimeValueRaw) ? playtimeValueRaw : 0;

              return (
            <div className="grid grid-cols-2 gap-2">
              <div className="bg-[#16181e] rounded p-2">
                <div className="text-[10px] text-[#6b7280]">Cash</div>
                <div className="text-sm text-green-400 font-medium">${cashValue.toLocaleString()}</div>
              </div>
              <div className="bg-[#16181e] rounded p-2">
                <div className="text-[10px] text-[#6b7280]">Bank</div>
                <div className="text-sm text-blue-400 font-medium">${bankValue.toLocaleString()}</div>
              </div>
              <div className="bg-[#16181e] rounded p-2">
                <div className="text-[10px] text-[#6b7280]">Health</div>
                <div className="text-sm text-red-400 font-medium">{Math.max(0, Math.min(100, hoveredPlayer.health ?? 0))}%</div>
              </div>
              <div className="bg-[#16181e] rounded p-2">
                <div className="text-[10px] text-[#6b7280]">Ping</div>
                <div className="text-sm text-[#9ca3af] font-medium">{hoveredPlayer.ping ?? 0}ms</div>
              </div>
              <div className="bg-[#16181e] rounded p-2">
                <div className="text-[10px] text-[#6b7280]">Trust Score</div>
                <div className={`text-sm font-medium ${
                  trustScoreValue >= 80 ? 'text-green-400' :
                  trustScoreValue >= 50 ? 'text-yellow-400' : 'text-red-400'
                }`}>
                  {trustScoreValue}/100
                </div>
              </div>
              <div className="bg-[#16181e] rounded p-2">
                <div className="text-[10px] text-[#6b7280]">Playtime</div>
                <div className="text-sm text-purple-400 font-medium">
                  {playtimeValue > 0 ? `${Math.floor(playtimeValue / 60)}h` : '0h'}
                </div>
              </div>
            </div>
              );
            })()}
          </div>
        </div>
      )}

      {/* Delete Confirm Modal */}
      {pendingDeleteConfirm && (
        <div className="fixed inset-0 bg-black/70 flex items-center justify-center z-[70]">
          <div className="bg-[#1a1d24] border border-[#2f333d] rounded-lg p-6 w-[22rem]">
            <h3 className="text-lg font-semibold text-white mb-2">Confirm Delete</h3>
            <p className="text-sm text-[#9ca3af] mb-4">
              {pendingDeleteConfirm === 'vehicles'
                ? 'Delete nearby vehicles? This cannot be undone.'
                : 'Delete nearby objects? This cannot be undone.'}
            </p>
            <div className="flex items-center justify-end space-x-2">
              <button
                onClick={() => setPendingDeleteConfirm(null)}
                className="px-3 py-1.5 bg-[#2f333d] hover:bg-[#3a4049] text-white text-sm rounded transition-colors"
              >
                Cancel
              </button>
              <button
                onClick={confirmPendingDelete}
                className="px-3 py-1.5 bg-red-600 hover:bg-red-700 text-white text-sm rounded transition-colors"
              >
                Delete
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Teleport Modal */}
      {showTeleportModal && (
        <div className="fixed inset-0 bg-black/70 flex items-center justify-center z-[70]">
          <div className="bg-[#1a1d24] border border-[#2f333d] rounded-lg p-6 w-80">
            <h3 className="text-lg font-semibold text-white mb-4">Teleport to Coordinates</h3>
            <div className="space-y-3">
              <div>
                <label className="block text-xs text-[#9ca3af] mb-1">X</label>
                <input
                  type="number"
                  value={teleportCoords.x}
                  onChange={(e) => setTeleportCoords(p => ({ ...p, x: e.target.value }))}
                  className="w-full px-3 py-2 bg-[#16181e] border border-[#2f333d] rounded text-white text-sm focus:outline-none focus:border-[#3a4049]"
                  autoFocus
                />
              </div>
              <div>
                <label className="block text-xs text-[#9ca3af] mb-1">Y</label>
                <input
                  type="number"
                  value={teleportCoords.y}
                  onChange={(e) => setTeleportCoords(p => ({ ...p, y: e.target.value }))}
                  className="w-full px-3 py-2 bg-[#16181e] border border-[#2f333d] rounded text-white text-sm focus:outline-none focus:border-[#3a4049]"
                />
              </div>
              <div>
                <label className="block text-xs text-[#9ca3af] mb-1">Z</label>
                <input
                  type="number"
                  value={teleportCoords.z}
                  onChange={(e) => setTeleportCoords(p => ({ ...p, z: e.target.value }))}
                  className="w-full px-3 py-2 bg-[#16181e] border border-[#2f333d] rounded text-white text-sm focus:outline-none focus:border-[#3a4049]"
                />
              </div>
            </div>
            <div className="flex items-center justify-end space-x-2 mt-4">
              <button
                onClick={() => setShowTeleportModal(false)}
                className="px-3 py-1.5 bg-[#2f333d] hover:bg-[#3a4049] text-white text-sm rounded transition-colors"
              >
                Cancel
              </button>
              <button
                onClick={handleTeleportToCoords}
                disabled={!teleportCoords.x || !teleportCoords.y || !teleportCoords.z}
                className="px-3 py-1.5 bg-blue-600 hover:bg-blue-700 disabled:opacity-50 text-white text-sm rounded transition-colors"
              >
                Teleport
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Ban Modal */}
      {showBanModal && (
        <div className="fixed inset-0 bg-black/70 flex items-center justify-center z-[70]">
          <div className="bg-[#1a1d24] border border-[#2f333d] rounded-lg p-6 w-96">
            <h3 className="text-lg font-semibold text-white mb-2 flex items-center">
              <i className="fas fa-gavel text-red-500 mr-2"></i>
              Ban Player
            </h3>
            <p className="text-sm text-[#9ca3af] mb-4">Banning: <span className="text-white">{actionFormData.playerName}</span></p>
            <div className="space-y-3">
              <div>
                <label className="block text-xs text-[#9ca3af] mb-1">Reason</label>
                <textarea
                  value={actionFormData.reason}
                  onChange={(e) => setActionFormData(p => ({ ...p, reason: e.target.value }))}
                  className="w-full px-3 py-2 bg-[#16181e] border border-[#2f333d] rounded text-white text-sm focus:outline-none focus:border-[#3a4049] resize-none"
                  rows={3}
                  autoFocus
                />
              </div>
              <div>
                <label className="block text-xs text-[#9ca3af] mb-1">Duration</label>
                <select
                  value={actionFormData.duration}
                  onChange={(e) => setActionFormData(p => ({ ...p, duration: e.target.value }))}
                  className="w-full px-3 py-2 bg-[#16181e] border border-[#2f333d] rounded text-white text-sm focus:outline-none focus:border-[#3a4049]"
                >
                  <option value="1h">1 Hour</option>
                  <option value="6h">6 Hours</option>
                  <option value="12h">12 Hours</option>
                  <option value="1d">1 Day</option>
                  <option value="3d">3 Days</option>
                  <option value="7d">7 Days</option>
                  <option value="14d">14 Days</option>
                  <option value="30d">30 Days</option>
                  <option value="permanent">Permanent</option>
                </select>
              </div>
            </div>
            <div className="flex items-center justify-end space-x-2 mt-4">
              <button
                onClick={() => {
                  setShowBanModal(false);
                  fetch('https://peleg-admin/setNuiFocusKeepInput', {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json; charset=UTF-8' },
                    body: JSON.stringify({ enabled: true })
                  });
                }}
                className="px-3 py-1.5 bg-[#2f333d] hover:bg-[#3a4049] text-white text-sm rounded transition-colors"
              >
                Cancel
              </button>
              <button
                onClick={executeBan}
                disabled={!actionFormData.reason.trim()}
                className="px-3 py-1.5 bg-red-600 hover:bg-red-700 disabled:opacity-50 text-white text-sm rounded transition-colors"
              >
                Ban Player
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Warn Modal */}
      {showWarnModal && (
        <div className="fixed inset-0 bg-black/70 flex items-center justify-center z-[70]">
          <div className="bg-[#1a1d24] border border-[#2f333d] rounded-lg p-6 w-96">
            <h3 className="text-lg font-semibold text-white mb-2 flex items-center">
              <i className="fas fa-exclamation-triangle text-yellow-500 mr-2"></i>
              Warn Player
            </h3>
            <p className="text-sm text-[#9ca3af] mb-4">Warning: <span className="text-white">{actionFormData.playerName}</span></p>
            <div className="space-y-3">
              <div>
                <label className="block text-xs text-[#9ca3af] mb-1">Reason</label>
                <textarea
                  value={actionFormData.reason}
                  onChange={(e) => setActionFormData(p => ({ ...p, reason: e.target.value }))}
                  className="w-full px-3 py-2 bg-[#16181e] border border-[#2f333d] rounded text-white text-sm focus:outline-none focus:border-[#3a4049] resize-none"
                  rows={3}
                  autoFocus
                />
              </div>
              <div>
                <label className="block text-xs text-[#9ca3af] mb-1">Duration</label>
                <select
                  value={actionFormData.duration}
                  onChange={(e) => setActionFormData(p => ({ ...p, duration: e.target.value }))}
                  className="w-full px-3 py-2 bg-[#16181e] border border-[#2f333d] rounded text-white text-sm focus:outline-none focus:border-[#3a4049]"
                >
                  <option value="1h">1 Hour</option>
                  <option value="6h">6 Hours</option>
                  <option value="12h">12 Hours</option>
                  <option value="1d">1 Day</option>
                  <option value="3d">3 Days</option>
                  <option value="7d">7 Days</option>
                  <option value="14d">14 Days</option>
                  <option value="30d">30 Days</option>
                  <option value="permanent">Permanent</option>
                </select>
              </div>
            </div>
            <div className="flex items-center justify-end space-x-2 mt-4">
              <button
                onClick={() => {
                  setShowWarnModal(false);
                  fetch('https://peleg-admin/setNuiFocusKeepInput', {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json; charset=UTF-8' },
                    body: JSON.stringify({ enabled: true })
                  });
                }}
                className="px-3 py-1.5 bg-[#2f333d] hover:bg-[#3a4049] text-white text-sm rounded transition-colors"
              >
                Cancel
              </button>
              <button
                onClick={executeWarn}
                disabled={!actionFormData.reason.trim()}
                className="px-3 py-1.5 bg-yellow-600 hover:bg-yellow-700 disabled:opacity-50 text-white text-sm rounded transition-colors"
              >
                Warn Player
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Kick Modal */}
      {showKickModal && (
        <div className="fixed inset-0 bg-black/70 flex items-center justify-center z-[70]">
          <div className="bg-[#1a1d24] border border-[#2f333d] rounded-lg p-6 w-96">
            <h3 className="text-lg font-semibold text-white mb-2 flex items-center">
              <i className="fas fa-user-minus text-blue-500 mr-2"></i>
              Kick Player
            </h3>
            <p className="text-sm text-[#9ca3af] mb-4">Kicking: <span className="text-white">{actionFormData.playerName}</span></p>
            <div className="space-y-3">
              <div>
                <label className="block text-xs text-[#9ca3af] mb-1">Reason</label>
                <textarea
                  value={actionFormData.reason}
                  onChange={(e) => setActionFormData(p => ({ ...p, reason: e.target.value }))}
                  className="w-full px-3 py-2 bg-[#16181e] border border-[#2f333d] rounded text-white text-sm focus:outline-none focus:border-[#3a4049] resize-none"
                  rows={3}
                  autoFocus
                />
              </div>
            </div>
            <div className="flex items-center justify-end space-x-2 mt-4">
              <button
                onClick={() => {
                  setShowKickModal(false);
                  fetch('https://peleg-admin/setNuiFocusKeepInput', {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json; charset=UTF-8' },
                    body: JSON.stringify({ enabled: true })
                  });
                }}
                className="px-3 py-1.5 bg-[#2f333d] hover:bg-[#3a4049] text-white text-sm rounded transition-colors"
              >
                Cancel
              </button>
              <button
                onClick={executeKick}
                disabled={!actionFormData.reason.trim()}
                className="px-3 py-1.5 bg-blue-600 hover:bg-blue-700 disabled:opacity-50 text-white text-sm rounded transition-colors"
              >
                Kick Player
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Admin Jail Modal */}
      {showAdminJailModal && (
        <div className="fixed inset-0 bg-black/70 flex items-center justify-center z-[70]">
          <div className="bg-[#1a1d24] border border-[#2f333d] rounded-lg p-6 w-96">
            <h3 className="text-lg font-semibold text-white mb-2 flex items-center">
              <i className="fas fa-lock text-purple-500 mr-2"></i>
              Admin Jail
            </h3>
            <p className="text-sm text-[#9ca3af] mb-4">Jailing: <span className="text-white">{actionFormData.playerName}</span></p>
            <div className="space-y-3">
              <div>
                <label className="block text-xs text-[#9ca3af] mb-1">Reason</label>
                <textarea
                  value={actionFormData.reason}
                  onChange={(e) => setActionFormData(p => ({ ...p, reason: e.target.value }))}
                  className="w-full px-3 py-2 bg-[#16181e] border border-[#2f333d] rounded text-white text-sm focus:outline-none focus:border-[#3a4049] resize-none"
                  rows={3}
                  autoFocus
                />
              </div>
              <div>
                <label className="block text-xs text-[#9ca3af] mb-1">Duration</label>
                <select
                  value={actionFormData.duration}
                  onChange={(e) => setActionFormData(p => ({ ...p, duration: e.target.value }))}
                  className="w-full px-3 py-2 bg-[#16181e] border border-[#2f333d] rounded text-white text-sm focus:outline-none focus:border-[#3a4049]"
                >
                  <option value="5m">5 Minutes</option>
                  <option value="15m">15 Minutes</option>
                  <option value="30m">30 Minutes</option>
                  <option value="1h">1 Hour</option>
                  <option value="2h">2 Hours</option>
                  <option value="6h">6 Hours</option>
                  <option value="12h">12 Hours</option>
                  <option value="1d">1 Day</option>
                  <option value="3d">3 Days</option>
                  <option value="7d">7 Days</option>
                  <option value="permanent">Permanent</option>
                </select>
              </div>
            </div>
            <div className="flex items-center justify-end space-x-2 mt-4">
              <button
                onClick={() => {
                  setShowAdminJailModal(false);
                  fetch('https://peleg-admin/setNuiFocusKeepInput', {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json; charset=UTF-8' },
                    body: JSON.stringify({ enabled: true })
                  });
                }}
                className="px-3 py-1.5 bg-[#2f333d] hover:bg-[#3a4049] text-white text-sm rounded transition-colors"
              >
                Cancel
              </button>
              <button
                onClick={executeAdminJail}
                disabled={!actionFormData.reason.trim()}
                className="px-3 py-1.5 bg-purple-600 hover:bg-purple-700 disabled:opacity-50 text-white text-sm rounded transition-colors"
              >
                Jail Player
              </button>
            </div>
          </div>
        </div>
      )}

      {/* Comserve Modal */}
      {showComserveModal && (
        <div className="fixed inset-0 bg-black/70 flex items-center justify-center z-[70]">
          <div className="bg-[#1a1d24] border border-[#2f333d] rounded-lg p-6 w-96">
            <h3 className="text-lg font-semibold text-white mb-2 flex items-center">
              <i className="fas fa-broom text-cyan-400 mr-2"></i>
              Comserve
            </h3>
            <p className="text-sm text-[#9ca3af] mb-4">Assigning: <span className="text-white">{actionFormData.playerName}</span></p>
            <div className="space-y-3">
              <div>
                <label className="block text-xs text-[#9ca3af] mb-1">Reason</label>
                <textarea
                  value={actionFormData.reason}
                  onChange={(e) => setActionFormData(p => ({ ...p, reason: e.target.value }))}
                  className="w-full px-3 py-2 bg-[#16181e] border border-[#2f333d] rounded text-white text-sm focus:outline-none focus:border-[#3a4049] resize-none"
                  rows={3}
                  autoFocus
                />
              </div>
              <div>
                <label className="block text-xs text-[#9ca3af] mb-1">Task Count</label>
                <input
                  type="number"
                  min={1}
                  value={actionFormData.duration}
                  onChange={(e) => setActionFormData(p => ({ ...p, duration: e.target.value }))}
                  className="w-full px-3 py-2 bg-[#16181e] border border-[#2f333d] rounded text-white text-sm focus:outline-none focus:border-[#3a4049]"
                />
              </div>
              <label className="flex items-center justify-between rounded border border-[#2f333d] bg-[#16181e] px-3 py-2 text-sm text-white">
                <span className="flex items-center gap-2">
                  <i className="fa-solid fa-shirt text-[#9ca3af]"></i>
                  Set Comserve Clothing
                </span>
                <input
                  type="checkbox"
                  checked={comserveApplyClothing}
                  onChange={(e) => setComserveApplyClothing(e.target.checked)}
                  className="h-4 w-4 accent-cyan-500"
                />
              </label>
            </div>
            <div className="flex items-center justify-end space-x-2 mt-4">
              <button
                onClick={() => {
                  setShowComserveModal(false);
                  setComserveApplyClothing(false);
                  fetch('https://peleg-admin/setNuiFocusKeepInput', {
                    method: 'POST',
                    headers: { 'Content-Type': 'application/json; charset=UTF-8' },
                    body: JSON.stringify({ enabled: true })
                  });
                }}
                className="px-3 py-1.5 bg-[#2f333d] hover:bg-[#3a4049] text-white text-sm rounded transition-colors"
              >
                Cancel
              </button>
              <button
                onClick={executeComserve}
                disabled={!actionFormData.reason.trim()}
                className="px-3 py-1.5 bg-cyan-600 hover:bg-cyan-500 disabled:opacity-50 text-white text-sm rounded transition-colors"
              >
                Assign
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
};

export default QuickMenu;
