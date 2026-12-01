<?php
declare(strict_types=1);

namespace Peleg\Framework;

use Peleg\Db\Schema;
use Peleg\Support\SqlIdentifier;

final class InventoryRepository
{
    public static function normalizeName(string $name): string
    {
        $name = strtolower(trim($name));
        if ($name === 'ox' || $name === 'oxinventory') {
            return 'ox_inventory';
        }
        if ($name === 'qb' || $name === 'qbcore' || $name === 'qb_inventory' || $name === 'qb-inventory') {
            return 'qb-inventory';
        }
        if ($name === 'qs' || $name === 'qs_inventory' || $name === 'qs-inventory') {
            return 'qs-inventory';
        }
        if ($name === 'vrp') {
            return 'vrp';
        }
        return $name;
    }

    /**
     * @param array<string, mixed> $player
     * @param array<string, mixed> $config
     * @return array{system:string,items:array<int, array<string, mixed>>,source?:string}
     */
    public function listForPlayer(\PDO $pdo, string $system, array $player, array $config = []): array
    {
        $system = self::normalizeName($system);
        if ($system === '') {
            $system = $this->detectSystem($pdo, $config);
        }

        if ($system === 'ox_inventory') {
            return $this->listOxInventory($pdo, $player, $config);
        }

        if ($system === 'qb-inventory' || $system === 'qs-inventory') {
            return $this->listQbInventory($pdo, $player, $config, $system);
        }

        if ($system === 'vrp') {
            return $this->listVrpInventory($pdo, $player, $config);
        }

        return [
            'system' => $system,
            'items' => [],
        ];
    }

    /**
     * @param array<string, mixed> $player
     * @param array<string, mixed> $config
     * @return array{system:string,items:array<int, array<string, mixed>>,source?:string}
     */
    private function listOxInventory(\PDO $pdo, array $player, array $config): array
    {
        $table = $this->resolveTable($pdo, $config, 'ox_inventory');
        if ($table === null) {
            return ['system' => 'ox_inventory', 'items' => []];
        }

        $cols = Schema::columns($pdo, $table);
        $ownerCol = $this->pickColumn($cols, [$config['owner_column'] ?? null, 'owner']);
        $dataCol = $this->pickColumn($cols, [$config['data_column'] ?? null, $config['items_column'] ?? null, 'data', 'items']);
        if ($ownerCol === null || $dataCol === null) {
            return ['system' => 'ox_inventory', 'items' => []];
        }

        $owners = $this->ownerCandidates($player);
        if (count($owners) === 0) {
            return ['system' => 'ox_inventory', 'items' => []];
        }

        $placeholders = [];
        $params = [];
        foreach ($owners as $idx => $owner) {
            $ph = ':o' . $idx;
            $placeholders[] = $ph;
            $params[$ph] = $owner;
        }

        $sql = 'SELECT ' . SqlIdentifier::quote($dataCol) .
            ' FROM ' . SqlIdentifier::quote($table) .
            ' WHERE ' . SqlIdentifier::quote($ownerCol) . ' IN (' . implode(',', $placeholders) . ')' .
            ' ORDER BY ' . SqlIdentifier::quote($ownerCol) . ' DESC LIMIT 1';
        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);
        $row = $stmt->fetch();

        $items = [];
        if (is_array($row) && isset($row[$dataCol])) {
            $items = $this->normalizeItems($row[$dataCol]);
        }

