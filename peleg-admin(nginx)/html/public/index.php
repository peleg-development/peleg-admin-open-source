<?php
declare(strict_types=1);

use Peleg\App;
use Peleg\Auth\AuthSession;
use Peleg\Bootstrap;
use Peleg\Config\DbConfigRepository;
use Peleg\Controllers\AdminController;
use Peleg\Controllers\AuditLogsController;
use Peleg\Controllers\AuthController;
use Peleg\Controllers\BansController;
use Peleg\Controllers\OnlinePlayersController;
use Peleg\Controllers\PlayerAdminController;
use Peleg\Controllers\PlayerProfileController;
use Peleg\Controllers\PlayersController;
use Peleg\Controllers\SettingsController;
use Peleg\Controllers\StatsController;
use Peleg\Controllers\WarningsController;
use Peleg\Http\Request;
use Peleg\Http\Response;
use Peleg\Http\Router;
use Peleg\Security\Csrf;
use Peleg\Security\IpAllowlist;

$root = dirname(__DIR__);
require $root . '/src/Bootstrap.php';

// Use the web server's TLS state, never a client-supplied forwarding header.
if (!in_array(strtolower((string)($_SERVER['HTTPS'] ?? '')), ['on', '1'], true)) {
    Response::json(['ok' => false, 'error' => 'https_required'], 403)->send();
    return;
}

$basePath = (string)(getenv('PELEG_BASE_PATH') ?: '');
if (preg_match('~^(?:/[a-zA-Z0-9_-]+)*$~D', $basePath) !== 1) {
    Response::json(['ok' => false, 'error' => 'invalid_base_path'], 500)->send();
    return;
}

$bootstrap = new Bootstrap($root, $basePath);
$bootstrap->init();
$request = Request::fromGlobals($basePath);
$app = new App($root);
$security = $app->config()['security'] ?? [];
$allowedIps = $security['allowed_ips'] ?? [];
if (!is_array($allowedIps) || !IpAllowlist::isAllowed($request->ip(), $allowedIps)) {
    Response::json(['ok' => false, 'error' => 'forbidden'], 403)->send();
    return;
}

$path = $request->path();
$isApi = $path === '/api' || str_starts_with($path, '/api/');
if (!$isApi) {
    if ($request->method() !== 'GET' || preg_match('~^/(?:src|storage|bin|frontend|migrations)(?:/|$)~i', $path)) {
        Response::json(['ok' => false, 'error' => 'not_found'], 404)->send();
        return;
    }
    $bootstrap->serveSpa($request)->send();
    return;
}

if (strlen($request->body()) > Request::MAX_BODY_BYTES) {
    Response::json(['ok' => false, 'error' => 'request_too_large'], 413)->send();
    return;
}

$timeoutSeconds = $app->sessionTimeoutSeconds();
if ($path !== '/api/v1/ping' && !empty($app->config()['db']['database'])) {
    $panelConfig = (new DbConfigRepository())->get($app->db(), $app->serverId());
    $panelSecurity = $panelConfig['security'] ?? [];
    $panelAllowedIps = $panelSecurity['allowed_ips'] ?? [];
    if (!is_array($panelAllowedIps) || !IpAllowlist::isAllowed($request->ip(), $panelAllowedIps)) {
        Response::json(['ok' => false, 'error' => 'forbidden'], 403)->send();
        return;
    }
    $panelTimeout = $panelSecurity['session_timeout_minutes'] ?? null;
    if (is_int($panelTimeout) && $panelTimeout > 0) {
        $timeoutSeconds = min($timeoutSeconds, $panelTimeout * 60);
    }
}
AuthSession::enforceTimeout($timeoutSeconds);
if (AuthSession::isLoggedIn() && $path !== '/api/v1/auth/logout') {
    AuthSession::refresh($app);
}
if ((AuthSession::current()['must_change_password'] ?? false)
    && !in_array($path, ['/api/v1/auth/me', '/api/v1/auth/password', '/api/v1/auth/logout', '/api/v1/csrf'], true)) {
    Response::json(['ok' => false, 'error' => 'password_change_required'], 403)->send();
    return;
}

$router = new Router();
$prefix = '/api/v1';
$router->get($prefix . '/ping', static fn () => Response::json(['ok' => true]));
$router->get($prefix . '/csrf', static fn () => Response::json(['ok' => true, 'csrf' => Csrf::token()]));
$router->get($prefix . '/health', static function () use ($app): Response {
    if (!AuthSession::isLoggedIn()) {
        return Response::json(['ok' => false, 'error' => 'unauthenticated'], 401);
    }
    $app->db()->query('SELECT 1');
    return Response::json(['ok' => true, 'checks' => ['database' => true]]);
});

$auth = new AuthController($app);
$router->post($prefix . '/auth/login', [$auth, 'login']);
$router->post($prefix . '/auth/logout', [$auth, 'logout']);
$router->get($prefix . '/auth/me', [$auth, 'me']);
$router->post($prefix . '/auth/password', [$auth, 'changePassword']);
$router->post($prefix . '/auth/username', [$auth, 'changeUsername']);

$admins = new AdminController($app);
$router->get($prefix . '/admins', [$admins, 'list']);
$router->get($prefix . '/admins/{id}', [$admins, 'show']);
$router->put($prefix . '/admins/{id}/group', [$admins, 'updateGroup']);
$router->delete($prefix . '/admins/{id}', [$admins, 'delete']);
$router->get($prefix . '/logs', [new AuditLogsController($app), 'list']);
$router->get($prefix . '/stats', [new StatsController($app), 'list']);

$router->get($prefix . '/players', [new PlayersController($app), 'listAll']);
$router->get($prefix . '/players/online', [new OnlinePlayersController($app), 'listOnline']);
$playerPath = $prefix . '/players/{license}';
$router->get($playerPath, [new PlayerProfileController($app), 'show']);
$playerAdmin = new PlayerAdminController($app);
$router->put($playerPath . '/job', [$playerAdmin, 'updateJob']);
$router->put($playerPath . '/gang', [$playerAdmin, 'updateGang']);
$router->put($playerPath . '/money', [$playerAdmin, 'updateMoney']);
$router->post($playerPath . '/inventory', [$playerAdmin, 'updateInventory']);

$warnings = new WarningsController($app);
$router->get($playerPath . '/warnings', [$warnings, 'list']);
$router->post($playerPath . '/warnings', [$warnings, 'create']);
$router->delete($playerPath . '/warnings/{warning_id}', [$warnings, 'revoke']);
$bans = new BansController($app);
$router->get($playerPath . '/bans', [$bans, 'list']);
$router->post($playerPath . '/bans', [$bans, 'create']);
$router->delete($playerPath . '/bans/{ban_id}', [$bans, 'revoke']);

$settings = new SettingsController($app);
foreach (['server', 'framework', 'inventory', 'players', 'peleg', 'security', 'logging', 'theme'] as $section) {
    $suffix = ucfirst($section);
    $router->get($prefix . '/settings/' . $section, [$settings, 'get' . $suffix]);
    $router->put($prefix . '/settings/' . $section, [$settings, 'put' . $suffix]);
}

$router->dispatch($request)->send();
