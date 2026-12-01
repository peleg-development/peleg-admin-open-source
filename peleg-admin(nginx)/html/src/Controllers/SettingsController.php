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

        $this->configs->put($pdo, $serverId, $cfg);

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
        $this->configs->put($pdo, $serverId, $cfg);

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

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $serverId = $this->app->serverId();
        $cfg = $this->configs->get($pdo, $serverId);
        $cfg['inventory'] = is_array($cfg['inventory'] ?? null) ? $cfg['inventory'] : [];
        $cfg['inventory']['name'] = $name;
        $this->applyIdentifier($cfg['inventory'], 'table', $this->cleanIdentifierValue(is_array($data) ? ($data['table'] ?? null) : null));
        $this->applyIdentifier($cfg['inventory'], 'owner_column', $this->cleanIdentifierValue(is_array($data) ? ($data['owner_column'] ?? null) : null));
        $this->applyIdentifier($cfg['inventory'], 'items_column', $this->cleanIdentifierValue(is_array($data) ? ($data['items_column'] ?? null) : null));
        $this->applyIdentifier($cfg['inventory'], 'data_column', $this->cleanIdentifierValue(is_array($data) ? ($data['data_column'] ?? null) : null));
        $this->applyIdentifier($cfg['inventory'], 'inventory_column', $this->cleanIdentifierValue(is_array($data) ? ($data['inventory_column'] ?? null) : null));
        $this->applyIdentifier($cfg['inventory'], 'license_column', $this->cleanIdentifierValue(is_array($data) ? ($data['license_column'] ?? null) : null));
        $this->applyIdentifier($cfg['inventory'], 'citizenid_column', $this->cleanIdentifierValue(is_array($data) ? ($data['citizenid_column'] ?? null) : null));
        $this->configs->put($pdo, $serverId, $cfg);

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
        if (!$this->requireAuth('settings.edit')) {
            return $this->authErrorResponse();
        }

        $csrf = $request->header('x-csrf-token');
        if (!Csrf::isValid($csrf)) {
            return Response::json(['ok' => false, 'error' => 'csrf_invalid'], 419);
        }

        $data = $request->json();

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $serverId = $this->app->serverId();
        $cfg = $this->configs->get($pdo, $serverId);
        $cfg['players'] = is_array($cfg['players'] ?? null) ? $cfg['players'] : [];

        $this->applyIdentifier($cfg['players'], 'table', $this->cleanIdentifierValue(is_array($data) ? ($data['table'] ?? null) : null));
        $this->applyIdentifier($cfg['players'], 'identifier_column', $this->cleanIdentifierValue(is_array($data) ? ($data['identifier_column'] ?? null) : null));
        $this->applyIdentifier($cfg['players'], 'license_column', $this->cleanIdentifierValue(is_array($data) ? ($data['license_column'] ?? null) : null));
        $this->applyIdentifier($cfg['players'], 'citizenid_column', $this->cleanIdentifierValue(is_array($data) ? ($data['citizenid_column'] ?? null) : null));
        $this->applyIdentifier($cfg['players'], 'name_column', $this->cleanIdentifierValue(is_array($data) ? ($data['name_column'] ?? null) : null));
        $this->applyIdentifier($cfg['players'], 'firstname_column', $this->cleanIdentifierValue(is_array($data) ? ($data['firstname_column'] ?? null) : null));
        $this->applyIdentifier($cfg['players'], 'lastname_column', $this->cleanIdentifierValue(is_array($data) ? ($data['lastname_column'] ?? null) : null));
        $this->applyIdentifier($cfg['players'], 'charinfo_column', $this->cleanIdentifierValue(is_array($data) ? ($data['charinfo_column'] ?? null) : null));
        $this->applyIdentifier($cfg['players'], 'job_column', $this->cleanIdentifierValue(is_array($data) ? ($data['job_column'] ?? null) : null));
        $this->applyIdentifier($cfg['players'], 'job_grade_column', $this->cleanIdentifierValue(is_array($data) ? ($data['job_grade_column'] ?? null) : null));
        $this->applyIdentifier($cfg['players'], 'gang_column', $this->cleanIdentifierValue(is_array($data) ? ($data['gang_column'] ?? null) : null));
        $this->applyIdentifier($cfg['players'], 'gang_grade_column', $this->cleanIdentifierValue(is_array($data) ? ($data['gang_grade_column'] ?? null) : null));
        $this->applyIdentifier($cfg['players'], 'money_column', $this->cleanIdentifierValue(is_array($data) ? ($data['money_column'] ?? null) : null));
        $this->applyIdentifier($cfg['players'], 'accounts_column', $this->cleanIdentifierValue(is_array($data) ? ($data['accounts_column'] ?? null) : null));
        $this->applyIdentifier($cfg['players'], 'bank_column', $this->cleanIdentifierValue(is_array($data) ? ($data['bank_column'] ?? null) : null));
        $this->applyIdentifier($cfg['players'], 'black_money_column', $this->cleanIdentifierValue(is_array($data) ? ($data['black_money_column'] ?? null) : null));

        $this->configs->put($pdo, $serverId, $cfg);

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
        if (!$this->requireAuth('settings.edit')) {
            return $this->authErrorResponse();
        }

        $csrf = $request->header('x-csrf-token');
        if (!Csrf::isValid($csrf)) {
            return Response::json(['ok' => false, 'error' => 'csrf_invalid'], 419);
        }

        $data = $request->json();

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $serverId = $this->app->serverId();
        $cfg = $this->configs->get($pdo, $serverId);
        $cfg['peleg'] = is_array($cfg['peleg'] ?? null) ? $cfg['peleg'] : [];

        $this->applyIdentifier($cfg['peleg'], 'table', $this->cleanIdentifierValue(is_array($data) ? ($data['table'] ?? null) : null));
        $this->applyIdentifier($cfg['peleg'], 'license_column', $this->cleanIdentifierValue(is_array($data) ? ($data['license_column'] ?? null) : null));
        $this->applyIdentifier($cfg['peleg'], 'key_column', $this->cleanIdentifierValue(is_array($data) ? ($data['key_column'] ?? null) : null));
        $this->applyIdentifier($cfg['peleg'], 'value_column', $this->cleanIdentifierValue(is_array($data) ? ($data['value_column'] ?? null) : null));

        $this->configs->put($pdo, $serverId, $cfg);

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
        $this->configs->put($pdo, $serverId, $cfg);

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
        $this->configs->put($pdo, $serverId, $cfg);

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
        $this->configs->put($pdo, $serverId, $cfg);

        return Response::json(['ok' => true]);
    }

    private function cleanIdentifierValue(mixed $value): ?string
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
     * @param array<string, mixed> $target
     */
    private function applyIdentifier(array &$target, string $key, ?string $value): void
    {
        if ($value === null) {
            unset($target[$key]);
            return;
        }
        $target[$key] = $value;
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


