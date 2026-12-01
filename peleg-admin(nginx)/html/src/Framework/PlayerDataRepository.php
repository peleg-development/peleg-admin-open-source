<?php
declare(strict_types=1);

namespace Peleg\Framework;

use Peleg\Db\Schema;
use Peleg\Support\SqlIdentifier;

final class PlayerDataRepository
{
    /**
     * @param array<string, mixed> $config
     * @return array{items:array<int, array{key:string,value:mixed}>,red:mixed}
     */
    public function listForLicense(\PDO $pdo, string $license, array $config = [], bool $includeWarnings = false): array
    {
        $table = $this->resolveTable($pdo, $config, 'peleg_player_data');
        if ($table === null) {
            return ['items' => [], 'red' => null];
        }

        $cols = Schema::columns($pdo, $table);
        $licenseCol = $this->pickColumn($cols, [$config['license_column'] ?? null, 'license']);
        $keyCol = $this->pickColumn($cols, [$config['key_column'] ?? null, 'key']);
        $valueCol = $this->pickColumn($cols, [$config['value_column'] ?? null, 'value', 'data']);

        if ($licenseCol === null || $valueCol === null) {
            return ['items' => [], 'red' => null];
        }

        $select = [$licenseCol, $valueCol];
        if ($keyCol !== null) {
            $select[] = $keyCol;
        }

        $orderBy = $this->pickColumn($cols, ['updated_at', 'created_at', 'id']);
        $sql = 'SELECT ' . implode(', ', array_map(static fn (string $col): string => SqlIdentifier::quote($col), $select)) .
            ' FROM ' . SqlIdentifier::quote($table) .
            ' WHERE ' . SqlIdentifier::quote($licenseCol) . ' = :license';
        if ($orderBy !== null) {
            $sql .= ' ORDER BY ' . SqlIdentifier::quote($orderBy) . ' DESC';
        }

        $stmt = $pdo->prepare($sql);
        $stmt->execute([':license' => $license]);
        $rows = $stmt->fetchAll();

        $items = [];
        $red = null;
        foreach ($rows as $row) {
            if (!is_array($row)) {
                continue;
            }

            $value = $row[$valueCol] ?? null;
            if (is_string($value)) {
                $decoded = json_decode($value, true);
                if ($decoded !== null) {
                    $value = $decoded;
                }
            }

            $key = $keyCol !== null && isset($row[$keyCol]) && is_string($row[$keyCol]) ? trim($row[$keyCol]) : '';
            if ($key === '' && $keyCol === null) {
                $key = 'value';
            }
            if (!$includeWarnings) {
                if (strcasecmp($key, 'warnings') === 0 || ($keyCol === null && !is_array($value))) {
                    continue;
                }
                if (is_array($value)) {
                    $value = $this->withoutWarnings($value);
                }
            }

            $items[] = ['key' => $key, 'value' => $value];
            if ($key === 'red') {
                $red = $value;
            }
        }

        return [
            'items' => $items,
            'red' => $red,
        ];
    }

    private function withoutWarnings(array $data): array
    {
        foreach ($data as $key => $value) {
            if (is_string($key) && strcasecmp($key, 'warnings') === 0) {
                unset($data[$key]);
            } elseif (is_array($value)) {
                $data[$key] = $this->withoutWarnings($value);
            }
        }
        return $data;
    }

    /**
     * @param array<string, mixed> $config
     * @return array<string, array<string, string>>
     */
    public function listIdentifiers(\PDO $pdo, array $config = []): array
    {
        $table = $this->resolveTable($pdo, $config, 'peleg_player_data');
        if ($table === null) {
            return [];
        }

        $cols = Schema::columns($pdo, $table);
        $licenseCol = $this->pickColumn($cols, [$config['license_column'] ?? null, 'license']);
        $keyCol = $this->pickColumn($cols, [$config['key_column'] ?? null, 'key']);
        $valueCol = $this->pickColumn($cols, [$config['value_column'] ?? null, 'value', 'data']);

        if ($licenseCol === null || $valueCol === null) {
            return [];
        }

        $select = [$licenseCol, $valueCol];
        if ($keyCol !== null) {
            $select[] = $keyCol;
        }

        $sql = 'SELECT ' . implode(', ', array_map(static fn (string $col): string => SqlIdentifier::quote($col), $select)) .
            ' FROM ' . SqlIdentifier::quote($table);
        $rows = $pdo->query($sql)->fetchAll();

        $out = [];
        foreach ($rows as $row) {
            if (!is_array($row)) {
                continue;
            }

            $license = isset($row[$licenseCol]) && is_string($row[$licenseCol]) ? trim($row[$licenseCol]) : '';
            if ($license === '') {
                continue;
            }

            $value = $row[$valueCol] ?? null;
            if (is_string($value)) {
                $decoded = json_decode($value, true);
                if ($decoded !== null) {
                    $value = $decoded;
                }
            }

            $key = $keyCol !== null && isset($row[$keyCol]) && is_string($row[$keyCol]) ? trim($row[$keyCol]) : '';
            if ($key === 'identifiers' && is_array($value)) {
                $out[$license] = $this->sanitizeIdentifiers($value);
                continue;
            }

            if (is_array($value) && isset($value['identifiers']) && is_array($value['identifiers'])) {
                $out[$license] = $this->sanitizeIdentifiers($value['identifiers']);
            }
        }

        return $out;
    }

