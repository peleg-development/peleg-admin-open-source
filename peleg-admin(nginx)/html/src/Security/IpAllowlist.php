<?php
declare(strict_types=1);

namespace Peleg\Security;

final class IpAllowlist
{
    /**
     * @param array<int, string> $allowed
     */
    public static function isAllowed(string $ip, array $allowed): bool
    {
        if (count($allowed) === 0) {
            return true;
        }

        $ip = trim($ip);
        if ($ip === '') {
            return false;
        }

        foreach ($allowed as $rule) {
            if (!is_string($rule)) {
                continue;
            }
            $rule = trim($rule);
            if ($rule === '') {
                continue;
            }

            if ($rule === $ip) {
                return true;
            }

            if (str_contains($rule, '/') && self::matchCidrV4($ip, $rule)) {
                return true;
            }
        }

        return false;
    }

    private static function matchCidrV4(string $ip, string $cidr): bool
    {
        if (str_contains($ip, ':')) {
            return false;
        }

        $parts = explode('/', $cidr, 2);
        if (count($parts) !== 2) {
            return false;
        }

        $subnet = trim($parts[0]);
        $bits = trim($parts[1]);
        if (preg_match('/^[0-9]{1,2}$/D', $bits) !== 1) {
            return false;
        }
        $maskBits = (int)$bits;
        if ($maskBits < 0 || $maskBits > 32) {
            return false;
        }

        $ipLong = ip2long($ip);
        $subnetLong = ip2long($subnet);
        if ($ipLong === false || $subnetLong === false) {
            return false;
        }

        $mask = $maskBits === 0 ? 0 : (-1 << (32 - $maskBits));
        return (($ipLong & $mask) === ($subnetLong & $mask));
    }
}


