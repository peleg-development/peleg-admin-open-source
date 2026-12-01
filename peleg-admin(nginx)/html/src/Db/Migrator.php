<?php
declare(strict_types=1);

namespace Peleg\Db;

final class Migrator
{
    private \PDO $pdo;
    private string $migrationsPath;

    public function __construct(\PDO $pdo, string $migrationsPath)
    {
        $this->pdo = $pdo;
        $this->migrationsPath = rtrim($migrationsPath, DIRECTORY_SEPARATOR);
    }

    /**
     * @return array<int, string>
     */
    public function runPending(): array
    {
        $this->ensureMigrationsTable();
        $applied = array_flip($this->appliedMigrations());

        $files = glob($this->migrationsPath . DIRECTORY_SEPARATOR . '*.sql');
        if (!is_array($files)) {
            return [];
        }

        sort($files, SORT_STRING);

        $ran = [];
        foreach ($files as $file) {
            $name = basename($file);
            if (isset($applied[$name])) {
                continue;
            }

            $sql = (string)file_get_contents($file);
            $this->runSqlBatch($sql);
            $this->markApplied($name);
            $ran[] = $name;
        }

        return $ran;
    }

    private function ensureMigrationsTable(): void
    {
        $this->pdo->exec(
            'CREATE TABLE IF NOT EXISTS peleg_migrations (' .
            'id INT UNSIGNED NOT NULL AUTO_INCREMENT,' .
            'name VARCHAR(190) NOT NULL,' .
            'applied_at DATETIME NOT NULL,' .
            'PRIMARY KEY (id),' .
            'UNIQUE KEY uq_peleg_migrations_name (name)' .
            ') ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci'
        );
    }

    /**
     * @return array<int, string>
     */
    private function appliedMigrations(): array
    {
        $rows = $this->pdo->query('SELECT name FROM peleg_migrations ORDER BY id ASC')->fetchAll();
        $out = [];
        foreach ($rows as $row) {
            if (isset($row['name']) && is_string($row['name'])) {
                $out[] = $row['name'];
            }
        }
        return $out;
    }

    private function markApplied(string $name): void
    {
        $stmt = $this->pdo->prepare('INSERT INTO peleg_migrations (name, applied_at) VALUES (:name, :applied_at)');
        $stmt->execute([
            ':name' => $name,
            ':applied_at' => gmdate('Y-m-d H:i:s'),
        ]);
    }

    private function runSqlBatch(string $sql): void
    {
        $statements = $this->splitSqlStatements($sql);
        foreach ($statements as $statement) {
            $this->pdo->exec($statement);
        }
    }

    /**
     * @return array<int, string>
     */
    private function splitSqlStatements(string $sql): array
    {
        $sql = str_replace("\r\n", "\n", $sql);
        $sql = trim($sql);
        if ($sql === '') {
            return [];
        }

        $chunks = explode(';', $sql);
        $out = [];
        foreach ($chunks as $chunk) {
            $chunk = trim($chunk);
            if ($chunk === '') {
                continue;
            }
            $out[] = $chunk;
        }

        return $out;
    }
}


