<?php
declare(strict_types=1);

namespace Peleg\Controllers;

use Peleg\App;
use Peleg\Auth\AuthSession;
use Peleg\Auth\Authorization;
use Peleg\Config\DbConfigRepository;
use Peleg\Db\Schema;
use Peleg\Framework\FrameworkResolver;
use Peleg\Framework\InventoryRepository;
use Peleg\Http\Request;
use Peleg\Http\Response;
use Peleg\Security\Csrf;
use Peleg\Support\SqlIdentifier;

final class SettingsController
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
    public function getServer(Request $request, array $params): Response
    {
        if (!$this->requireAuth('settings.view')) {
            return $this->authErrorResponse();
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $serverId = $this->app->serverId();
        $cfg = $this->configs->get($pdo, $serverId);

        $serverRow = null;
        if (Schema::tableExists($pdo, 'peleg_panel_servers')) {
            try {
                $stmt = $pdo->prepare('SELECT id, name, last_heartbeat_at, detected_framework, detected_inventory, resource_version FROM peleg_panel_servers WHERE id = :id LIMIT 1');
                $stmt->execute([':id' => $serverId]);
                $serverRow = $stmt->fetch();
            } catch (\Throwable $e) {
                $serverRow = null;
            }
        }

        return Response::json([
            'ok' => true,
            'server' => is_array($serverRow) ? $serverRow : null,
            'config' => isset($cfg['server']) && is_array($cfg['server']) ? $cfg['server'] : [],
        ]);
    }

    /**
     * @param array<string, string> $params
     */
    public function putServer(Request $request, array $params): Response
    {
        if (!$this->requireAuth('settings.edit')) {
            return $this->authErrorResponse();
        }

        $csrf = $request->header('x-csrf-token');
        if (!Csrf::isValid($csrf)) {
            return Response::json(['ok' => false, 'error' => 'csrf_invalid'], 419);
        }

        $data = $request->json();
        $serverName = is_array($data) && isset($data['name']) && is_string($data['name']) ? trim($data['name']) : '';
        if ($serverName === '') {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $serverId = $this->app->serverId();
        $cfg = $this->configs->get($pdo, $serverId);

        $cfg['server'] = is_array($cfg['server'] ?? null) ? $cfg['server'] : [];
        $cfg['server']['name'] = $serverName;

        $this->configs->putSections($pdo, $serverId, ['server' => $cfg['server']]);

        if (Schema::tableExists($pdo, 'peleg_panel_servers')) {
            try {
                $stmt = $pdo->prepare('UPDATE peleg_panel_servers SET name = :name WHERE id = :id');
                $stmt->execute([':name' => $serverName, ':id' => $serverId]);
            } catch (\Throwable $e) {
            }
        }

        return Response::json(['ok' => true]);
    }

    /**
     * @param array<string, string> $params
     */
    public function getFramework(Request $request, array $params): Response
    {
        if (!$this->requireAuth('settings.view')) {
            return $this->authErrorResponse();
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $serverId = $this->app->serverId();
        $cfg = $this->configs->get($pdo, $serverId);

        return Response::json([
            'ok' => true,
            'config' => isset($cfg['framework']) && is_array($cfg['framework']) ? $cfg['framework'] : [],
        ]);
    }

    /**
     * @param array<string, string> $params
     */
    public function putFramework(Request $request, array $params): Response
    {
        if (!$this->requireAuth('settings.edit')) {
            return $this->authErrorResponse();
        }

        $csrf = $request->header('x-csrf-token');
        if (!Csrf::isValid($csrf)) {
            return Response::json(['ok' => false, 'error' => 'csrf_invalid'], 419);
        }

        $data = $request->json();
        $name = is_array($data) && isset($data['name']) && is_string($data['name']) ? trim($data['name']) : '';
        $name = FrameworkResolver::normalize($name);
        if (!in_array($name, ['esx', 'qb', 'qbox', 'vrp'], true)) {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $serverId = $this->app->serverId();
        $cfg = $this->configs->get($pdo, $serverId);
        $cfg['framework'] = is_array($cfg['framework'] ?? null) ? $cfg['framework'] : [];
        $cfg['framework']['name'] = $name;
        $this->configs->putSections($pdo, $serverId, ['framework' => $cfg['framework']]);

        return Response::json(['ok' => true]);
    }

    /**
     * @param array<string, string> $params
     */
    public function getInventory(Request $request, array $params): Response
    {
        if (!$this->requireAuth('settings.view')) {
            return $this->authErrorResponse();
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $serverId = $this->app->serverId();
        $cfg = $this->configs->get($pdo, $serverId);

        return Response::json([
            'ok' => true,
            'config' => isset($cfg['inventory']) && is_array($cfg['inventory']) ? $cfg['inventory'] : [],
        ]);
    }

    /**
     * @param array<string, string> $params
     */
    public function putInventory(Request $request, array $params): Response
    {
        if (!$this->requireAuth('settings.edit')) {
            return $this->authErrorResponse();
        }

        $csrf = $request->header('x-csrf-token');
        if (!Csrf::isValid($csrf)) {
            return Response::json(['ok' => false, 'error' => 'csrf_invalid'], 419);
        }

        $data = $request->json();
        $name = is_array($data) && isset($data['name']) && is_string($data['name']) ? trim($data['name']) : '';
        $name = InventoryRepository::normalizeName($name);
        if (!in_array($name, ['ox_inventory', 'qb-inventory', 'qs-inventory', 'vrp'], true)) {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        $fields = [
            'table', 'owner_column', 'items_column', 'data_column',
            'inventory_column', 'license_column', 'citizenid_column',
        ];
        $hasMapping = is_array($data) && array_intersect_key($data, array_flip($fields)) !== [];
        if ($hasMapping && !Authorization::can('*')) {
            return $this->authErrorResponse();
        }
        $mapping = $this->readMapping($data, $fields);
        if ($mapping === null) {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $sections = ['inventory' => ['name' => $name]];
        if ($hasMapping) {
            $sections['approved_inventory_mapping'] = $mapping;
        }
        $this->configs->putSections($pdo, $this->app->serverId(), $sections);

        return Response::json(['ok' => true]);
    }

    /**
     * @param array<string, string> $params
     */
    public function getPlayers(Request $request, array $params): Response
    {
        if (!$this->requireAuth('settings.view')) {
            return $this->authErrorResponse();
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $serverId = $this->app->serverId();
        $cfg = $this->configs->get($pdo, $serverId);

        return Response::json([
            'ok' => true,
            'config' => isset($cfg['players']) && is_array($cfg['players']) ? $cfg['players'] : [],
        ]);
    }

    /**
     * @param array<string, string> $params
     */
    public function putPlayers(Request $request, array $params): Response
    {
        if (!$this->requireAuth('*')) {
            return $this->authErrorResponse();
        }

        $csrf = $request->header('x-csrf-token');
        if (!Csrf::isValid($csrf)) {
            return Response::json(['ok' => false, 'error' => 'csrf_invalid'], 419);
        }

        $data = $request->json();

        $fields = [
            'table', 'identifier_column', 'license_column', 'citizenid_column',
            'name_column', 'firstname_column', 'lastname_column', 'charinfo_column',
            'job_column', 'job_grade_column', 'gang_column', 'gang_grade_column',
            'money_column', 'accounts_column', 'bank_column', 'black_money_column',
        ];
        $mapping = $this->readMapping($data, $fields);
        if ($mapping === null) {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $this->configs->putSections($pdo, $this->app->serverId(), ['approved_players_mapping' => $mapping]);

        return Response::json(['ok' => true]);
    }

    /**
     * @param array<string, string> $params
     */
    public function getPeleg(Request $request, array $params): Response
    {
        if (!$this->requireAuth('settings.view')) {
            return $this->authErrorResponse();
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $serverId = $this->app->serverId();
        $cfg = $this->configs->get($pdo, $serverId);

        return Response::json([
            'ok' => true,
            'config' => isset($cfg['peleg']) && is_array($cfg['peleg']) ? $cfg['peleg'] : [],
        ]);
    }

    /**
     * @param array<string, string> $params
     */
    public function putPeleg(Request $request, array $params): Response
    {
        if (!$this->requireAuth('*')) {
            return $this->authErrorResponse();
        }

        $csrf = $request->header('x-csrf-token');
        if (!Csrf::isValid($csrf)) {
            return Response::json(['ok' => false, 'error' => 'csrf_invalid'], 419);
        }

        $data = $request->json();

        $fields = [
            'table', 'license_column', 'key_column', 'value_column',
        ];
        $mapping = $this->readMapping($data, $fields);
        if ($mapping === null) {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $this->configs->putSections($pdo, $this->app->serverId(), ['approved_peleg_mapping' => $mapping]);

        return Response::json(['ok' => true]);
    }

    /**
     * @param array<string, string> $params
     */
    public function getSecurity(Request $request, array $params): Response
    {
        if (!$this->requireAuth('settings.view')) {
            return $this->authErrorResponse();
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $serverId = $this->app->serverId();
        $cfg = $this->configs->get($pdo, $serverId);

        return Response::json([
            'ok' => true,
            'config' => isset($cfg['security']) && is_array($cfg['security']) ? $cfg['security'] : [],
        ]);
    }

    /**
     * @param array<string, string> $params
     */
    public function putSecurity(Request $request, array $params): Response
    {
        if (!$this->requireAuth('settings.edit')) {
            return $this->authErrorResponse();
        }

        $csrf = $request->header('x-csrf-token');
        if (!Csrf::isValid($csrf)) {
            return Response::json(['ok' => false, 'error' => 'csrf_invalid'], 419);
        }

        $data = $request->json();
        $allowedIps = is_array($data) && isset($data['allowed_ips']) && is_array($data['allowed_ips']) ? $data['allowed_ips'] : [];
        $timeout = is_array($data) && isset($data['session_timeout_minutes']) ? (int)$data['session_timeout_minutes'] : 120;

        $cleanIps = [];
        foreach ($allowedIps as $ip) {
            if (is_string($ip)) {
                $ip = trim($ip);
                if ($ip !== '') {
                    $cleanIps[] = $ip;
                }
            }
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $serverId = $this->app->serverId();
        $cfg = $this->configs->get($pdo, $serverId);
        $cfg['security'] = is_array($cfg['security'] ?? null) ? $cfg['security'] : [];
        $cfg['security']['allowed_ips'] = $cleanIps;
        $cfg['security']['session_timeout_minutes'] = $timeout;
        $this->configs->putSections($pdo, $serverId, ['security' => $cfg['security']]);

        return Response::json(['ok' => true]);
    }

    /**
     * @param array<string, string> $params
     */
    public function getLogging(Request $request, array $params): Response
    {
        if (!$this->requireAuth('settings.view')) {
            return $this->authErrorResponse();
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $serverId = $this->app->serverId();
        $cfg = $this->configs->get($pdo, $serverId);
        $logging = isset($cfg['logging']) && is_array($cfg['logging']) ? $cfg['logging'] : [];

        return Response::json([
            'ok' => true,
            'config' => [
                'show_player_ips' => !array_key_exists('show_player_ips', $logging) || $logging['show_player_ips'] !== false,
            ],
        ]);
    }

    /**
     * @param array<string, string> $params
     */
    public function putLogging(Request $request, array $params): Response
    {
        if (!$this->requireAuth('settings.edit')) {
            return $this->authErrorResponse();
        }

        $csrf = $request->header('x-csrf-token');
        if (!Csrf::isValid($csrf)) {
            return Response::json(['ok' => false, 'error' => 'csrf_invalid'], 419);
        }

        $data = $request->json();
        $showPlayerIps = $this->coerceBool(is_array($data) ? ($data['show_player_ips'] ?? null) : null, true);

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $serverId = $this->app->serverId();
        $cfg = $this->configs->get($pdo, $serverId);
        $cfg['logging'] = is_array($cfg['logging'] ?? null) ? $cfg['logging'] : [];
        $cfg['logging']['show_player_ips'] = $showPlayerIps;
        $this->configs->putSections($pdo, $serverId, ['logging' => $cfg['logging']]);

        return Response::json(['ok' => true]);
    }

    /**
     * @param array<string, string> $params
     */
    public function getTheme(Request $request, array $params): Response
    {
        if (!$this->requireAuth('settings.view')) {
            return $this->authErrorResponse();
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $serverId = $this->app->serverId();
        $cfg = $this->configs->get($pdo, $serverId);

        $theme = isset($cfg['theme']) && is_string($cfg['theme']) ? $cfg['theme'] : 'secureserve';
        if (!in_array($theme, ['secureserve', 'default'], true)) {
            $theme = 'secureserve';
        }

        return Response::json([
            'ok' => true,
            'theme' => $theme,
        ]);
    }

    /**
     * @param array<string, string> $params
     */
    public function putTheme(Request $request, array $params): Response
    {
        if (!$this->requireAuth('settings.edit')) {
            return $this->authErrorResponse();
        }

        $csrf = $request->header('x-csrf-token');
        if (!Csrf::isValid($csrf)) {
            return Response::json(['ok' => false, 'error' => 'csrf_invalid'], 419);
        }

        $data = $request->json();
        $theme = is_array($data) && isset($data['theme']) && is_string($data['theme']) ? trim($data['theme']) : '';
        
        if (!in_array($theme, ['secureserve', 'default'], true)) {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $serverId = $this->app->serverId();
        $cfg = $this->configs->get($pdo, $serverId);
        $cfg['theme'] = $theme;
        $this->configs->putSections($pdo, $serverId, ['theme' => $cfg['theme']]);

        return Response::json(['ok' => true]);
    }

    /** @param list<string> $fields */
    private function readMapping(mixed $data, array $fields): ?array
    {
        if (!is_array($data)) {
            return null;
        }
        $mapping = [];
        foreach ($fields as $field) {
            $value = $data[$field] ?? null;
            if ($value === null || $value === '') {
                continue;
            }
            if (!is_string($value) || !SqlIdentifier::isValid(SqlIdentifier::normalize($value))) {
                return null;
            }
            $mapping[$field] = SqlIdentifier::normalize($value);
        }
        return $mapping;
    }

    private function coerceBool(mixed $value, bool $default): bool
    {
        if (is_bool($value)) {
            return $value;
        }
        if (is_int($value)) {
            return $value !== 0;
        }
        if (is_string($value)) {
            $normalized = strtolower(trim($value));
            if (in_array($normalized, ['1', 'true', 'yes', 'on'], true)) {
                return true;
            }
            if (in_array($normalized, ['0', 'false', 'no', 'off'], true)) {
                return false;
            }
        }
        return $default;
    }

    private function requireAuth(string $permission): bool
    {
        if (!AuthSession::isLoggedIn()) {
            return false;
        }
        return Authorization::can($permission);
    }

    private function authErrorResponse(): Response
    {
        if (!AuthSession::isLoggedIn()) {
            return Response::json(['ok' => false, 'error' => 'unauthenticated'], 401);
        }
        return Response::json(['ok' => false, 'error' => 'forbidden'], 403);
    }
}


