<?php
declare(strict_types=1);

namespace Peleg\Db;

final class Schema
{
    /**
     * @var array<string, array<int, string>>
     */
    private static array $columnsCache = [];

    public static function tableExists(\PDO $pdo, string $table): bool
    {
        $stmt = $pdo->prepare('SELECT 1 FROM information_schema.tables WHERE table_schema = DATABASE() AND table_name = :t LIMIT 1');
        $stmt->execute([':t' => $table]);
        return $stmt->fetchColumn() !== false;
    }

    /**
     * @return array<int, string>
     */
    public static function columns(\PDO $pdo, string $table): array
    {
        $key = strtolower($table);
        if (isset(self::$columnsCache[$key])) {
            return self::$columnsCache[$key];
        }

        $stmt = $pdo->prepare('SELECT COLUMN_NAME AS column_name FROM information_schema.columns WHERE table_schema = DATABASE() AND table_name = :t');
        $stmt->execute([':t' => $table]);

        $cols = [];
        while (($row = $stmt->fetch()) !== false) {
            if (isset($row['column_name']) && is_string($row['column_name'])) {
                $cols[] = strtolower($row['column_name']);
            }
        }

        self::$columnsCache[$key] = $cols;
        return $cols;
    }

    public static function hasColumn(\PDO $pdo, string $table, string $column): bool
    {
        $column = strtolower($column);
        return in_array($column, self::columns($pdo, $table), true);
    }
}


