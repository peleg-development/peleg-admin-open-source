<?php
declare(strict_types=1);

namespace Peleg\Security;

final class Csrf
{
    public static function token(): string
    {
        if (!isset($_SESSION['csrf']) || !is_string($_SESSION['csrf']) || $_SESSION['csrf'] === '') {
            $_SESSION['csrf'] = bin2hex(random_bytes(32));
        }

        return (string)$_SESSION['csrf'];
    }

    public static function isValid(?string $token): bool
    {
        if (!is_string($token) || $token === '') {
            return false;
        }

        $expected = self::token();
        return hash_equals($expected, $token);
    }
}


