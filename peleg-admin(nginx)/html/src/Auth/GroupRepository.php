<?php
declare(strict_types=1);

namespace Peleg\Auth;

use Peleg\Db\Schema;
use Peleg\Auth\Permissions;

final class GroupRepository
{
    /**
     * @return array<string, bool>|array<int, string>
     */
    public function permissionsByGroupId(\PDO $pdo, string $groupsTable, int $groupId): array
    {
        if (!Schema::tableExists($pdo, $groupsTable)) {
            return [];
        }

        $cols = Schema::columns($pdo, $groupsTable);
        $permissionsCol = in_array('permissions', $cols, true) ? 'permissions' : (in_array('permissions_json', $cols, true) ? 'permissions_json' : null);
        if ($permissionsCol === null) {
            return [];
        }

        $sql = 'SELECT ' . $this->quoteIdent($permissionsCol) . ' AS perms FROM ' . $this->quoteIdent($groupsTable) . ' WHERE id = :id LIMIT 1';
        $stmt = $pdo->prepare($sql);
        $stmt->execute([':id' => $groupId]);
        $row = $stmt->fetch();
        if (!is_array($row) || !isset($row['perms']) || !is_string($row['perms'])) {
            return [];
        }

        $raw = trim($row['perms']);
        if ($raw === '') {
            return [];
        }

        $decoded = json_decode($raw, true);
        if (is_array($decoded)) {
            return Permissions::normalize($decoded);
        }
        if (is_string($decoded)) {
            return Permissions::normalize([$decoded]);
        }

        return Permissions::normalize([$raw]);
    }

    private function quoteIdent(string $ident): string
    {
        return '`' . str_replace('`', '``', $ident) . '`';
    }
}


