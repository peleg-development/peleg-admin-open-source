<?php
declare(strict_types=1);

namespace Peleg\Auth;

use Peleg\App;

final class AuthSession
{
    private const SESSION_KEY = 'peleg_auth';

    /**
     * @return array<string, mixed>|null
     */
    public static function current(): ?array
    {
        $value = $_SESSION[self::SESSION_KEY] ?? null;
        return is_array($value) ? $value : null;
    }

    public static function isLoggedIn(): bool
    {
        $auth = self::current();
        return is_array($auth) && isset($auth['admin_id']) && is_int($auth['admin_id']);
    }

    public static function adminId(): ?int
    {
        $auth = self::current();
        if (!is_array($auth) || !isset($auth['admin_id']) || !is_int($auth['admin_id'])) {
            return null;
        }
        return $auth['admin_id'];
    }

    /**
     * @return array<string, bool>
     */
    public static function permissions(): array
    {
        $auth = self::current();
        $perms = is_array($auth) ? ($auth['permissions'] ?? null) : null;
        if (!is_array($perms)) {
            return [];
        }
        return Permissions::normalize($perms);
    }

    /**
     * @param array{admin_id:int,username:string,display_name?:string,group_id?:int,must_change_password?:bool,password_fingerprint:string} $user
     * @param array<string, bool>|array<int, string> $permissions
     */
    public static function login(array $user, array $permissions): void
    {
        session_regenerate_id(true);

        $normalizedPerms = Permissions::normalize($permissions);

        $_SESSION[self::SESSION_KEY] = [
            'admin_id' => (int)$user['admin_id'],
            'username' => (string)$user['username'],
            'display_name' => isset($user['display_name']) && is_string($user['display_name']) ? $user['display_name'] : null,
            'group_id' => isset($user['group_id']) && is_int($user['group_id']) ? $user['group_id'] : null,
            'must_change_password' => isset($user['must_change_password']) ? (bool)$user['must_change_password'] : false,
            'permissions' => $normalizedPerms,
            'password_fingerprint' => $user['password_fingerprint'],
            'logged_in_at' => time(),
        ];
    }

    public static function logout(): void
    {
        unset($_SESSION[self::SESSION_KEY], $_SESSION['csrf']);
        session_regenerate_id(true);
    }

    public static function refresh(App $app): void
    {
        $auth = self::current();
        $adminId = self::adminId();
        if ($auth === null || $adminId === null) {
            return;
        }

        $pdo = $app->db();
        $user = (new UserRepository())->findById($pdo, $app->authUsersTable(), $adminId);
        $stored = $user['password'] ?? '';
        if ($user === null || (int)($user['is_active'] ?? 1) !== 1 || $stored === ''
            || !hash_equals((string)($auth['password_fingerprint'] ?? ''), hash('sha256', $stored))) {
            self::logout();
            return;
        }

        $group = (int)($user['group_id'] ?? 0);
        $auth['permissions'] = $group > 0
            ? (new GroupRepository())->permissionsByGroupId($pdo, $app->authGroupsTable(), $group)
            : [];
        $auth['group_id'] = $group;
        $auth['username'] = $user['username'];
        $auth['display_name'] = $user['display_name'] ?? null;
        $auth['must_change_password'] = (bool)($user['must_change_password'] ?? false);
        $_SESSION[self::SESSION_KEY] = $auth;
    }

    public static function enforceTimeout(int $timeoutSeconds): void
    {
        if ($timeoutSeconds <= 0) {
            return;
        }

        $auth = self::current();
        if (!is_array($auth) || !isset($auth['logged_in_at'])) {
            return;
        }

        $loggedInAt = is_int($auth['logged_in_at']) ? $auth['logged_in_at'] : (int)$auth['logged_in_at'];
        if ($loggedInAt <= 0) {
            return;
        }

        if ((time() - $loggedInAt) > $timeoutSeconds) {
            self::logout();
        }
    }
}


