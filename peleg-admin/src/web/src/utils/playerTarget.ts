import { Player } from '../types/player';

const toFiniteNumber = (value: unknown): number | undefined => {
  const parsed = typeof value === 'number' ? value : Number(value);
  return Number.isFinite(parsed) ? parsed : undefined;
};

const toText = (value: unknown): string => {
  if (typeof value !== 'string') {
    return '';
  }

  return value.trim();
};

export interface PlayerTargetPayload {
  playerId?: number;
  identifier?: string;
  isOffline: boolean;
}

export const getPlayerTargetPayload = (player: Player | null | undefined): PlayerTargetPayload => {
  const identifierBag = player?.identifiers || {};
  const playerId = toFiniteNumber(player?.id ?? player?.source);
  const license = toText(player?.license) || toText(identifierBag.license);
  const identifier = toText(player?.identifier) || toText(player?.citizenid) || license;

  return {
    playerId,
    identifier: identifier !== '' ? identifier : undefined,
    isOffline: player?.isOnline === false
  };
};
