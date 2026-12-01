<?php
declare(strict_types=1);

namespace Peleg\Controllers;

use Peleg\App;
use Peleg\Auth\AuthSession;
use Peleg\Auth\Authorization;
use Peleg\Config\DbConfigRepository;
use Peleg\Db\Schema;
use Peleg\Http\Request;
use Peleg\Http\Response;

final class AuditLogsController
{
    private App $app;
    private DbConfigRepository $configs;

    public function __construct(App $app)
    {
        $this->app = $app;
        $this->configs = new DbConfigRepository();
    }

    /**
     * @param array<string, string> $params
     */
    public function list(Request $request, array $params): Response
    {
        if (!AuthSession::isLoggedIn()) {
            return Response::json(['ok' => false, 'error' => 'unauthenticated'], 401);
        }
        if (!Authorization::can('logs.view')) {
            return Response::json(['ok' => false, 'error' => 'forbidden'], 403);
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $serverId = $this->app->serverId();
        $cfg = $this->configs->get($pdo, $serverId);
        $showPlayerIps = $this->showPlayerIps($cfg);

        if (!Schema::tableExists($pdo, 'peleg_admin_logs')) {
            return Response::json(['ok' => true, 'show_player_ips' => $showPlayerIps, 'items' => []]);
        }

        $columns = Schema::columns($pdo, 'peleg_admin_logs');
        $hasServerId = in_array('server_id', $columns, true);
        $hasId = in_array('id', $columns, true);
        $hasAdminId = in_array('admin_id', $columns, true);
        $hasAdminIdentifier = in_array('admin_identifier', $columns, true);
        $hasAdminName = in_array('admin_name', $columns, true);
        $hasAction = in_array('action', $columns, true);
        $hasTargetLicense = in_array('target_license', $columns, true);
        $hasTargetName = in_array('target_name', $columns, true);
        $hasTarget = in_array('target', $columns, true);
        $hasTargetIdentifiers = in_array('target_identifiers', $columns, true);
        $hasAdminIdentifiers = in_array('admin_identifiers', $columns, true);
        $hasDetails = in_array('details', $columns, true);
        $hasIp = in_array('ip', $columns, true);
        $hasMetadataJson = in_array('metadata_json', $columns, true);
        $hasMetadata = in_array('metadata', $columns, true);
        $hasCreatedAt = in_array('created_at', $columns, true);
        $hasCreated = in_array('created', $columns, true);

        $query = $request->query();
        $limit = isset($query['limit']) ? (int)$query['limit'] : 200;
        $offset = isset($query['offset']) ? (int)$query['offset'] : 0;
        if ($limit < 1) {
            $limit = 200;
        }
        if ($limit > 500) {
            $limit = 500;
        }
        if ($offset < 0) {
            $offset = 0;
        }

        $action = isset($query['action']) && is_string($query['action']) ? trim($query['action']) : '';
        $targetLicense = isset($query['license']) && is_string($query['license']) ? trim($query['license']) : '';
        $adminId = isset($query['admin_id']) ? (int)$query['admin_id'] : 0;

        $conditions = [];
        $params = [];
        if ($hasServerId) {
            $conditions[] = 'server_id = :sid';
            $params[':sid'] = $serverId;
        }

        if ($hasAction && $action !== '') {
            $conditions[] = 'action = :action';
            $params[':action'] = $action;
        }
        if ($targetLicense !== '') {
            if ($hasTargetLicense) {
                $conditions[] = 'target_license = :license';
                $params[':license'] = $targetLicense;
            } elseif ($hasTarget) {
                $conditions[] = 'target = :license';
                $params[':license'] = $targetLicense;
            } elseif ($hasTargetIdentifiers) {
                $conditions[] = 'target_identifiers LIKE :license';
                $params[':license'] = '%' . $targetLicense . '%';
            }
        }
        if ($hasAdminId && $adminId > 0) {
            $conditions[] = 'admin_id = :admin_id';
            $params[':admin_id'] = $adminId;
        }

        $select = array_values(array_filter([
            $hasId ? 'id' : null,
            $hasAdminId ? 'admin_id' : null,
            $hasAdminIdentifier ? 'admin_identifier' : null,
            $hasAdminName ? 'admin_name' : null,
            $hasAction ? 'action' : null,
            $hasTargetLicense ? 'target_license' : null,
            $hasTargetName ? 'target_name' : null,
            $hasTarget ? 'target' : null,
            $hasTargetIdentifiers ? 'target_identifiers' : null,
            $hasAdminIdentifiers ? 'admin_identifiers' : null,
            $hasDetails ? 'details' : null,
            $hasIp ? 'ip' : null,
            $hasMetadataJson ? 'metadata_json' : null,
            $hasMetadata ? 'metadata' : null,
            $hasCreatedAt ? 'created_at' : null,
            $hasCreated ? 'created' : null,
        ], static fn (?string $value): bool => $value !== null));

        if (count($select) === 0) {
            return Response::json(['ok' => true, 'show_player_ips' => $showPlayerIps, 'items' => []]);
        }

        $sql = 'SELECT ' . implode(', ', $select) . ' FROM peleg_admin_logs';
        if (count($conditions) > 0) {
            $sql .= ' WHERE ' . implode(' AND ', $conditions);
        }
        if ($hasCreatedAt) {
            $sql .= ' ORDER BY created_at DESC';
        } elseif ($hasCreated) {
            $sql .= ' ORDER BY created DESC';
        } elseif ($hasId) {
            $sql .= ' ORDER BY id DESC';
        }
        $sql .= ' LIMIT ' . $limit . ' OFFSET ' . $offset;

        try {
            $stmt = $pdo->prepare($sql);
            $stmt->execute($params);
            $rows = $stmt->fetchAll();
        } catch (\Throwable $e) {
            return Response::json(['ok' => true, 'show_player_ips' => $showPlayerIps, 'items' => []]);
        }

        $items = [];
        foreach ($rows as $row) {
            if (!is_array($row)) {
                continue;
            }
            $metadata = [];
            if ($hasMetadataJson && isset($row['metadata_json']) && is_string($row['metadata_json'])) {
                $decoded = json_decode($row['metadata_json'], true);
                if (is_array($decoded)) {
                    $metadata = $decoded;
                }
            } elseif ($hasMetadata && isset($row['metadata']) && is_array($row['metadata'])) {
                $metadata = $row['metadata'];
            } elseif ($hasMetadata && isset($row['metadata']) && is_string($row['metadata'])) {
                $decoded = json_decode($row['metadata'], true);
                if (is_array($decoded)) {
                    $metadata = $decoded;
                }
            }

            $targetLicenseValue = $hasTargetLicense ? ($row['target_license'] ?? null) : null;
            $targetNameValue = $hasTargetName ? ($row['target_name'] ?? null) : null;
            if ($targetNameValue === null && $hasTarget && isset($row['target']) && is_string($row['target'])) {
                $targetNameValue = $row['target'];
            }

            $ipValue = $hasIp ? ($row['ip'] ?? null) : null;
            $targetIdentifiers = null;
            if ($hasTargetIdentifiers && isset($row['target_identifiers'])) {
                $targetIdentifiers = $row['target_identifiers'];
                if (is_string($targetIdentifiers)) {
                    $decoded = json_decode($targetIdentifiers, true);
                    if ($decoded !== null) {
                        $targetIdentifiers = $decoded;
                    }
                }
            }

            if ($targetLicenseValue === null && is_array($targetIdentifiers)) {
                $targetLicenseValue = $this->extractIdentifierValue($targetIdentifiers, 'license');
            }
            if ($showPlayerIps && $ipValue === null && is_array($targetIdentifiers)) {
                $ipValue = $this->extractIdentifierValue($targetIdentifiers, 'ip');
            }
            if (!$showPlayerIps) {
                $ipValue = null;
            }

            $createdAtValue = $hasCreatedAt ? ($row['created_at'] ?? null) : null;
            if ($createdAtValue === null && $hasCreated && isset($row['created']) && is_numeric($row['created'])) {
                $createdAtValue = gmdate('Y-m-d H:i:s', (int)$row['created']);
            }

            $items[] = [
                'id' => $hasId ? ($row['id'] ?? null) : null,
                'admin_id' => $hasAdminId ? ($row['admin_id'] ?? null) : null,
                'admin_name' => $hasAdminName ? ($row['admin_name'] ?? null) : null,
                'admin_identifier' => $hasAdminIdentifier ? ($row['admin_identifier'] ?? null) : null,
                'action' => $hasAction ? ($row['action'] ?? null) : null,
                'target_license' => $targetLicenseValue,
                'target_name' => $targetNameValue,
                'ip' => $ipValue,
                'metadata' => $metadata,
                'details' => $hasDetails ? ($row['details'] ?? null) : null,
                'created_at' => $createdAtValue,
            ];
        }

        return Response::json([
            'ok' => true,
            'show_player_ips' => $showPlayerIps,
            'items' => $items,
        ]);
    }

    /**
     * @param array<int, mixed>|array<string, mixed> $identifiers
     */
    private function extractIdentifierValue(array $identifiers, string $key): ?string
    {
        if (isset($identifiers[$key]) && is_string($identifiers[$key])) {
            return $identifiers[$key];
        }

        foreach ($identifiers as $value) {
            if (!is_string($value)) {
                continue;
            }
            if (str_starts_with($value, $key . ':')) {
                $out = trim($value);
                if ($out !== '') {
                    return $out;
                }
            }
        }

        return null;
    }

    /**
     * @param array<string, mixed> $cfg
     */
    private function showPlayerIps(array $cfg): bool
    {
        $logging = isset($cfg['logging']) && is_array($cfg['logging']) ? $cfg['logging'] : [];
        return !array_key_exists('show_player_ips', $logging) || $logging['show_player_ips'] !== false;
    }
}



