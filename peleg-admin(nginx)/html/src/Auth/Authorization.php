<?php
declare(strict_types=1);

namespace Peleg\Auth;

final class Authorization
{
    public static function can(string $permission): bool
    {
        $permission = trim($permission);
        if ($permission === '') {
            return false;
        }

        $perms = AuthSession::permissions();
        if (isset($perms['*']) && $perms['*'] === true) {
            return true;
        }

        if (isset($perms[$permission]) && $perms[$permission] === true) {
            return true;
        }

        $parts = explode('.', $permission);
        while (count($parts) > 1) {
            array_pop($parts);
            $wild = implode('.', $parts) . '.*';
            if (isset($perms[$wild]) && $perms[$wild] === true) {
                return true;
            }
        }

        return false;
    }
}


