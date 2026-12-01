import { isNuiMessage } from '../useNuiEvent';
import { useEffect, useState } from 'react';

export interface UiConfig {
  Framework?: string;
  InventorySystem?: string;
  PlayerManagement?: {
    EnableJobManagement?: boolean;
    EnableGangManagement?: boolean;
    EnableGroupManagement?: boolean;
    JobEditorMode?: string;
    GangEditorMode?: string;
    VrpGroupTypes?: string[];
    VrpOxMoneyItems?: Record<string, string>;
  };
}

export interface PlayerManagementSettings {
  framework: string;
  isVrp: boolean;
  showJobManagement: boolean;
  showGangManagement: boolean;
  showGroupManagement: boolean;
  jobEditorMode: 'select' | 'input';
  gangEditorMode: 'select' | 'input';
  useJobTextInput: boolean;
  useGangTextInput: boolean;
  managementTabLabel: string;
  managementTabIcon: string;
}

declare global {
  interface Window {
    __PELEG_ADMIN_CONFIG?: UiConfig;
  }
}

const normalizeConfig = (rawConfig: unknown): UiConfig => (
  rawConfig && typeof rawConfig === 'object' ? (rawConfig as UiConfig) : {}
);

export const getPlayerManagementSettings = (uiConfig: UiConfig): PlayerManagementSettings => {
  const framework = String(uiConfig.Framework || '').trim().toLowerCase();
  const isVrp = framework === 'vrp';
  const managementConfig = uiConfig.PlayerManagement || {};
  const rawJobEditorMode = String(managementConfig.JobEditorMode || 'auto').trim().toLowerCase();
  const rawGangEditorMode = String(managementConfig.GangEditorMode || 'auto').trim().toLowerCase();

  const showJobManagement = isVrp
    ? managementConfig.EnableJobManagement !== false
    : true;
  const showGangManagement = isVrp
    ? managementConfig.EnableGangManagement !== false
    : true;
  const showGroupManagement = isVrp && managementConfig.EnableGroupManagement === true;
  const groupOnlyMode = showGroupManagement && !showJobManagement && !showGangManagement;
  const jobEditorMode: 'select' | 'input' = rawJobEditorMode === 'input'
    ? 'input'
    : rawJobEditorMode === 'select'
      ? 'select'
      : framework === 'esx'
        ? 'input'
        : 'select';
  const gangEditorMode: 'select' | 'input' = rawGangEditorMode === 'input'
    ? 'input'
    : rawGangEditorMode === 'select'
      ? 'select'
      : framework === 'esx'
        ? 'input'
        : 'select';

  return {
    framework,
    isVrp,
    showJobManagement,
    showGangManagement,
    showGroupManagement,
    jobEditorMode,
    gangEditorMode,
    useJobTextInput: jobEditorMode === 'input',
    useGangTextInput: gangEditorMode === 'input',
    managementTabLabel: groupOnlyMode ? 'Groups' : 'Jobs',
    managementTabIcon: groupOnlyMode ? 'fa-solid fa-users' : 'fa-solid fa-briefcase'
  };
};

export const useUiConfig = () => {
  const [uiConfig, setUiConfig] = useState<UiConfig>(() => normalizeConfig(window.__PELEG_ADMIN_CONFIG));

  useEffect(() => {
    const handleConfigEvent = (event: Event) => {
      const nextConfig = normalizeConfig((event as CustomEvent<UiConfig>).detail);
      window.__PELEG_ADMIN_CONFIG = nextConfig;
      setUiConfig(nextConfig);
    };

    const handleMessage = (event: MessageEvent) => {
      if (!isNuiMessage(event)) return;
      if (event.data?.action === 'initialize' && event.data?.config) {
        const nextConfig = normalizeConfig(event.data.config);
        window.__PELEG_ADMIN_CONFIG = nextConfig;
        setUiConfig(nextConfig);
      }
    };

    window.addEventListener('pelegAdminConfig', handleConfigEvent as EventListener);
    window.addEventListener('message', handleMessage);

    return () => {
      window.removeEventListener('pelegAdminConfig', handleConfigEvent as EventListener);
      window.removeEventListener('message', handleMessage);
    };
  }, []);

  return uiConfig;
};
