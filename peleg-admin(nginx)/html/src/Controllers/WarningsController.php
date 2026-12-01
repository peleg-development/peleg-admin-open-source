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

final class WarningsController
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
        if (!Authorization::can('warnings.view')) {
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

        if (Schema::tableExists($pdo, 'peleg_warnings')) {
            try {
                $stmt = $pdo->prepare(
                    'SELECT warning_id, reason, created_by_admin_id, revoked_at, revoked_by_admin_id, revoke_reason, created_at, updated_at ' .
                    'FROM peleg_warnings WHERE server_id = :sid AND license = :license ORDER BY created_at DESC'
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

        if (Schema::tableExists($pdo, 'peleg_player_data')) {
            return Response::json([
                'ok' => true,
                'items' => $this->listFromPlayerData($pdo, $license),
            ]);
        }

        if (!Schema::tableExists($pdo, 'player_warns')) {
            return Response::json(['ok' => true, 'items' => []]);
        }

        try {
            $stmt = $pdo->prepare(
                'SELECT id, warnId, reason FROM player_warns WHERE targetIdentifier = :license ORDER BY id DESC'
            );
            $stmt->execute([':license' => $license]);
            $rows = $stmt->fetchAll();
        } catch (\Throwable $e) {
            $rows = [];
        }

        return Response::json([
            'ok' => true,
            'items' => $this->normalizeWarnRows($rows),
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
        if (!Authorization::can('warnings.create')) {
            return Response::json(['ok' => false, 'error' => 'forbidden'], 403);
        }

        $csrf = $request->header('x-csrf-token');
        if (!Csrf::isValid($csrf)) {
            return Response::json(['ok' => false, 'error' => 'csrf_invalid'], 419);
        }

        $license = isset($params['license']) ? trim((string)$params['license']) : '';
        $data = $request->json();
        $reason = is_array($data) && isset($data['reason']) && is_string($data['reason']) ? trim($data['reason']) : '';

        if ($license === '' || $reason === '') {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $warningId = Uuid::v4();
        if (Schema::tableExists($pdo, 'peleg_warnings')) {
            $stmt = $pdo->prepare(
                'INSERT INTO peleg_warnings (server_id, license, warning_id, reason, created_by_admin_id) ' .
                'VALUES (:sid, :license, :wid, :reason, :admin)'
            );
            $stmt->execute([
                ':sid' => $this->app->serverId(),
                ':license' => $license,
                ':wid' => $warningId,
                ':reason' => $reason,
                ':admin' => AuthSession::adminId(),
            ]);
        } elseif (Schema::tableExists($pdo, 'peleg_player_data')) {
            $this->appendWarningToPlayerData($pdo, $license, $reason, $warningId);
        } elseif (Schema::tableExists($pdo, 'player_warns')) {
            $stmt = $pdo->prepare(
                'INSERT INTO player_warns (senderIdentifier, targetIdentifier, reason, warnId) VALUES (:sender, :target, :reason, :wid)'
            );
            $stmt->execute([
                ':sender' => $this->adminIdentifier(),
                ':target' => $license,
                ':reason' => $reason,
                ':wid' => $warningId,
            ]);
        } else {
            return Response::json(['ok' => false, 'error' => 'warnings_storage_missing'], 500);
        }

        try {
            $this->audit->log(
                $pdo,
                $this->app->serverId(),
                AuthSession::adminId(),
                'warnings.create',
                $license,
                null,
                $request->ip(),
                ['warning_id' => $warningId]
            );
        } catch (\Throwable $e) {
        }

        return Response::json([
            'ok' => true,
            'warning_id' => $warningId,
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
        if (!Authorization::can('warnings.revoke')) {
            return Response::json(['ok' => false, 'error' => 'forbidden'], 403);
        }

        $csrf = $request->header('x-csrf-token');
        if (!Csrf::isValid($csrf)) {
            return Response::json(['ok' => false, 'error' => 'csrf_invalid'], 419);
        }

        $license = isset($params['license']) ? trim((string)$params['license']) : '';
        $warningId = isset($params['warning_id']) ? trim((string)$params['warning_id']) : '';
        if ($license === '' || $warningId === '') {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        $data = $request->json();
        $revokeReason = is_array($data) && isset($data['reason']) && is_string($data['reason']) ? trim($data['reason']) : null;

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        if (Schema::tableExists($pdo, 'peleg_warnings')) {
            $stmt = $pdo->prepare(
                'UPDATE peleg_warnings SET revoked_at = :revoked_at, revoked_by_admin_id = :admin, revoke_reason = :reason ' .
                'WHERE server_id = :sid AND license = :license AND warning_id = :wid AND revoked_at IS NULL'
            );
            $stmt->execute([
                ':revoked_at' => gmdate('Y-m-d H:i:s'),
                ':admin' => AuthSession::adminId(),
                ':reason' => $revokeReason,
                ':sid' => $this->app->serverId(),
                ':license' => $license,
                ':wid' => $warningId,
            ]);
        } elseif (Schema::tableExists($pdo, 'peleg_player_data')) {
            $revoked = $this->revokeWarningInPlayerData($pdo, $license, $warningId, $revokeReason);
            if (!$revoked) {
                return Response::json(['ok' => false, 'error' => 'not_found'], 404);
            }
        } elseif (Schema::tableExists($pdo, 'player_warns')) {
            $stmt = $pdo->prepare('DELETE FROM player_warns WHERE warnId = :wid AND targetIdentifier = :license');
            $stmt->execute([
                ':wid' => $warningId,
                ':license' => $license,
            ]);
        } else {
            return Response::json(['ok' => false, 'error' => 'warnings_storage_missing'], 500);
        }

        try {
            $this->audit->log(
                $pdo,
                $this->app->serverId(),
                AuthSession::adminId(),
                'warnings.revoke',
                $license,
                null,
                $request->ip(),
                ['warning_id' => $warningId]
            );
        } catch (\Throwable $e) {
        }

        return Response::json(['ok' => true]);
    }

    /**
     * @return array<int, array<string, mixed>>
     */
    private function listFromPlayerData(\PDO $pdo, string $license): array
    {
        $stmt = $pdo->prepare('SELECT data FROM peleg_player_data WHERE license = :license LIMIT 1');
        $stmt->execute([':license' => $license]);
        $row = $stmt->fetch();
        if (!is_array($row) || !isset($row['data']) || !is_string($row['data'])) {
            return [];
        }

        $decoded = json_decode($row['data'], true);
        if (!is_array($decoded) || !isset($decoded['warnings']) || !is_array($decoded['warnings'])) {
            return [];
        }

        $items = [];
        foreach ($decoded['warnings'] as $entry) {
            if (!is_array($entry)) {
                continue;
            }
            $items[] = $this->normalizeWarningEntry($entry);
        }

        return $items;
    }

    /**
     * @return array<int, array<string, mixed>>
     */
    private function normalizeWarnRows(mixed $rows): array
    {
        if (!is_array($rows)) {
            return [];
        }

        $items = [];
        foreach ($rows as $row) {
            if (!is_array($row)) {
                continue;
            }
            $warnId = isset($row['warnId']) && is_string($row['warnId']) && $row['warnId'] !== ''
                ? $row['warnId']
                : (string)($row['id'] ?? '');
            $items[] = [
                'warning_id' => $warnId,
                'reason' => isset($row['reason']) && is_string($row['reason']) ? $row['reason'] : '',
                'created_by_admin_id' => 0,
                'revoked_at' => null,
                'revoke_reason' => null,
                'created_at' => '',
            ];
        }

        return $items;
    }

    /**
     * @return array<string, mixed>
     */
    private function normalizeWarningEntry(array $entry): array
    {
        $warningId = $this->warningIdForEntry($entry);
        $createdAt = '';
        if (isset($entry['date']) && is_string($entry['date'])) {
            $createdAt = $entry['date'];
        } elseif (isset($entry['created_at']) && is_string($entry['created_at'])) {
            $createdAt = $entry['created_at'];
        }

        return [
            'warning_id' => $warningId,
            'reason' => isset($entry['reason']) && is_string($entry['reason']) ? $entry['reason'] : '',
            'created_by_admin_id' => 0,
            'revoked_at' => isset($entry['revoked_at']) && is_string($entry['revoked_at']) ? $entry['revoked_at'] : null,
            'revoke_reason' => isset($entry['revoke_reason']) && is_string($entry['revoke_reason']) ? $entry['revoke_reason'] : null,
            'created_at' => $createdAt,
        ];
    }

    private function warningIdForEntry(array $entry): string
    {
        foreach (['id', 'warning_id', 'warnId'] as $key) {
            if (isset($entry[$key]) && is_string($entry[$key]) && $entry[$key] !== '') {
                return $entry[$key];
            }
        }

        $parts = [
            'date' => isset($entry['date']) && is_string($entry['date']) ? $entry['date'] : '',
            'reason' => isset($entry['reason']) && is_string($entry['reason']) ? $entry['reason'] : '',
            'admin' => isset($entry['admin']) && is_string($entry['admin']) ? $entry['admin'] : '',
            'adminIdentifier' => isset($entry['adminIdentifier']) && is_string($entry['adminIdentifier']) ? $entry['adminIdentifier'] : '',
            'expirationTime' => isset($entry['expirationTime']) ? (string)$entry['expirationTime'] : '',
        ];

        return 'auto_' . sha1(json_encode($parts, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE));
    }

    private function appendWarningToPlayerData(\PDO $pdo, string $license, string $reason, string $warningId): void
    {
        $stmt = $pdo->prepare('SELECT id, data FROM peleg_player_data WHERE license = :license LIMIT 1');
        $stmt->execute([':license' => $license]);
        $row = $stmt->fetch();

        $data = [];
        if (is_array($row) && isset($row['data']) && is_string($row['data']) && trim($row['data']) !== '') {
            $decoded = json_decode($row['data'], true);
            if (is_array($decoded)) {
                $data = $decoded;
            }
        }

        $warnings = isset($data['warnings']) && is_array($data['warnings']) ? $data['warnings'] : [];
        $warnings[] = [
            'id' => $warningId,
            'reason' => $reason,
            'date' => gmdate('Y-m-d H:i:s'),
            'admin' => $this->adminName(),
            'adminIdentifier' => $this->adminIdentifier(),
        ];
        $data['warnings'] = $warnings;

        $json = json_encode($data, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE);
        if (is_array($row) && isset($row['id'])) {
            $update = $pdo->prepare('UPDATE peleg_player_data SET data = :data WHERE id = :id');
            $update->execute([':data' => $json, ':id' => $row['id']]);
            return;
        }

        $insert = $pdo->prepare('INSERT INTO peleg_player_data (license, name, data, history) VALUES (:license, :name, :data, :history)');
        $insert->execute([
            ':license' => $license,
            ':name' => '',
            ':data' => $json,
            ':history' => '',
        ]);
    }

    private function revokeWarningInPlayerData(\PDO $pdo, string $license, string $warningId, ?string $revokeReason): bool
    {
        $stmt = $pdo->prepare('SELECT id, data FROM peleg_player_data WHERE license = :license LIMIT 1');
        $stmt->execute([':license' => $license]);
        $row = $stmt->fetch();
        if (!is_array($row) || !isset($row['data']) || !is_string($row['data'])) {
            return false;
        }

        $decoded = json_decode($row['data'], true);
        if (!is_array($decoded) || !isset($decoded['warnings']) || !is_array($decoded['warnings'])) {
            return false;
        }

        $found = false;
        foreach ($decoded['warnings'] as $idx => $entry) {
            if (!is_array($entry)) {
                continue;
            }
            if ($this->warningIdForEntry($entry) !== $warningId) {
                continue;
            }
            $entry['revoked_at'] = gmdate('Y-m-d H:i:s');
            if (is_string($revokeReason) && $revokeReason !== '') {
                $entry['revoke_reason'] = $revokeReason;
            }
            $decoded['warnings'][$idx] = $entry;
            $found = true;
            break;
        }

        if (!$found) {
            return false;
        }

        $json = json_encode($decoded, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE);
        $update = $pdo->prepare('UPDATE peleg_player_data SET data = :data WHERE id = :id');
        $update->execute([':data' => $json, ':id' => $row['id']]);

        return true;
    }

    private function adminName(): string
    {
        $auth = AuthSession::current();
        if (is_array($auth) && isset($auth['username']) && is_string($auth['username'])) {
            return $auth['username'];
        }
        return 'admin';
    }

    private function adminIdentifier(): string
    {
        $auth = AuthSession::current();
        if (is_array($auth) && isset($auth['admin_id'])) {
            return 'admin:' . (string)$auth['admin_id'];
        }
        return $this->adminName();
    }
}
