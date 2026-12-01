<?php
declare(strict_types=1);

namespace Peleg\Controllers;

use Peleg\App;
use Peleg\Auth\AuthSession;
use Peleg\Auth\GroupRepository;
use Peleg\Auth\Password;
use Peleg\Auth\UserRepository;
use Peleg\Db\Schema;
use Peleg\Http\Request;
use Peleg\Http\Response;
use Peleg\Logs\AuditLogger;
use Peleg\Security\Csrf;
use Peleg\Security\RateLimiter;

final class AuthController
{
    private App $app;
    private UserRepository $users;
    private GroupRepository $groups;
    private AuditLogger $audit;

    public function __construct(App $app)
    {
        $this->app = $app;
        $this->users = new UserRepository();
        $this->groups = new GroupRepository();
        $this->audit = new AuditLogger();
    }

    /**
     * @param array<string, string> $params
     */
    public function login(Request $request, array $params): Response
    {
        $csrf = $request->header('x-csrf-token');
        if (!Csrf::isValid($csrf)) {
            return Response::json([
                'ok' => false,
                'error' => 'csrf_invalid',
            ], 419);
        }

        $data = $request->json();
        $username = is_array($data) && isset($data['username']) && is_string($data['username']) ? trim($data['username']) : '';
        $password = is_array($data) && isset($data['password']) && is_string($data['password']) ? (string)$data['password'] : '';

        if ($username === '' || strlen($username) > 100 || $password === '' || strlen($password) > 256) {
            return Response::json([
                'ok' => false,
                'error' => 'validation_error',
            ], 422);
        }

        try {
            $pdo = $this->app->db();
        } catch (\RuntimeException $e) {
            if ($e->getMessage() === 'db_not_configured') {
                return Response::json([
                    'ok' => false,
                    'error' => 'db_not_configured',
                ], 500);
            }
            return Response::json([
                'ok' => false,
                'error' => 'db_connection_failed',
            ], 500);
        } catch (\Throwable $e) {
            return Response::json([
                'ok' => false,
                'error' => 'db_connection_failed',
            ], 500);
        }

        $rateKey = 'login:' . $request->ip() . ':' . strtolower($username);
        try {
            if (!RateLimiter::allow($pdo, 'login-ip:' . $request->ip(), 30, 300)
                || !RateLimiter::allow($pdo, $rateKey, 10, 300)) {
                return Response::json([
                    'ok' => false,
                    'error' => 'rate_limited',
                ], 429);
            }
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'login_temporarily_unavailable'], 503);
        }

        $usersTable = $this->app->authUsersTable();
        if (!Schema::tableExists($pdo, $usersTable)) {
            return Response::json([
                'ok' => false,
                'error' => 'auth_users_table_missing',
            ], 500);
        }

        $user = $this->users->findByUsername($pdo, $usersTable, $username);
        if (!is_array($user)) {
            return Response::json([
                'ok' => false,
                'error' => 'invalid_credentials',
            ], 401);
        }

        $stored = isset($user['password']) && is_string($user['password']) ? $user['password'] : '';
        if (!Password::verify($password, $stored)) {
            return Response::json([
                'ok' => false,
                'error' => 'invalid_credentials',
            ], 401);
        }

        if (isset($user['is_active']) && (int)$user['is_active'] === 0) {
            return Response::json([
                'ok' => false,
                'error' => 'account_disabled',
            ], 403);
        }

        // Promote an existing legacy plaintext credential after successful authentication.
        if (!str_starts_with($stored, '$')) {
            $hashed = Password::hash($password);
            $migrate = $pdo->prepare('UPDATE ' . $this->quoteIdent($usersTable)
                . ' SET password = :new WHERE id = :id AND BINARY password = :old');
            $migrate->execute([':new' => $hashed, ':id' => $user['id'], ':old' => $stored]);
            if ($migrate->rowCount() !== 1) {
                return Response::json(['ok' => false, 'error' => 'invalid_credentials'], 401);
            }
            $stored = $hashed;
        }

        $groupId = isset($user['group_id']) ? (int)$user['group_id'] : 0;
        $permissions = $groupId > 0 ? $this->groups->permissionsByGroupId($pdo, $this->app->authGroupsTable(), $groupId) : [];

        AuthSession::login([
            'admin_id' => (int)$user['id'],
            'password_fingerprint' => hash('sha256', $stored),
            'username' => (string)$user['username'],
            'display_name' => isset($user['display_name']) && is_string($user['display_name']) ? (string)$user['display_name'] : null,
            'group_id' => $groupId > 0 ? $groupId : null,
            'must_change_password' => isset($user['must_change_password']) ? (bool)$user['must_change_password'] : false,
        ], $permissions);

        try {
            $this->audit->log(
                $pdo,
                $this->app->serverId(),
                (int)$user['id'],
                'auth.login',
                null,
                null,
                $request->ip(),
                ['username' => (string)$user['username']]
            );
        } catch (\Throwable $e) {
        }

        return Response::json([
            'ok' => true,
            'user' => [
                'id' => (int)$user['id'],
                'username' => (string)$user['username'],
                'display_name' => isset($user['display_name']) && is_string($user['display_name']) ? (string)$user['display_name'] : null,
                'must_change_password' => isset($user['must_change_password']) ? (bool)$user['must_change_password'] : false,
            ],
            'permissions' => AuthSession::permissions(),
        ]);
    }

    /**
     * @param array<string, string> $params
     */
    public function logout(Request $request, array $params): Response
    {
        $csrf = $request->header('x-csrf-token');
        if (!Csrf::isValid($csrf)) {
            return Response::json([
                'ok' => false,
                'error' => 'csrf_invalid',
            ], 419);
        }

        $adminId = AuthSession::adminId();
        try {
            $pdo = $this->app->db();
            $this->audit->log(
                $pdo,
                $this->app->serverId(),
                $adminId,
                'auth.logout',
                null,
                null,
                $request->ip()
            );
        } catch (\Throwable $e) {
        }

        AuthSession::logout();

        return Response::json([
            'ok' => true,
        ]);
    }

    /**
     * @param array<string, string> $params
     */
    public function me(Request $request, array $params): Response
    {
        $auth = AuthSession::current();
        if (!is_array($auth) || !isset($auth['admin_id'])) {
            return Response::json([
                'ok' => false,
                'error' => 'unauthenticated',
            ], 401);
        }

        return Response::json([
            'ok' => true,
            'user' => [
                'id' => (int)($auth['admin_id'] ?? 0),
                'username' => (string)($auth['username'] ?? ''),
                'display_name' => isset($auth['display_name']) && is_string($auth['display_name']) ? (string)$auth['display_name'] : null,
                'must_change_password' => isset($auth['must_change_password']) ? (bool)$auth['must_change_password'] : false,
            ],
            'permissions' => AuthSession::permissions(),
        ]);
    }

    /**
     * @param array<string, string> $params
     */
    public function changePassword(Request $request, array $params): Response
    {
        if (!AuthSession::isLoggedIn()) {
            return Response::json(['ok' => false, 'error' => 'unauthenticated'], 401);
        }

        $csrf = $request->header('x-csrf-token');
        if (!Csrf::isValid($csrf)) {
            return Response::json(['ok' => false, 'error' => 'csrf_invalid'], 419);
        }

        $data = $request->json();
        $currentPassword = is_array($data) && isset($data['current_password']) && is_string($data['current_password']) ? (string)$data['current_password'] : '';
        $newPassword = is_array($data) && isset($data['new_password']) && is_string($data['new_password']) ? (string)$data['new_password'] : '';

        if ($currentPassword === '' || strlen($currentPassword) > 256 || $newPassword === '' || strlen($newPassword) > 256) {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        if (strlen($newPassword) < 12) {
            return Response::json(['ok' => false, 'error' => 'password_too_short'], 422);
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $adminId = AuthSession::adminId();
        if ($adminId === null) {
            return Response::json(['ok' => false, 'error' => 'unauthenticated'], 401);
        }

        $usersTable = $this->app->authUsersTable();
        if (!Schema::tableExists($pdo, $usersTable)) {
            return Response::json(['ok' => false, 'error' => 'auth_users_table_missing'], 500);
        }

        $stmt = $pdo->prepare('SELECT id, password FROM ' . $this->quoteIdent($usersTable) . ' WHERE id = :id LIMIT 1');
        $stmt->execute([':id' => $adminId]);
        $user = $stmt->fetch();

        if (!is_array($user) || !isset($user['password']) || !is_string($user['password'])) {
            return Response::json(['ok' => false, 'error' => 'user_not_found'], 404);
        }

        $storedPassword = $user['password'];
        if (!Password::verify($currentPassword, $storedPassword)) {
            return Response::json(['ok' => false, 'error' => 'invalid_current_password'], 401);
        }

        $columns = Schema::columns($pdo, $usersTable);
        $hasMustChange = in_array('must_change_password', $columns, true);
        $newValue = Password::hash($newPassword);

        $setParts = ['password = :password'];
        if ($hasMustChange) {
            $setParts[] = 'must_change_password = 0';
        }

        $updateStmt = $pdo->prepare(
            'UPDATE ' . $this->quoteIdent($usersTable) . ' SET ' . implode(', ', $setParts) . ' WHERE id = :id AND BINARY password = :prior'
        );
        $updateStmt->execute([':password' => $newValue, ':id' => $adminId, ':prior' => $storedPassword]);
        if ($updateStmt->rowCount() !== 1) {
            return Response::json(['ok' => false, 'error' => 'credentials_changed'], 409);
        }

        try {
            $this->audit->log(
                $pdo,
                $this->app->serverId(),
                $adminId,
                'auth.password_changed',
                null,
                null,
                $request->ip()
            );
        } catch (\Throwable $e) {
        }

        $auth = AuthSession::current();
        if (is_array($auth)) {
            session_regenerate_id(true);
            $auth['password_fingerprint'] = hash('sha256', $newValue);
            $auth['must_change_password'] = false;
            $_SESSION['peleg_auth'] = $auth;
        }

        return Response::json(['ok' => true]);
    }

    /**
     * @param array<string, string> $params
     */
    public function changeUsername(Request $request, array $params): Response
    {
        if (!AuthSession::isLoggedIn()) {
            return Response::json(['ok' => false, 'error' => 'unauthenticated'], 401);
        }

        $csrf = $request->header('x-csrf-token');
        if (!Csrf::isValid($csrf)) {
            return Response::json(['ok' => false, 'error' => 'csrf_invalid'], 419);
        }

        $data = $request->json();
        $newUsername = is_array($data) && isset($data['username']) && is_string($data['username']) ? trim($data['username']) : '';

        if ($newUsername === '' || strlen($newUsername) > 100 || preg_match('/[[:cntrl:]]/', $newUsername) === 1) {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        if (strlen($newUsername) < 3) {
            return Response::json(['ok' => false, 'error' => 'username_too_short'], 422);
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $adminId = AuthSession::adminId();
        if ($adminId === null) {
            return Response::json(['ok' => false, 'error' => 'unauthenticated'], 401);
        }

        $usersTable = $this->app->authUsersTable();
        if (!Schema::tableExists($pdo, $usersTable)) {
            return Response::json(['ok' => false, 'error' => 'auth_users_table_missing'], 500);
        }

        $checkStmt = $pdo->prepare('SELECT id FROM ' . $this->quoteIdent($usersTable) . ' WHERE username = :username AND id != :id LIMIT 1');
        $checkStmt->execute([':username' => $newUsername, ':id' => $adminId]);
        if ($checkStmt->fetch() !== false) {
            return Response::json(['ok' => false, 'error' => 'username_already_exists'], 409);
        }

        $updateStmt = $pdo->prepare('UPDATE ' . $this->quoteIdent($usersTable) . ' SET username = :username WHERE id = :id');
        $updateStmt->execute([':username' => $newUsername, ':id' => $adminId]);

        try {
            $this->audit->log(
                $pdo,
                $this->app->serverId(),
                $adminId,
                'auth.username_changed',
                null,
                null,
                $request->ip(),
                ['new_username' => $newUsername]
            );
        } catch (\Throwable $e) {
        }

        $auth = AuthSession::current();
        if (is_array($auth)) {
            $auth['username'] = $newUsername;
            $_SESSION['peleg_auth'] = $auth;
        }

        return Response::json(['ok' => true]);
    }

    private function quoteIdent(string $ident): string
    {
        return '`' . str_replace('`', '``', $ident) . '`';
    }
}