        return [
            'system' => 'ox_inventory',
            'items' => $items,
            'source' => $table,
        ];
    }

    /**
     * @param array<string, mixed> $player
     * @param array<string, mixed> $config
     * @return array{system:string,items:array<int, array<string, mixed>>,source?:string}
     */
    private function listQbInventory(\PDO $pdo, array $player, array $config, string $system): array
    {
        $table = $this->resolveTable($pdo, $config, 'players');
        if ($table === null) {
            return ['system' => $system, 'items' => []];
        }

        $cols = Schema::columns($pdo, $table);
        $inventoryCol = $this->pickColumn($cols, [
            $config['inventory_column'] ?? null,
            $config['items_column'] ?? null,
            $config['data_column'] ?? null,
            'inventory',
            'items',
        ]);
        if ($inventoryCol === null) {
            return ['system' => $system, 'items' => []];
        }

        $matchCols = array_values(array_unique(array_filter([
            $this->pickColumn($cols, [$config['owner_column'] ?? null, $config['license_column'] ?? null, 'license']),
            $this->pickColumn($cols, [$config['citizenid_column'] ?? null, 'citizenid']),
            $this->pickColumn($cols, [$config['identifier_column'] ?? null, 'identifier']),
        ], static fn (?string $value): bool => $value !== null)));
        if (count($matchCols) === 0) {
            return ['system' => $system, 'items' => []];
        }

        $conditions = [];
        $params = [];
        $owners = $this->ownerCandidates($player);
        $index = 0;
        foreach ($matchCols as $col) {
            foreach ($owners as $owner) {
                $param = ':v' . $index;
                $conditions[] = SqlIdentifier::quote($col) . ' = ' . $param;
                $params[$param] = $owner;
                $index++;
            }
        }

        if (count($conditions) === 0) {
            return ['system' => $system, 'items' => []];
        }

        $sql = 'SELECT ' . SqlIdentifier::quote($inventoryCol) .
            ' FROM ' . SqlIdentifier::quote($table) .
            ' WHERE ' . implode(' OR ', $conditions) . ' LIMIT 1';
        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);
        $row = $stmt->fetch();

        $items = [];
        if (is_array($row) && isset($row[$inventoryCol])) {
            $items = $this->normalizeItems($row[$inventoryCol]);
        }

        return [
            'system' => $system,
            'items' => $items,
            'source' => $table,
        ];
    }

    /**
     * @param array<string, mixed> $player
     * @param array<string, mixed> $config
     * @return array{system:string,items:array<int, array<string, mixed>>,source?:string}
     */
    private function listVrpInventory(\PDO $pdo, array $player, array $config): array
    {
        $userIds = $this->vrpUserCandidates($player);
        if (count($userIds) === 0) {
            return ['system' => 'vrp', 'items' => []];
        }

        if (Schema::tableExists($pdo, 'vrp_user_data')) {
            $cols = Schema::columns($pdo, 'vrp_user_data');
            $userIdCol = $this->pickColumn($cols, ['user_id']);
            $keyCol = $this->pickColumn($cols, ['dkey']);
            $valueCol = $this->pickColumn($cols, ['dvalue']);
            if ($userIdCol !== null && $keyCol !== null && $valueCol !== null) {
                $idPlaceholders = [];
                $params = [];
                foreach ($userIds as $idx => $userId) {
                    $param = ':u' . $idx;
                    $idPlaceholders[] = $param;
                    $params[$param] = $userId;
                }

                $keys = ['vRP:datatable', 'Datatable', 'vRP:inventory', 'inventory'];
                $keyPlaceholders = [];
                foreach ($keys as $idx => $key) {
                    $param = ':k' . $idx;
                    $keyPlaceholders[] = $param;
                    $params[$param] = $key;
                }

                $sql = 'SELECT ' . SqlIdentifier::quote($valueCol) .
                    ' FROM ' . SqlIdentifier::quote('vrp_user_data') .
                    ' WHERE ' . SqlIdentifier::quote($userIdCol) . ' IN (' . implode(',', $idPlaceholders) . ')' .
                    ' AND ' . SqlIdentifier::quote($keyCol) . ' IN (' . implode(',', $keyPlaceholders) . ')' .
                    ' ORDER BY ' . SqlIdentifier::quote($userIdCol) . ' DESC';
                $stmt = $pdo->prepare($sql);
                $stmt->execute($params);
                $rows = $stmt->fetchAll();

                foreach ($rows as $row) {
                    if (!is_array($row) || !array_key_exists($valueCol, $row)) {
                        continue;
                    }
                    $items = $this->normalizeItems($row[$valueCol]);
                    if (count($items) > 0) {
                        return [
                            'system' => 'vrp',
                            'items' => $items,
                            'source' => 'vrp_user_data',
                        ];
                    }
                }
            }
        }

        $table = Schema::tableExists($pdo, 'vrp_users') ? 'vrp_users' : null;
        if ($table === null) {
            return ['system' => 'vrp', 'items' => []];
        }

        $cols = Schema::columns($pdo, $table);
        $idCol = $this->pickColumn($cols, ['id']);
        $inventoryCols = array_values(array_filter([
            $this->pickColumn($cols, [$config['inventory_column'] ?? null, 'inventory']),
            $this->pickColumn($cols, [$config['items_column'] ?? null, 'items']),
            $this->pickColumn($cols, [$config['data_column'] ?? null, 'data']),
        ], static fn (?string $value): bool => $value !== null));

        if ($idCol === null || count($inventoryCols) === 0) {
            return ['system' => 'vrp', 'items' => []];
        }

        $placeholders = [];
        $params = [];
        foreach ($userIds as $idx => $userId) {
            $param = ':u' . $idx;
            $placeholders[] = $param;
            $params[$param] = $userId;
        }

        $select = array_merge([$idCol], $inventoryCols);
        $sql = 'SELECT ' . implode(', ', array_map(static fn (string $col): string => SqlIdentifier::quote($col), $select)) .
            ' FROM ' . SqlIdentifier::quote($table) .
            ' WHERE ' . SqlIdentifier::quote($idCol) . ' IN (' . implode(',', $placeholders) . ')' .
            ' LIMIT 1';
        $stmt = $pdo->prepare($sql);
        $stmt->execute($params);
        $row = $stmt->fetch();

        if (!is_array($row)) {
            return ['system' => 'vrp', 'items' => []];
        }

        foreach ($inventoryCols as $col) {
            if (!array_key_exists($col, $row)) {
                continue;
            }
            $items = $this->normalizeItems($row[$col]);
            if (count($items) > 0) {
                return [
                    'system' => 'vrp',
                    'items' => $items,
                    'source' => $table,
                ];
            }
        }

        return ['system' => 'vrp', 'items' => []];
    }

    private function detectSystem(\PDO $pdo, array $config): string
    {
        $table = $this->cleanIdentifier($config['table'] ?? null);
        if ($table !== null && Schema::tableExists($pdo, $table)) {
            if ($table === 'vrp_user_data' || $table === 'vrp_users') {
                return 'vrp';
            }
            return 'qb-inventory';
        }
        if (Schema::tableExists($pdo, 'vrp_user_data')) {
            return 'vrp';
        }
        if (Schema::tableExists($pdo, 'vrp_users')) {
            $cols = Schema::columns($pdo, 'vrp_users');
            if (in_array('inventory', $cols, true) || in_array('items', $cols, true) || in_array('data', $cols, true)) {
                return 'vrp';
            }
        }
        if (Schema::tableExists($pdo, 'ox_inventory')) {
            return 'ox_inventory';
        }
        if (Schema::tableExists($pdo, 'players')) {
            $cols = Schema::columns($pdo, 'players');
            if (in_array('inventory', $cols, true) || in_array('items', $cols, true)) {
                return 'qb-inventory';
            }
        }
        return '';
    }

    private function resolveTable(\PDO $pdo, array $config, string $defaultTable): ?string
    {
        $table = $this->cleanIdentifier($config['table'] ?? null);
        if ($table !== null && Schema::tableExists($pdo, $table)) {
            return $table;
        }
        if (Schema::tableExists($pdo, $defaultTable)) {
            return $defaultTable;
        }
        return null;
    }

    /**
     * @param array<int, string> $columns
     * @param array<int, string|null> $candidates
     */
    private function pickColumn(array $columns, array $candidates): ?string
    {
        foreach ($candidates as $candidate) {
            $candidate = $this->cleanIdentifier($candidate);
            if ($candidate !== null && in_array($candidate, $columns, true)) {
                return $candidate;
            }
        }
        return null;
    }

    private function cleanIdentifier(mixed $value): ?string
    {
        if (!is_string($value)) {
            return null;
        }
        $value = SqlIdentifier::normalize($value);
        if ($value === '' || !SqlIdentifier::isValid($value)) {
            return null;
        }
        return $value;
    }

    /**
     * @param array<string, mixed> $player
     * @return array<int, string>
     */
    private function ownerCandidates(array $player): array
    {
        $candidates = [];
        foreach (['license', 'citizenid', 'identifier'] as $key) {
            if (isset($player[$key]) && is_string($player[$key]) && trim($player[$key]) !== '') {
                $candidates[] = trim($player[$key]);
            }
        }
        return array_values(array_unique($candidates));
    }

    /**
     * @param array<string, mixed> $player
     * @return array<int, int>
     */
    private function vrpUserCandidates(array $player): array
    {
        $candidates = [];
        foreach (['citizenid', 'identifier', 'license'] as $key) {
            if (!isset($player[$key])) {
                continue;
            }
            $value = $player[$key];
            if (is_string($value) || is_numeric($value)) {
                $numeric = (int)$value;
                if ($numeric > 0) {
                    $candidates[] = $numeric;
                }
            }
        }

        return array_values(array_unique($candidates));
    }

    /**
     * @return array<int, array<string, mixed>>
     */
    private function normalizeItems(mixed $payload): array
    {
        if (is_string($payload)) {
            $decoded = json_decode($payload, true);
            if ($decoded !== null) {
                $payload = $decoded;
            }
        }

        if (is_array($payload) && isset($payload['inventory']) && is_array($payload['inventory'])) {
            $payload = $payload['inventory'];
        } elseif (is_array($payload) && isset($payload['items']) && is_array($payload['items'])) {
            $payload = $payload['items'];
        } elseif (is_array($payload) && isset($payload['data']) && is_array($payload['data'])) {
            if (isset($payload['data']['inventory']) && is_array($payload['data']['inventory'])) {
                $payload = $payload['data']['inventory'];
            } elseif (isset($payload['data']['items']) && is_array($payload['data']['items'])) {
                $payload = $payload['data']['items'];
            } else {
                $payload = $payload['data'];
            }
        }

        if (!is_array($payload)) {
            return [];
        }

        $items = [];
        foreach ($payload as $key => $item) {
            if (is_array($item)) {
                $name = isset($item['name']) && is_string($item['name']) ? trim($item['name']) : '';
                if ($name === '') {
                    continue;
                }
                $amount = 1;
                if (isset($item['amount']) && is_numeric($item['amount'])) {
                    $amount = (int)$item['amount'];
                } elseif (isset($item['count']) && is_numeric($item['count'])) {
                    $amount = (int)$item['count'];
                } elseif (isset($item['qty']) && is_numeric($item['qty'])) {
                    $amount = (int)$item['qty'];
                }

                $entry = ['name' => $name, 'amount' => $amount];
                if (isset($item['slot']) && is_numeric($item['slot'])) {
                    $entry['slot'] = (int)$item['slot'];
                }
                if (isset($item['metadata']) && is_array($item['metadata'])) {
                    $entry['metadata'] = $item['metadata'];
                } elseif (isset($item['info']) && is_array($item['info'])) {
                    $entry['metadata'] = $item['info'];
                }
                $items[] = $entry;
                continue;
            }

            if (is_string($item)) {
                $items[] = ['name' => $item, 'amount' => 1];
                continue;
            }

            if (is_numeric($item) && is_string($key)) {
                $items[] = ['name' => $key, 'amount' => (int)$item];
                continue;
            }

            if (is_string($key)) {
                $items[] = ['name' => $key, 'amount' => 1];
            }
        }

        return $items;
    }
}



