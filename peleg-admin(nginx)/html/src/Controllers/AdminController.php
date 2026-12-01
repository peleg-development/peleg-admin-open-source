<?php
declare(strict_types=1);

namespace Peleg\Controllers;

use Peleg\Auth\GroupRepository;
use Peleg\Auth\UserRepository;

use Peleg\App;
use Peleg\Auth\AuthSession;
use Peleg\Auth\Authorization;
use Peleg\Config\DbConfigRepository;
use Peleg\Db\Schema;
use Peleg\Framework\PlayerDataRepository;
use Peleg\Http\Request;
use Peleg\Http\Response;
use Peleg\Logs\AuditLogger;
use Peleg\Security\Csrf;

final class AdminController
{
    private App $app;
    private DbConfigRepository $configs;
    private PlayerDataRepository $playerData;
    private AuditLogger $audit;

    public function __construct(App $app)
    {
        $this->app = $app;
        $this->configs = new DbConfigRepository();
        $this->playerData = new PlayerDataRepository();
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
        if (!Authorization::can('admins.view')) {
            return Response::json(['ok' => false, 'error' => 'forbidden'], 403);
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $usersTable = $this->app->authUsersTable();
        $groupsTable = $this->app->authGroupsTable();

        if (!Schema::tableExists($pdo, $usersTable)) {
            $groups = $this->loadGroups($pdo, $groupsTable);
            return Response::json(['ok' => true, 'items' => [], 'groups' => $groups['groups']]);
        }

        $columns = Schema::columns($pdo, $usersTable);
        $hasDisplayName = in_array('display_name', $columns, true);
        $hasIsActive = in_array('is_active', $columns, true);
        $hasMustChange = in_array('must_change_password', $columns, true);
        $hasCreatedAt = in_array('created_at', $columns, true);
        $hasUpdatedAt = in_array('updated_at', $columns, true);
        $hasIdentifier = in_array('identifier', $columns, true);
        $groupCol = $this->pickColumn($columns, ['group_id', 'group', 'groupid']);

        $select = ['id', 'username'];
        if ($hasIdentifier) {
            $select[] = 'identifier';
        }
        if ($hasDisplayName) {
            $select[] = 'display_name';
        }
        if ($hasIsActive) {
            $select[] = 'is_active';
        }
        if ($hasMustChange) {
            $select[] = 'must_change_password';
        }
        if ($hasCreatedAt) {
            $select[] = 'created_at';
        }
        if ($hasUpdatedAt) {
            $select[] = 'updated_at';
        }
        if ($groupCol !== null) {
            $select[] = $groupCol . ' AS group_id';
        }

        $sql = 'SELECT ' . implode(', ', $select) . ' FROM ' . $this->quoteIdent($usersTable) . ' ORDER BY id ASC';
        
        try {
            $stmt = $pdo->prepare($sql);
            $stmt->execute();
            $rows = $stmt->fetchAll();
        } catch (\Throwable $e) {
            return Response::json(['ok' => true, 'items' => []]);
        }

        $groupsInfo = $this->loadGroups($pdo, $groupsTable);
        $groupNames = $groupsInfo['names'];
        $groups = $groupsInfo['groups'];

        $identifierLookup = $this->buildIdentifierLookup($pdo);

        $items = [];
        foreach ($rows as $row) {
            if (!is_array($row)) {
                continue;
            }

            $identifier = $hasIdentifier && isset($row['identifier']) && is_string($row['identifier']) ? trim($row['identifier']) : '';
            $pelegIdentifiers = null;
            $pelegLicense = null;
            if ($identifier !== '' && isset($identifierLookup[$identifier])) {
                $match = $identifierLookup[$identifier];
                $pelegLicense = $match['license'];
                $pelegIdentifiers = $match['identifiers'];
            }

            $groupId = isset($row['group_id']) ? (int)$row['group_id'] : 0;
            $groupName = $groupId > 0 && isset($groupNames[$groupId]) ? $groupNames[$groupId] : null;

            $items[] = [
                'id' => (int)($row['id'] ?? 0),
                'username' => (string)($row['username'] ?? ''),
                'identifier' => $identifier !== '' ? $identifier : null,
                'peleg_license' => $pelegLicense,
                'peleg_identifiers' => $pelegIdentifiers,
                'display_name' => $hasDisplayName && isset($row['display_name']) && is_string($row['display_name']) ? $row['display_name'] : null,
                'is_active' => $hasIsActive ? (isset($row['is_active']) && (int)$row['is_active'] === 1) : true,
                'must_change_password' => $hasMustChange ? (isset($row['must_change_password']) && (int)$row['must_change_password'] === 1) : false,
                'group_id' => $groupId > 0 ? $groupId : null,
                'group_name' => $groupName,
                'created_at' => $hasCreatedAt && isset($row['created_at']) ? $row['created_at'] : null,
                'updated_at' => $hasUpdatedAt && isset($row['updated_at']) ? $row['updated_at'] : null,
            ];
        }

        return Response::json(['ok' => true, 'items' => $items, 'groups' => $groups]);
    }

    /**
     * @param array<string, string> $params
     */
    public function show(Request $request, array $params): Response
    {
        if (!AuthSession::isLoggedIn()) {
            return Response::json(['ok' => false, 'error' => 'unauthenticated'], 401);
        }
        if (!Authorization::can('admins.view')) {
            return Response::json(['ok' => false, 'error' => 'forbidden'], 403);
        }

        $adminId = isset($params['id']) ? (int)$params['id'] : 0;
        if ($adminId <= 0) {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $usersTable = $this->app->authUsersTable();
        if (!Schema::tableExists($pdo, $usersTable)) {
            return Response::json(['ok' => false, 'error' => 'not_found'], 404);
        }

        $columns = Schema::columns($pdo, $usersTable);
        $hasDisplayName = in_array('display_name', $columns, true);
        $hasIsActive = in_array('is_active', $columns, true);
        $hasMustChange = in_array('must_change_password', $columns, true);
        $hasCreatedAt = in_array('created_at', $columns, true);
        $hasUpdatedAt = in_array('updated_at', $columns, true);
        $hasIdentifier = in_array('identifier', $columns, true);
        $groupCol = $this->pickColumn($columns, ['group_id', 'group', 'groupid']);

        $select = ['id', 'username'];
        if ($hasIdentifier) {
            $select[] = 'identifier';
        }
        if ($hasDisplayName) {
            $select[] = 'display_name';
        }
        if ($hasIsActive) {
            $select[] = 'is_active';
        }
        if ($hasMustChange) {
            $select[] = 'must_change_password';
        }
        if ($hasCreatedAt) {
            $select[] = 'created_at';
        }
        if ($hasUpdatedAt) {
            $select[] = 'updated_at';
        }
        if ($groupCol !== null) {
            $select[] = $groupCol . ' AS group_id';
        }

        $sql = 'SELECT ' . implode(', ', $select) . ' FROM ' . $this->quoteIdent($usersTable) . ' WHERE id = :id LIMIT 1';
        
        try {
            $stmt = $pdo->prepare($sql);
            $stmt->execute([':id' => $adminId]);
            $row = $stmt->fetch();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'not_found'], 404);
        }

        if (!is_array($row)) {
            return Response::json(['ok' => false, 'error' => 'not_found'], 404);
        }

        $groupId = isset($row['group_id']) ? (int)$row['group_id'] : 0;
        $groupName = null;
        if ($groupId > 0) {
            $groupsTable = $this->app->authGroupsTable();
            if (Schema::tableExists($pdo, $groupsTable)) {
                try {
                    $groupStmt = $pdo->prepare('SELECT name FROM ' . $this->quoteIdent($groupsTable) . ' WHERE id = :id LIMIT 1');
                    $groupStmt->execute([':id' => $groupId]);
                    $groupRow = $groupStmt->fetch();
                    if (is_array($groupRow) && isset($groupRow['name'])) {
                        $groupName = (string)$groupRow['name'];
                    }
                } catch (\Throwable $e) {
                }
            }
        }

        $identifier = $hasIdentifier && isset($row['identifier']) && is_string($row['identifier']) ? trim($row['identifier']) : '';
        $pelegIdentifiers = null;
        $pelegLicense = null;
        $identifierLookup = $this->buildIdentifierLookup($pdo);
        if ($identifier !== '' && isset($identifierLookup[$identifier])) {
            $match = $identifierLookup[$identifier];
            $pelegLicense = $match['license'];
            $pelegIdentifiers = $match['identifiers'];
        }

        return Response::json([
            'ok' => true,
            'admin' => [
                'id' => (int)($row['id'] ?? 0),
                'username' => (string)($row['username'] ?? ''),
                'identifier' => $identifier !== '' ? $identifier : null,
                'peleg_license' => $pelegLicense,
                'peleg_identifiers' => $pelegIdentifiers,
                'display_name' => $hasDisplayName && isset($row['display_name']) && is_string($row['display_name']) ? $row['display_name'] : null,
                'is_active' => $hasIsActive ? (isset($row['is_active']) && (int)$row['is_active'] === 1) : true,
                'must_change_password' => $hasMustChange ? (isset($row['must_change_password']) && (int)$row['must_change_password'] === 1) : false,
                'group_id' => $groupId > 0 ? $groupId : null,
                'group_name' => $groupName,
                'created_at' => $hasCreatedAt && isset($row['created_at']) ? $row['created_at'] : null,
                'updated_at' => $hasUpdatedAt && isset($row['updated_at']) ? $row['updated_at'] : null,
            ],
        ]);
    }

