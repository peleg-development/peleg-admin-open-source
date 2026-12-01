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
        if (!is_array($decoded)) {
            return [];
        }

        // Older settings editors could choose arbitrary SQL objects. Only apply
        // physical mappings saved through the owner-authorized endpoints.
        $inventoryName = $decoded['inventory']['name'] ?? null;
        foreach (['players', 'peleg', 'inventory'] as $section) {
            $key = 'approved_' . $section . '_mapping';
            $decoded[$section] = is_array($decoded[$key] ?? null) ? $decoded[$key] : [];
            unset($decoded[$key]);
        }
        if (is_string($inventoryName)) {
            $decoded['inventory']['name'] = $inventoryName;
        }
        return $decoded;
    }

    /**
     * @param array<string, mixed> $sections Completed top-level sections owned by this operation.
     */
    public function putSections(\PDO $pdo, int $serverId, array $sections): void
    {
        $updates = [];
        $params = [
            ':sid' => $serverId,
            ':json' => json_encode($sections, JSON_THROW_ON_ERROR),
        ];
        foreach (array_keys($sections) as $i => $key) {
            $updates[] = ":path$i, JSON_EXTRACT(VALUES(config_json), :value_path$i)";
            $params[":path$i"] = '$.' . $key;
            $params[":value_path$i"] = '$.' . $key;
        }
        $stmt = $pdo->prepare(
            'INSERT INTO peleg_panel_config (server_id, version, config_json) VALUES (:sid, 1, :json) ' .
            'ON DUPLICATE KEY UPDATE config_json = JSON_SET(config_json, ' . implode(', ', $updates) . ')'
        );
        $stmt->execute($params);
    }
}


