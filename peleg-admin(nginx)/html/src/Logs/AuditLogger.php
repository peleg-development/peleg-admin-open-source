<?php
declare(strict_types=1);

namespace Peleg\Logs;

use Peleg\Config\DbConfigRepository;
use Peleg\Db\Schema;

final class AuditLogger
{
    /**
     * @param array<string, mixed> $metadata
     */
    public function log(
        \PDO $pdo,
        int $serverId,
        ?int $adminId,
        string $action,
        ?string $targetLicense,
        ?string $targetName,
        ?string $ip,
        array $metadata = []
    ): void {
        if (!Schema::tableExists($pdo, 'peleg_admin_logs')) {
            return;
        }

        $configs = new DbConfigRepository();
        $cfg = $configs->get($pdo, $serverId);
        $logging = isset($cfg['logging']) && is_array($cfg['logging']) ? $cfg['logging'] : [];
        if (array_key_exists('show_player_ips', $logging) && $logging['show_player_ips'] === false) {
            $ip = null;
        }

        $encoded = json_encode($metadata, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE | JSON_INVALID_UTF8_SUBSTITUTE);
        if (!Schema::hasColumn($pdo, 'peleg_admin_logs', 'server_id')) {
            $stmt = $pdo->prepare(
                'INSERT INTO peleg_admin_logs (admin_identifier, admin_name, action, target, details, created) '
                . 'VALUES (:identifier, :name, :action, :target, :details, :created)'
            );
            $stmt->execute([
                ':identifier' => $adminId === null ? 'web:anonymous' : 'web:' . $adminId,
                ':name' => substr((string)($_SESSION['peleg_auth']['username'] ?? 'Web Panel'), 0, 100),
                ':action' => $action,
                ':target' => substr((string)($targetLicense ?? $targetName ?? ''), 0, 100),
                ':details' => $encoded,
                ':created' => time(),
            ]);
            return;
        }

        $stmt = $pdo->prepare(
            'INSERT INTO peleg_admin_logs (server_id, admin_id, action, target_license, target_name, ip, metadata_json) ' .
            'VALUES (:server_id, :admin_id, :action, :target_license, :target_name, :ip, :meta)'
        );

        $stmt->execute([
            ':server_id' => $serverId,
            ':admin_id' => $adminId,
            ':action' => $action,
            ':target_license' => $targetLicense,
            ':target_name' => $targetName,
            ':ip' => $ip,
            ':meta' => $encoded,
        ]);
    }
}