    /**
     * @param array<string, mixed> $config
     * @return array<string, array<string, mixed>>
     */
    public function listPresence(\PDO $pdo, array $config = []): array
    {
        $table = $this->resolveTable($pdo, $config, 'peleg_player_data');
        if ($table === null) {
            return [];
        }

        $cols = Schema::columns($pdo, $table);
        $licenseCol = $this->pickColumn($cols, [$config['license_column'] ?? null, 'license']);
        $keyCol = $this->pickColumn($cols, [$config['key_column'] ?? null, 'key']);
        $valueCol = $this->pickColumn($cols, [$config['value_column'] ?? null, 'value', 'data']);
        $nameCol = $this->pickColumn($cols, ['name']);

        if ($licenseCol === null || $valueCol === null) {
            return [];
        }

        $select = [$licenseCol, $valueCol];
        if ($keyCol !== null) {
            $select[] = $keyCol;
        }
        if ($nameCol !== null) {
            $select[] = $nameCol;
        }

        $sql = 'SELECT ' . implode(', ', array_map(static fn (string $col): string => SqlIdentifier::quote($col), $select)) .
            ' FROM ' . SqlIdentifier::quote($table);
        $rows = $pdo->query($sql)->fetchAll();

        $out = [];
        foreach ($rows as $row) {
            if (!is_array($row)) {
                continue;
            }

            $license = isset($row[$licenseCol]) && is_string($row[$licenseCol]) ? trim($row[$licenseCol]) : '';
            if ($license === '') {
                continue;
            }

            if (!isset($out[$license])) {
                $out[$license] = ['license' => $license];
            }

            if ($nameCol !== null && isset($row[$nameCol]) && is_string($row[$nameCol])) {
                $name = trim($row[$nameCol]);
                if ($name !== '') {
                    $out[$license]['name'] = $name;
                }
            }

            $value = $row[$valueCol] ?? null;
            if (is_string($value)) {
                $decoded = json_decode($value, true);
                if ($decoded !== null) {
                    $value = $decoded;
                }
            }

            $key = $keyCol !== null && isset($row[$keyCol]) && is_string($row[$keyCol]) ? trim($row[$keyCol]) : '';
            if ($key !== '') {
                if ($key === 'identifiers' && is_array($value)) {
                    $out[$license]['identifiers'] = $this->sanitizeIdentifiers($value);
                } elseif ($key === 'last_seen' && is_string($value)) {
                    $out[$license]['last_seen'] = trim($value);
                } elseif ($key === 'playtime' && is_numeric($value)) {
                    $out[$license]['playtime'] = (int)$value;
                } elseif ($key === 'trust_score' && is_numeric($value)) {
                    $out[$license]['trust_score'] = (int)$value;
                } elseif ($key === 'vrp_user_id' && is_numeric($value)) {
                    $out[$license]['vrp_user_id'] = (string)(int)$value;
                }
                continue;
            }

            if (!is_array($value)) {
                continue;
            }

            if (isset($value['identifiers']) && is_array($value['identifiers'])) {
                $out[$license]['identifiers'] = $this->sanitizeIdentifiers($value['identifiers']);
            }
            if (isset($value['last_seen']) && is_string($value['last_seen'])) {
                $lastSeen = trim($value['last_seen']);
                if ($lastSeen !== '') {
                    $out[$license]['last_seen'] = $lastSeen;
                }
            }
            if (isset($value['playtime']) && is_numeric($value['playtime'])) {
                $out[$license]['playtime'] = (int)$value['playtime'];
            }
            if (isset($value['trust_score']) && is_numeric($value['trust_score'])) {
                $out[$license]['trust_score'] = (int)$value['trust_score'];
            }
            if (isset($value['vrp_user_id']) && is_numeric($value['vrp_user_id'])) {
                $out[$license]['vrp_user_id'] = (string)(int)$value['vrp_user_id'];
            }
            if ((!isset($out[$license]['name']) || !is_string($out[$license]['name']) || trim((string)$out[$license]['name']) === '') &&
                isset($value['name']) && is_string($value['name']) && trim($value['name']) !== '') {
                $out[$license]['name'] = trim($value['name']);
            }
        }

        return $out;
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
     * @param array<string, mixed> $identifiers
     * @return array<string, string>
     */
    private function sanitizeIdentifiers(array $identifiers): array
    {
        $out = [];
        foreach ($identifiers as $key => $value) {
            if (!is_string($key)) {
                continue;
            }
            if (is_string($value)) {
                $out[$key] = $value;
                continue;
            }
            if (is_numeric($value)) {
                $out[$key] = (string)$value;
            }
        }
        return $out;
    }
}



