export type UITheme =
  | 'default'
  | 'premium'
  | 'emerald'
  | 'sunset'
  | 'crimson'
  | 'ocean';

export interface AdminProfile {
  identifier: string;
  displayName: string;
  username?: string;
  group?: string;
  discordId?: string;
  discordUsername?: string;
  discordAvatar?: string;
  hasPassword?: boolean;
}

export interface CustomAdminPage {
  id: string;
  label: string;
  icon: string;
  route: string;
  url: string;
  order: number;
  permission?: string;
  resource: string;
}

export interface ThemeOption {
  value: UITheme;
  label: string;
  description: string;
  icon: string;
}

export const UI_THEME_OPTIONS: ThemeOption[] = [
  {
    value: 'default',
    label: 'Default',
    description: 'Neutral grayscale accents',
    icon: 'fa-circle'
  },
  {
    value: 'premium',
    label: 'Premium',
    description: 'Teal premium accent',
    icon: 'fa-gem'
  },
  {
    value: 'emerald',
    label: 'Emerald',
    description: 'Green tactical accent',
    icon: 'fa-leaf'
  },
  {
    value: 'sunset',
    label: 'Sunset',
    description: 'Warm amber-orange accent',
    icon: 'fa-sun'
  },
  {
    value: 'crimson',
    label: 'Crimson',
    description: 'Red command accent',
    icon: 'fa-fire'
  },
  {
    value: 'ocean',
    label: 'Ocean',
    description: 'Blue naval accent',
    icon: 'fa-water'
  }
];

export const isUITheme = (value: unknown): value is UITheme =>
  typeof value === 'string' &&
  UI_THEME_OPTIONS.some((theme) => theme.value === value);