    /**
     * @param array<string, string> $params
     */
    public function updateGroup(Request $request, array $params): Response
    {
        if (!AuthSession::isLoggedIn()) {
            return Response::json(['ok' => false, 'error' => 'unauthenticated'], 401);
        }
        if (!Authorization::can('admins.manage')) {
            return Response::json(['ok' => false, 'error' => 'forbidden'], 403);
        }

        $csrf = $request->header('x-csrf-token');
        if (!Csrf::isValid($csrf)) {
            return Response::json(['ok' => false, 'error' => 'csrf_invalid'], 419);
        }

        $adminId = isset($params['id']) ? (int)$params['id'] : 0;
        if ($adminId <= 0) {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        $data = $request->json();
        $groupId = is_array($data) && isset($data['group_id']) ? (int)$data['group_id'] : 0;
        if ($groupId <= 0) {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $usersTable = $this->app->authUsersTable();
        $groupsTable = $this->app->authGroupsTable();
        if (!Schema::tableExists($pdo, $usersTable)) {
            return Response::json(['ok' => false, 'error' => 'auth_users_table_missing'], 500);
        }
        if (!Schema::tableExists($pdo, $groupsTable)) {
            return Response::json(['ok' => false, 'error' => 'auth_groups_table_missing'], 500);
        }

        $existsStmt = $pdo->prepare('SELECT id FROM ' . $this->quoteIdent($usersTable) . ' WHERE id = :id LIMIT 1');
        $existsStmt->execute([':id' => $adminId]);
        if ($existsStmt->fetchColumn() === false) {
            return Response::json(['ok' => false, 'error' => 'not_found'], 404);
        }

        $groupStmt = $pdo->prepare('SELECT id FROM ' . $this->quoteIdent($groupsTable) . ' WHERE id = :id LIMIT 1');
        $groupStmt->execute([':id' => $groupId]);
        if ($groupStmt->fetchColumn() === false) {
            return Response::json(['ok' => false, 'error' => 'group_not_found'], 404);
        }

        $columns = Schema::columns($pdo, $usersTable);
        $groupCol = $this->pickColumn($columns, ['group_id', 'group', 'groupid']);
        if ($groupCol === null) {
            return Response::json(['ok' => false, 'error' => 'group_column_missing'], 500);
        }

        $target = (new UserRepository())->findById($pdo, $usersTable, $adminId);
        if ($target === null) {
            return Response::json(['ok' => false, 'error' => 'not_found'], 404);
        }
        $previousGroup = (int)($target['group_id'] ?? 0);
        if (!$this->mayManageGroup($pdo, $previousGroup) || !$this->mayManageGroup($pdo, $groupId)) {
            return Response::json(['ok' => false, 'error' => 'forbidden'], 403);
        }
        if ($previousGroup === $groupId) {
            return Response::json(['ok' => true]);
        }

        $hasUpdatedAt = in_array('updated_at', $columns, true);
        $setParts = [$this->quoteIdent($groupCol) . ' = :group_id'];
        $updateParams = [':group_id' => $groupId, ':id' => $adminId, ':previous_group' => $target['group_id']];
        if ($hasUpdatedAt) {
            $setParts[] = 'updated_at = :updated_at';
            $updateParams[':updated_at'] = gmdate('Y-m-d H:i:s');
        }

        $update = $pdo->prepare(
            'UPDATE ' . $this->quoteIdent($usersTable) . ' SET ' . implode(', ', $setParts)
            . ' WHERE id = :id AND ' . $this->quoteIdent($groupCol) . ' <=> :previous_group'
        );
        $update->execute($updateParams);
        if ($update->rowCount() !== 1) {
            return Response::json(['ok' => false, 'error' => 'admin_group_changed'], 409);
        }

        try {
            $this->audit->log(
                $pdo,
                $this->app->serverId(),
                AuthSession::adminId(),
                'admins.group_changed',
                null,
                null,
                $request->ip(),
                ['admin_id' => $adminId, 'group_id' => $groupId]
            );
        } catch (\Throwable $e) {
        }

        return Response::json(['ok' => true]);
    }

    /**
     * @param array<string, string> $params
     */
    public function delete(Request $request, array $params): Response
    {
        if (!AuthSession::isLoggedIn()) {
            return Response::json(['ok' => false, 'error' => 'unauthenticated'], 401);
        }
        if (!Authorization::can('admins.manage')) {
            return Response::json(['ok' => false, 'error' => 'forbidden'], 403);
        }

        $csrf = $request->header('x-csrf-token');
        if (!Csrf::isValid($csrf)) {
            return Response::json(['ok' => false, 'error' => 'csrf_invalid'], 419);
        }

        $adminId = isset($params['id']) ? (int)$params['id'] : 0;
        if ($adminId <= 0) {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }
        if ($adminId === AuthSession::adminId()) {
            return Response::json(['ok' => false, 'error' => 'cannot_remove_self'], 422);
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $usersTable = $this->app->authUsersTable();
        if (!Schema::tableExists($pdo, $usersTable)) {
            return Response::json(['ok' => false, 'error' => 'auth_users_table_missing'], 500);
        }

        $target = (new UserRepository())->findById($pdo, $usersTable, $adminId);
        if ($target === null) {
            return Response::json(['ok' => false, 'error' => 'not_found'], 404);
        }
        if (!$this->mayManageGroup($pdo, (int)($target['group_id'] ?? 0))) {
            return Response::json(['ok' => false, 'error' => 'forbidden'], 403);
        }

        $groupCol = $this->pickColumn(Schema::columns($pdo, $usersTable), ['group_id', 'group', 'groupid']);
        $where = 'id = :id';
        $deleteParams = [':id' => $adminId];
        if ($groupCol !== null) {
            $where .= ' AND ' . $this->quoteIdent($groupCol) . ' <=> :previous_group';
            $deleteParams[':previous_group'] = $target['group_id'];
        }
        $delete = $pdo->prepare('DELETE FROM ' . $this->quoteIdent($usersTable) . ' WHERE ' . $where);
        $delete->execute($deleteParams);
        if ($delete->rowCount() !== 1) {
            return Response::json(['ok' => false, 'error' => 'admin_group_changed'], 409);
        }

        try {
            $this->audit->log(
                $pdo,
                $this->app->serverId(),
                AuthSession::adminId(),
                'admins.removed',
                null,
                null,
                $request->ip(),
                ['admin_id' => $adminId]
            );
        } catch (\Throwable $e) {
        }

        return Response::json(['ok' => true]);
    }

    private function mayManageGroup(\PDO $pdo, int $groupId): bool
    {
        if (Authorization::can('*')) {
            return true;
        }
        if ($groupId <= 0) {
            return false;
        }

        $groupsTable = $this->app->authGroupsTable();
        if (Schema::hasColumn($pdo, $groupsTable, 'framework_group')) {
            $stmt = $pdo->prepare('SELECT framework_group FROM ' . $this->quoteIdent($groupsTable) . ' WHERE id = :id');
            $stmt->execute([':id' => $groupId]);
            $frameworkGroup = strtolower(trim((string)$stmt->fetchColumn()));
            if ($frameworkGroup !== '' && $frameworkGroup !== 'user') {
                return false;
            }
        }

        $grants = (new GroupRepository())->permissionsByGroupId($pdo, $groupsTable, $groupId);
        foreach ($grants as $grant => $allowed) {
            if ($allowed && !Authorization::can($grant)) {
                return false;
            }
        }
        return true;
    }

    /**
     * @param array<int, string> $candidates
     */
    private function pickColumn(array $columns, array $candidates): ?string
    {
        foreach ($candidates as $candidate) {
            if ($candidate === null) {
                continue;
            }
            $candidate = strtolower($candidate);
            if (in_array($candidate, $columns, true)) {
                return $candidate;
            }
        }
        return null;
    }

    /**
     * @return array{groups:array<int, array{id:int,name:string}>,names:array<int, string>}
     */
    private function loadGroups(\PDO $pdo, string $groupsTable): array
    {
        $groups = [];
        $names = [];
        if (!Schema::tableExists($pdo, $groupsTable)) {
            return ['groups' => $groups, 'names' => $names];
        }

        try {
            $groupStmt = $pdo->prepare('SELECT id, name FROM ' . $this->quoteIdent($groupsTable) . ' ORDER BY id ASC');
            $groupStmt->execute();
            $groupRows = $groupStmt->fetchAll();
            foreach ($groupRows as $groupRow) {
                if (!is_array($groupRow) || !isset($groupRow['id']) || !isset($groupRow['name'])) {
                    continue;
                }
                $id = (int)$groupRow['id'];
                $name = (string)$groupRow['name'];
                $groups[] = ['id' => $id, 'name' => $name];
                $names[$id] = $name;
            }
        } catch (\Throwable $e) {
        }

        return ['groups' => $groups, 'names' => $names];
    }

    /**
     * @return array<string, array{license:string, identifiers:array<string, string>}>
     */
    private function buildIdentifierLookup(\PDO $pdo): array
    {
        try {
            $cfg = $this->configs->get($pdo, $this->app->serverId());
        } catch (\Throwable $e) {
            return [];
        }

        $pelegCfg = isset($cfg['peleg']) && is_array($cfg['peleg']) ? $cfg['peleg'] : [];
        $identifiersByLicense = $this->playerData->listIdentifiers($pdo, $pelegCfg);
        if ($identifiersByLicense === []) {
            return [];
        }

        $lookup = [];
        foreach ($identifiersByLicense as $license => $identifiers) {
            if (!is_string($license) || !is_array($identifiers) || $license === '') {
                continue;
            }
            if (!isset($lookup[$license])) {
                $lookup[$license] = [
                    'license' => $license,
                    'identifiers' => $identifiers,
                ];
            }
            foreach ($identifiers as $identifier) {
                if (!is_string($identifier) || $identifier === '') {
                    continue;
                }
                if (!isset($lookup[$identifier])) {
                    $lookup[$identifier] = [
                        'license' => $license,
                        'identifiers' => $identifiers,
                    ];
                }
            }
        }

        return $lookup;
    }

    private function quoteIdent(string $ident): string
    {
        return '`' . str_replace('`', '``', $ident) . '`';
    }
}
