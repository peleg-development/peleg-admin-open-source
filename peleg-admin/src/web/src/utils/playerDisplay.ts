type DisplayablePlayer = {
  id?: string | number | null;
  displayId?: string | number | null;
  citizenid?: string | null;
  identifier?: string | null;
  isOnline?: boolean | null;
};

const toDisplayString = (value: unknown): string => {
  if (value === null || value === undefined) {
    return '';
  }

  const text = String(value).trim();
  return text !== '' ? text : '';
};

export const getPlayerDisplayId = (player?: DisplayablePlayer | null): string => {
  if (!player) {
    return 'N/A';
  }

  const explicitId = toDisplayString(player.displayId);
  if (explicitId) {
    return explicitId;
  }

  if (player.isOnline === false) {
    const offlineId = toDisplayString(player.citizenid) || toDisplayString(player.identifier);
    if (offlineId) {
      return offlineId;
    }
  }

  return toDisplayString(player.id) || 'N/A';
};

export const getPlayerSortId = (player?: DisplayablePlayer | null): number | string => {
  const value = getPlayerDisplayId(player);
  const numericValue = Number(value);

  if (!Number.isNaN(numericValue) && Number.isFinite(numericValue)) {
    return numericValue;
  }

  return value.toLowerCase();
};
