<?php
declare(strict_types=1);

namespace Peleg\Support;

final class OnlinePlayerMatcher
{
    private const ONLINE_WINDOW_SECONDS = 150;

    /**
     * @param array<string, mixed> $player
     * @return array<int, string>
     */
    public static function extractPlayerKeys(array $player): array
    {
        $ordered = [];

        self::pushKey($ordered, $player['citizenid'] ?? null);
        self::pushKey($ordered, $player['identifier'] ?? null);
        self::pushKey($ordered, $player['license'] ?? null);

        if (isset($player['identifiers']) && is_array($player['identifiers'])) {
            foreach ($player['identifiers'] as $value) {
                self::pushKey($ordered, $value);
            }
        }

        return array_keys($ordered);
    }

    /**
     * @param array<string, mixed> $player
     * @param array<string, mixed>|null $summary
     * @return array<string, mixed>|null
     */
    public static function buildOnlineItem(array $player, ?array $summary = null): ?array
    {
        $lastSeen = self::resolveLastSeen($player, $summary);
        if ($lastSeen === null || !self::isRecentLastSeen($lastSeen)) {
            return null;
        }

        $accountLicense = self::firstNonEmpty([
            $player['license'] ?? null,
            $player['identifier'] ?? null,
        ]);
        if ($accountLicense === '') {
            return null;
        }

        $identifier = self::firstNonEmpty([
            $player['identifier'] ?? null,
            $accountLicense,
        ]);
        $citizenId = self::stringValue($player['citizenid'] ?? null);
        $primaryKey = self::firstNonEmpty([
            $citizenId,
            $identifier,
            $accountLicense,
        ]);
        $displayName = self::firstNonEmpty([
            $summary['name'] ?? null,
            $player['display_name'] ?? null,
            $player['name'] ?? null,
            $accountLicense,
        ]);

        $identifiers = null;
        if ($summary !== null && isset($summary['identifiers']) && is_array($summary['identifiers'])) {
            $identifiers = self::sanitizeIdentifiers($summary['identifiers']);
        } elseif (isset($player['identifiers']) && is_array($player['identifiers'])) {
            $identifiers = self::sanitizeIdentifiers($player['identifiers']);
        }

        $matchPlayer = $player;
        if ($identifiers !== null) {
            $matchPlayer['identifiers'] = $identifiers;
        }

        $item = [
            'license' => $primaryKey,
            'identifier' => $identifier,
            'account_license' => $accountLicense,
            'name' => $displayName,
            'display_name' => $displayName,
            'last_seen' => $lastSeen,
            'is_online' => true,
            'source' => 'last_seen',
            'match_keys' => self::extractPlayerKeys($matchPlayer),
        ];
        if ($accountLicense !== '' && $accountLicense !== $primaryKey) {
            $item['license_raw'] = $accountLicense;
        }

        if ($citizenId !== '') {
            $item['citizenid'] = $citizenId;
        }
        if ($identifiers !== null) {
            $item['identifiers'] = $identifiers;
        }
        if (isset($player['framework']) && is_string($player['framework']) && trim($player['framework']) !== '') {
            $item['framework'] = trim($player['framework']);
        }
        if (isset($player['job'])) {
            $item['job'] = $player['job'];
        }
        if (array_key_exists('grade', $player)) {
            $item['grade'] = $player['grade'];
        }

        return $item;
    }

    /**
     * @param array<string, mixed> $player
     * @param array<string, mixed>|null $summary
     */
    public static function resolveLastSeen(array $player, ?array $summary = null): ?string
    {
        $bestValue = null;
        $bestTimestamp = null;

        foreach ([
            $summary['last_seen'] ?? null,
            $player['last_seen'] ?? null,
        ] as $candidate) {
            $value = self::stringValue($candidate);
            $timestamp = self::timestampFromValue($candidate);
            if ($value === '' || $timestamp === null) {
                continue;
            }
            if ($bestTimestamp === null || $timestamp > $bestTimestamp) {
                $bestTimestamp = $timestamp;
                $bestValue = $value;
            }
        }

        return $bestValue;
    }

    public static function isRecentLastSeen(mixed $value, int $windowSeconds = self::ONLINE_WINDOW_SECONDS): bool
    {
        $timestamp = self::timestampFromValue($value);
        if ($timestamp === null) {
            return false;
        }

        $age = time() - $timestamp;
        return $age >= 0 && $age <= $windowSeconds;
    }

    private static function stringValue(mixed $value): string
    {
        if (is_string($value)) {
            return trim($value);
        }
        if (is_numeric($value)) {
            return trim((string)$value);
        }
        return '';
    }

    private static function timestampFromValue(mixed $value): ?int
    {
        $string = self::stringValue($value);
        if ($string === '' || strtolower($string) === 'unknown') {
            return null;
        }

        $timestamp = strtotime($string);
        if ($timestamp === false) {
            return null;
        }

        return $timestamp;
    }

    /**
     * @param array<string, bool> $ordered
     */
    private static function pushKey(array &$ordered, mixed $value): void
    {
        $key = self::stringValue($value);
        if ($key === '' || isset($ordered[$key])) {
            return;
        }
        $ordered[$key] = true;
    }

    private static function firstNonEmpty(array $values): string
    {
        foreach ($values as $value) {
            $string = self::stringValue($value);
            if ($string !== '') {
                return $string;
            }
        }
        return '';
    }

    /**
     * @param array<int|string, mixed> $identifiers
     * @return array<string, string>
     */
    private static function sanitizeIdentifiers(array $identifiers): array
    {
        $out = [];
        if (is_array($identifiers)) {
            foreach ($identifiers as $key => $value) {
                if (is_int($key)) {
                    $normalized = self::stringValue($value);
                    if ($normalized !== '') {
                        $out[(string)$key] = $normalized;
                    }
                    continue;
                }

                if (!is_string($key)) {
                    continue;
                }

                $normalized = self::stringValue($value);
                if ($normalized !== '') {
                    $out[$key] = $normalized;
                }
            }
        }
        return $out;
    }
}
