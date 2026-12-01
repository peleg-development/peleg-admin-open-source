<?php
declare(strict_types=1);

namespace Peleg\Config;

use Peleg\Db\Schema;

final class DbConfigRepository
{
    /**
     * @return array<string, mixed>
     */
    public function get(\PDO $pdo, int $serverId): array
    {
        if (!Schema::tableExists($pdo, 'peleg_panel_config')) {
            return [];
        }

        $stmt = $pdo->prepare('SELECT config_json FROM peleg_panel_config WHERE server_id = :sid LIMIT 1');
        $stmt->execute([':sid' => $serverId]);
        $row = $stmt->fetch();

        if (!is_array($row) || !isset($row['config_json']) || !is_string($row['config_json'])) {
            return [];
        }

        $decoded = json_decode($row['config_json'], true);
        return is_array($decoded) ? $decoded : [];
    }

    /**
     * @param array<string, mixed> $config
     */
    public function put(\PDO $pdo, int $serverId, array $config): void
    {
        if (!Schema::tableExists($pdo, 'peleg_panel_config')) {
            return;
        }

        $json = json_encode($config, JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE);
        $stmt = $pdo->prepare(
            'INSERT INTO peleg_panel_config (server_id, version, config_json) VALUES (:sid, 1, :json) ' .
            'ON DUPLICATE KEY UPDATE config_json = VALUES(config_json), updated_at = CURRENT_TIMESTAMP'
        );
        $stmt->execute([
            ':sid' => $serverId,
            ':json' => $json,
        ]);
    }
}


