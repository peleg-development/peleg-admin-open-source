export interface Player {
  id: number;
  displayId?: string | number;
  name: string;
  isOnline: boolean;
  frozen?: boolean;
  permissionGroup?: string;
  citizenid?: string;
  license?: string;
  identifier?: string;
  source?: number;
  job?: string | { name: string; label: string; grade: number };
  grade?: string;
  cash?: number;
  bank?: number;
  health?: number;
  armor?: number;
  ping?: number;
  warns?: number;
  playtime?: number;
  trustScore?: number;
  identifiers?: {
    steam?: string;
    discord?: string;
    license?: string;
    ip?: string;
    xbox?: string;
    live?: string;
    fivem?: string;
  };
  adminJail?: {
    active?: boolean;
    endsAt?: number;
  };
  comserve?: {
    active?: boolean;
    reason?: string;
    admin?: string;
    assignedAt?: number;
    remaining?: number;
    total?: number;
    applyClothing?: boolean;
  };
  groups?: PlayerGroup[];
  stats?: {
    warnings?: any[];
  };
}

export interface PlayerMoney {
  cash: number;
  bank: number;
  crypto: number;
}

export interface PlayerJob {
  name: string;
  grade: number;
}

export interface PlayerGang {
  name: string;
  grade: number;
}

export interface PlayerGroup {
  name: string;
  label?: string;
  type?: string;
  grade?: number;
}

export interface InventoryMeta {
  totalWeight?: number;
  maxWeight?: number;
  slots?: number;
}

export interface PlayerHistory {
  warnings: any[];
  bans: any[];
  kicks: any[];
  adminJail?: {
    active?: any;
    history?: any[];
  };
  comserve?: {
    active?: any;
    history?: any[];
  };
}

export interface Job {
  name: string;
  label: string;
  grades: JobGrade[];
}

export interface JobGrade {
  level: number;
  name: string;
  label: string;
}

export interface Gang {
  name: string;
  label: string;
  grades: GangGrade[];
}

export interface Group {
  name: string;
  label: string;
  type?: string;
  grades?: JobGrade[];
}

export interface GangGrade {
  level: number;
  name: string;
  label: string;
}

export type ActiveSection = 'overview' | 'stats' | 'inventory' | 'vehicles' | 'history' | 'manage' | 'moderation' | 'actions';
export type MoneyActionType = 'give' | 'set';
export type MoneyType = 'cash' | 'bank' | 'crypto';
export type DurationType = 'minutes' | 'hours' | 'days' | 'permanent';
export type ManageTab = 'items' | 'money' | 'jobs';
export type ModerationTab = 'bans' | 'jail' | 'comserve' | 'warnings' | 'communication';
export type HistoryCategory = 'warnings' | 'bans' | 'adminjail' | 'comserve';
