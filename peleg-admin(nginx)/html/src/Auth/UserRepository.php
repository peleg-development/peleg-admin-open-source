<?php
declare(strict_types=1);

namespace Peleg\Auth;

use Peleg\Db\Schema;

final class UserRepository
{
    /**
     * @return array<string, mixed>|null
     */
    public function findByUsername(\PDO $pdo, string $usersTable, string $username): ?array
    {
        return $this->find($pdo, $usersTable, 'username', $username);
    }

    public function findById(\PDO $pdo, string $usersTable, int $id): ?array
    {
        return $this->find($pdo, $usersTable, 'id', $id);
    }

    private function find(\PDO $pdo, string $usersTable, string $column, string|int $value): ?array
    {
        if (!Schema::tableExists($pdo, $usersTable)) {
            return null;
        }

        $cols = Schema::columns($pdo, $usersTable);
        $hasDisplayName = in_array('display_name', $cols, true);
        $hasIsActive = in_array('is_active', $cols, true);
        $hasMustChange = in_array('must_change_password', $cols, true);
        $groupCol = $this->pickColumn($cols, ['group_id', 'group', 'groupid', 'group_id']);

        $select = [
            $this->selectColumn('id'),
            $this->selectColumn('username'),
            $this->selectColumn('password'),
        ];
        if ($groupCol !== null) {
            $select[] = $this->selectColumn($groupCol, 'group_id');
        }

        if ($hasDisplayName) {
            $select[] = $this->selectColumn('display_name');
        }
        if ($hasIsActive) {
            $select[] = $this->selectColumn('is_active');
        }
        if ($hasMustChange) {
            $select[] = $this->selectColumn('must_change_password');
        }

        $sql = 'SELECT ' . implode(', ', $select) . ' FROM ' . $this->quoteIdent($usersTable) . ' WHERE ' . $this->quoteIdent($column) . ' = :value LIMIT 2';
        $stmt = $pdo->prepare($sql);
        $stmt->execute([':value' => $value]);
        $rows = $stmt->fetchAll();

        return count($rows) === 1 ? $rows[0] : null;
    }

    /**
     * @param array<int, string> $columns
     * @param array<int, string> $candidates
     */
    private function pickColumn(array $columns, array $candidates): ?string
    {
        foreach ($candidates as $candidate) {
            $candidate = strtolower($candidate);
            if (in_array($candidate, $columns, true)) {
                return $candidate;
            }
        }
        return null;
    }

    private function selectColumn(string $column, ?string $alias = null): string
    {
        $expr = $this->quoteIdent($column);
        if ($alias !== null && $alias !== $column) {
            $expr .= ' AS ' . $this->quoteIdent($alias);
        }
        return $expr;
    }

    private function quoteIdent(string $ident): string
    {
        return '`' . str_replace('`', '``', $ident) . '`';
    }
}


