<?php
declare(strict_types=1);

namespace Peleg\Auth;

final class Password
{
    public static function verify(string $plain, string $stored): bool
    {
        if ($stored === '') {
            return false;
        }

        if (preg_match('/^\$peleg-pbkdf2\$600000\$([a-f0-9]{32})\$([a-f0-9]{64})$/D', $stored, $match) === 1) {
            $digest = hash_pbkdf2('sha256', $plain, hex2bin($match[1]), 600000, 64);
            return hash_equals($match[2], $digest);
        }

        if (str_starts_with($stored, '$')) {
            return password_verify($plain, $stored);
        }

        return hash_equals($stored, $plain);
    }

    public static function hash(string $plain): string
    {
        $salt = random_bytes(16);
        $digest = hash_pbkdf2('sha256', $plain, $salt, 600000, 64);
        return '$peleg-pbkdf2$600000$' . bin2hex($salt) . '$' . $digest;
    }
}


