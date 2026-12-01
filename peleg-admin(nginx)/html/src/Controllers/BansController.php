<?php
declare(strict_types=1);

namespace Peleg\Controllers;

use Peleg\App;
use Peleg\Auth\AuthSession;
use Peleg\Auth\Authorization;
use Peleg\Db\Schema;
use Peleg\Http\Request;
use Peleg\Http\Response;
use Peleg\Logs\AuditLogger;
use Peleg\Security\Csrf;
use Peleg\Support\Uuid;

final class BansController
{
    private App $app;
    private AuditLogger $audit;

    public function __construct(App $app)
    {
        $this->app = $app;
        $this->audit = new AuditLogger();
    }

    /**
     * @param array<string, string> $params
     */
    public function list(Request $request, array $params): Response
    {
        if (!AuthSession::isLoggedIn()) {
            return Response::json(['ok' => false, 'error' => 'unauthenticated'], 401);
        }
        if (!Authorization::can('bans.view')) {
            return Response::json(['ok' => false, 'error' => 'forbidden'], 403);
        }

        $license = isset($params['license']) ? trim((string)$params['license']) : '';
        if ($license === '') {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $schema = $this->detectPelegBansSchema($pdo);
        if ($schema === 'panel') {
            try {
                $stmt = $pdo->prepare(
                    'SELECT ban_id, reason, created_by_admin_id, expires_at, revoked_at, revoked_by_admin_id, revoke_reason, created_at, updated_at ' .
                    'FROM peleg_bans WHERE server_id = :sid AND license = :license ORDER BY created_at DESC'
                );
                $stmt->execute([
                    ':sid' => $this->app->serverId(),
                    ':license' => $license,
                ]);

                return Response::json([
                    'ok' => true,
                    'items' => $stmt->fetchAll(),
                ]);
            } catch (\Throwable $e) {
                return Response::json(['ok' => true, 'items' => []]);
            }
        }

        if ($schema === 'txadmin') {
            try {
                $stmt = $pdo->prepare(
                    'SELECT id, identifier, reason, admin, expires, created FROM peleg_bans WHERE identifier = :identifier ORDER BY created DESC'
                );
                $stmt->execute([':identifier' => $license]);
                $rows = $stmt->fetchAll();
            } catch (\Throwable $e) {
                $rows = [];
            }

            return Response::json([
                'ok' => true,
                'items' => $this->normalizeTxAdminBans($rows),
            ]);
        }

        if (!Schema::tableExists($pdo, 'bans')) {
            return Response::json(['ok' => true, 'items' => []]);
        }

        try {
            $stmt = $pdo->prepare('SELECT id, reason, expire, bannedby FROM bans WHERE license = :license ORDER BY id DESC');
            $stmt->execute([':license' => $license]);
            $rows = $stmt->fetchAll();
        } catch (\Throwable $e) {
            $rows = [];
        }

        return Response::json([
            'ok' => true,
            'items' => $this->normalizeQbBans($rows),
        ]);
    }

    /**
     * @param array<string, string> $params
     */
    public function create(Request $request, array $params): Response
    {
        if (!AuthSession::isLoggedIn()) {
            return Response::json(['ok' => false, 'error' => 'unauthenticated'], 401);
        }
        $allDurations = Authorization::can('bans.create');
        $mayCreateTemporary = $allDurations || Authorization::can('bans.create.temporary');
        $mayCreatePermanent = $allDurations || Authorization::can('bans.create.permanent');
        if (!$mayCreateTemporary && !$mayCreatePermanent) {
            return Response::json(['ok' => false, 'error' => 'forbidden'], 403);
        }

        $csrf = $request->header('x-csrf-token');
        if (!Csrf::isValid($csrf)) {
            return Response::json(['ok' => false, 'error' => 'csrf_invalid'], 419);
        }

        $license = isset($params['license']) ? trim((string)$params['license']) : '';
        $data = $request->json();
        $reason = is_array($data) && isset($data['reason']) && is_string($data['reason']) ? trim($data['reason']) : '';
        $expiresAt = $data['expires_at'] ?? null;

        if ($license === '' || $reason === '' || ($expiresAt !== null && !is_string($expiresAt))) {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        $expiresTs = null;
        if ($expiresAt !== null && trim($expiresAt) !== '') {
            if (!$mayCreateTemporary) {
                return Response::json(['ok' => false, 'error' => 'forbidden'], 403);
            }
            $parsed = strtotime(trim($expiresAt));
            $date = date_parse(trim($expiresAt));
            if ($parsed === false || $parsed <= time() || $date['warning_count'] || $date['error_count']
                || (int)gmdate('Y', $parsed) > 9999) {
                return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
            }
            $expiresTs = $parsed;
        } elseif (!$mayCreatePermanent) {
            return Response::json(['ok' => false, 'error' => 'forbidden'], 403);
        }
        $expiresAt = $expiresTs === null ? null : gmdate('Y-m-d H:i:s', $expiresTs);

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $schema = $this->detectPelegBansSchema($pdo);
        $banId = Uuid::v4();
        if ($schema === 'panel') {
            $stmt = $pdo->prepare(
                'INSERT INTO peleg_bans (server_id, license, ban_id, reason, created_by_admin_id, expires_at) ' .
                'VALUES (:sid, :license, :bid, :reason, :admin, :expires_at)'
            );
            $stmt->execute([
                ':sid' => $this->app->serverId(),
                ':license' => $license,
                ':bid' => $banId,
                ':reason' => $reason,
                ':admin' => AuthSession::adminId(),
                ':expires_at' => $expiresAt,
            ]);
        } elseif ($schema === 'txadmin') {
            $stmt = $pdo->prepare(
                'INSERT INTO peleg_bans (identifier, reason, admin, expires, created, player_name, identifiers) ' .
                'VALUES (:identifier, :reason, :admin, :expires, :created, :player_name, :identifiers)'
            );
            $stmt->execute([
                ':identifier' => $license,
                ':reason' => $reason,
                ':admin' => $this->adminName(),
                ':expires' => $expiresTs ?? 0,
                ':created' => time(),
                ':player_name' => $this->lookupPlayerName($pdo, $license),
                ':identifiers' => json_encode(['license' => $license], JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE),
            ]);
            $banId = (string)$pdo->lastInsertId();
        } elseif (Schema::tableExists($pdo, 'bans')) {
            $stmt = $pdo->prepare(
                'INSERT INTO bans (name, license, reason, expire, bannedby) VALUES (:name, :license, :reason, :expire, :bannedby)'
            );
            $stmt->execute([
                ':name' => $this->lookupPlayerName($pdo, $license),
                ':license' => $license,
                ':reason' => $reason,
                ':expire' => $expiresTs ?? 0,
                ':bannedby' => $this->adminName(),
            ]);
            $banId = (string)$pdo->lastInsertId();
        } else {
            return Response::json(['ok' => false, 'error' => 'bans_storage_missing'], 500);
        }

        try {
            $this->audit->log(
                $pdo,
                $this->app->serverId(),
                AuthSession::adminId(),
                'bans.create',
                $license,
                null,
                $request->ip(),
                ['ban_id' => $banId, 'expires_at' => $expiresAt]
            );
        } catch (\Throwable $e) {
        }

        return Response::json([
            'ok' => true,
            'ban_id' => $banId,
        ]);
    }

    /**
     * @param array<string, string> $params
     */
    public function revoke(Request $request, array $params): Response
    {
        if (!AuthSession::isLoggedIn()) {
            return Response::json(['ok' => false, 'error' => 'unauthenticated'], 401);
        }
        if (!Authorization::can('bans.revoke')) {
            return Response::json(['ok' => false, 'error' => 'forbidden'], 403);
        }

        $csrf = $request->header('x-csrf-token');
        if (!Csrf::isValid($csrf)) {
            return Response::json(['ok' => false, 'error' => 'csrf_invalid'], 419);
        }

        $license = isset($params['license']) ? trim((string)$params['license']) : '';
        $banId = isset($params['ban_id']) ? trim((string)$params['ban_id']) : '';
        if ($license === '' || $banId === '') {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        $data = $request->json();
        $revokeReason = is_array($data) && isset($data['reason']) && is_string($data['reason']) ? trim($data['reason']) : null;

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $schema = $this->detectPelegBansSchema($pdo);
        if ($schema === 'panel') {
            $stmt = $pdo->prepare(
                'UPDATE peleg_bans SET revoked_at = :revoked_at, revoked_by_admin_id = :admin, revoke_reason = :reason ' .
                'WHERE server_id = :sid AND license = :license AND ban_id = :bid AND revoked_at IS NULL'
            );
            $stmt->execute([
                ':revoked_at' => gmdate('Y-m-d H:i:s'),
                ':admin' => AuthSession::adminId(),
                ':reason' => $revokeReason,
                ':sid' => $this->app->serverId(),
                ':license' => $license,
                ':bid' => $banId,
            ]);
        } elseif ($schema === 'txadmin') {
            $stmt = $pdo->prepare('DELETE FROM peleg_bans WHERE id = :id AND identifier = :identifier');
            $stmt->execute([
                ':id' => $banId,
                ':identifier' => $license,
            ]);
        } elseif (Schema::tableExists($pdo, 'bans')) {
            $stmt = $pdo->prepare('DELETE FROM bans WHERE id = :id AND license = :license');
            $stmt->execute([
                ':id' => $banId,
                ':license' => $license,
            ]);
        } else {
            return Response::json(['ok' => false, 'error' => 'bans_storage_missing'], 500);
        }

        try {
            $this->audit->log(
                $pdo,
                $this->app->serverId(),
                AuthSession::adminId(),
                'bans.revoke',
                $license,
                null,
                $request->ip(),
                ['ban_id' => $banId]
            );
        } catch (\Throwable $e) {
        }

        return Response::json(['ok' => true]);
    }

    private function detectPelegBansSchema(\PDO $pdo): string
    {
        if (!Schema::tableExists($pdo, 'peleg_bans')) {
            return '';
        }

        $cols = Schema::columns($pdo, 'peleg_bans');
        if (in_array('server_id', $cols, true)) {
            return 'panel';
        }
        if (in_array('identifier', $cols, true)) {
            return 'txadmin';
        }
        return 'unknown';
    }

    /**
     * @return array<int, array<string, mixed>>
     */
    private function normalizeTxAdminBans(mixed $rows): array
    {
        if (!is_array($rows)) {
            return [];
        }

        $items = [];
        foreach ($rows as $row) {
            if (!is_array($row)) {
                continue;
            }
            $expiresAt = $this->formatTimestamp($row['expires'] ?? null);
            $createdAt = $this->formatTimestamp($row['created'] ?? null) ?? '';
            $items[] = [
                'ban_id' => isset($row['id']) ? (string)$row['id'] : '',
                'reason' => isset($row['reason']) && is_string($row['reason']) ? $row['reason'] : '',
                'created_by_admin_id' => 0,
                'expires_at' => $expiresAt,
                'revoked_at' => null,
                'revoke_reason' => null,
                'created_at' => $createdAt,
            ];
        }

        return $items;
    }

    /**
     * @return array<int, array<string, mixed>>
     */
    private function normalizeQbBans(mixed $rows): array
    {
        if (!is_array($rows)) {
            return [];
        }

        $items = [];
        foreach ($rows as $row) {
            if (!is_array($row)) {
                continue;
            }
            $expiresAt = $this->formatTimestamp($row['expire'] ?? null);
            $items[] = [
                'ban_id' => isset($row['id']) ? (string)$row['id'] : '',
                'reason' => isset($row['reason']) && is_string($row['reason']) ? $row['reason'] : '',
                'created_by_admin_id' => 0,
                'expires_at' => $expiresAt,
                'revoked_at' => null,
                'revoke_reason' => null,
                'created_at' => '',
            ];
        }

        return $items;
    }

    private function formatTimestamp(mixed $value): ?string
    {
        if (is_numeric($value)) {
            $ts = (int)$value;
            if ($ts > 0) {
                return gmdate('Y-m-d H:i:s', $ts);
            }
        }
        return null;
    }

    private function adminName(): string
    {
        $auth = AuthSession::current();
        if (is_array($auth) && isset($auth['username']) && is_string($auth['username'])) {
            return $auth['username'];
        }
        return 'admin';
    }

    private function lookupPlayerName(\PDO $pdo, string $license): string
    {
        if (!Schema::tableExists($pdo, 'players')) {
            return '';
        }
        $cols = Schema::columns($pdo, 'players');
        if (!in_array('license', $cols, true) || !in_array('name', $cols, true)) {
            return '';
        }

        try {
            $stmt = $pdo->prepare('SELECT name FROM players WHERE license = :license LIMIT 1');
            $stmt->execute([':license' => $license]);
            $row = $stmt->fetch();
            if (is_array($row) && isset($row['name']) && is_string($row['name'])) {
                return $row['name'];
            }
        } catch (\Throwable $e) {
        }

        return '';
    }
}
