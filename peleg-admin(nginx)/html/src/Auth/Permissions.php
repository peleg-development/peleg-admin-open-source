<?php
declare(strict_types=1);

namespace Peleg\Auth;

final class Permissions
{
    /**
     * @param array<string, mixed>|array<int, mixed> $permissions
     * @return array<string, bool>
     */
    public static function normalize(array $permissions): array
    {
        $out = [];
        self::flatten($permissions, '', $out);
        self::applyAliases($out);
        return $out;
    }

    /**
     * @param array<string, mixed>|array<int, mixed> $value
     * @param array<string, bool> $out
     */
    private static function flatten(array $value, string $prefix, array &$out): void
    {
        if (self::isList($value)) {
            foreach ($value as $item) {
                self::flattenValue($item, $prefix, $out);
            }
            return;
        }

        foreach ($value as $key => $item) {
            if (is_int($key)) {
                self::flattenValue($item, $prefix, $out);
                continue;
            }
            if (!is_string($key)) {
                continue;
            }

            if ($key === 'permission' || $key === 'perm') {
                self::flattenValue($item, $prefix, $out);
                continue;
            }

            $nextPrefix = $prefix === '' ? $key : $prefix . '.' . $key;
            if (is_array($item)) {
                self::flatten($item, $nextPrefix, $out);
                continue;
            }

            if (self::isTruthy($item)) {
                self::addPermission($out, $nextPrefix);
                continue;
            }

            if (is_string($item)) {
                self::addPermissionString($out, $item, $nextPrefix);
            }
        }
    }

    /**
     * @param array<string, bool> $out
     */
    private static function flattenValue(mixed $value, string $prefix, array &$out): void
    {
        if (is_array($value)) {
            self::flatten($value, $prefix, $out);
            return;
        }
        if (is_string($value)) {
            self::addPermissionString($out, $value, $prefix);
            return;
        }
        if (self::isTruthy($value) && $prefix !== '') {
            self::addPermission($out, $prefix);
        }
    }

    /**
     * @param array<string, bool> $out
     */
    private static function addPermissionString(array &$out, string $value, string $prefix): void
    {
        $value = trim($value);
        if ($value === '') {
            return;
        }

        $parts = array_map('trim', explode(',', $value));
        foreach ($parts as $part) {
            if ($part === '') {
                continue;
            }
            if ($prefix !== '') {
                if ($part === '*') {
                    self::addPermission($out, $prefix . '.*');
                    continue;
                }
                if (str_contains($part, '.') || str_contains($part, '*')) {
                    self::addPermission($out, $part);
                    continue;
                }
                self::addPermission($out, $prefix . '.' . $part);
                continue;
            }
            self::addPermission($out, $part);
        }
    }

    /**
     * @param array<string, bool> $out
     */
    private static function addPermission(array &$out, string $permission): void
    {
        $permission = trim($permission);
        if ($permission === '') {
            return;
        }
        $out[$permission] = true;
    }

    /**
     * @param array<string, mixed>|array<int, mixed> $value
     */
    private static function isList(array $value): bool
    {
        $keys = array_keys($value);
        return $keys === array_keys($keys);
    }

    private static function isTruthy(mixed $value): bool
    {
        if (is_bool($value)) {
            return $value;
        }
        if (is_numeric($value)) {
            return (int)$value === 1;
        }
        if (is_string($value)) {
            $value = strtolower(trim($value));
            return $value === '1' || $value === 'true' || $value === 'yes';
        }
        return false;
    }

    /**
     * @param array<string, bool> $out
     */
    private static function applyAliases(array &$out): void
    {
        if (isset($out['*']) && $out['*'] === true) {
            return;
        }

        // txAdmin-style permission aliases.
        $aliases = [
            'players.list' => ['player.list', 'player.info'],
            'players.view' => ['player.info'],
            'players.online' => ['player.list'],
            'players.manage' => ['player.manage', 'player.edit'],
            'bans.view' => ['ban.view'],
            'bans.create' => ['ban.add'],
            'bans.revoke' => ['ban.remove'],
            'warnings.view' => ['player.warn', 'admin.warn'],
            'warnings.create' => ['player.warn', 'admin.warn'],
            'warnings.revoke' => ['admin.warn'],
            'logs.view' => ['admin.logs.view'],
            'admins.view' => ['admin.admins', 'admin.admins.manage'],
            'admins.manage' => ['admin.admins.manage'],
            'settings.view' => ['admin.permissions.view', 'admin.settings.edit'],
            'settings.edit' => ['admin.settings.edit'],
        ];

        foreach ($aliases as $target => $sources) {
            if (isset($out[$target]) && $out[$target] === true) {
                continue;
            }
            foreach ($sources as $source) {
                if (isset($out[$source]) && $out[$source] === true) {
                    $out[$target] = true;
                    break;
                }
            }
        }

        if (isset($out['player.*']) && $out['player.*'] === true) {
            $out['players.list'] = true;
            $out['players.view'] = true;
            $out['players.online'] = true;
        }
        if (!isset($out['bans.*']) && isset($out['ban.*']) && $out['ban.*'] === true) {
            $out['bans.*'] = true;
        }
        // The web panel writes by identifier, including when the player is offline.
        if (isset($out['ban.offline'])) {
            if (isset($out['ban.temp'])) {
                $out['bans.create.temporary'] = true;
            }
            if (isset($out['ban.permanent'])) {
                $out['bans.create.permanent'] = true;
            }
        }
        if (!isset($out['warnings.*']) && isset($out['warning.*']) && $out['warning.*'] === true) {
            $out['warnings.*'] = true;
        }
    }
}



