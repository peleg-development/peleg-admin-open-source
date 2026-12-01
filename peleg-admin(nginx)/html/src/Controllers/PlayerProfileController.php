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
use Peleg\Framework\PlayerDataRepository;
use Peleg\Framework\PlayersRepository;
use Peleg\Http\Request;
use Peleg\Http\Response;
use Peleg\Logs\AuditLogger;
use Peleg\Support\OnlinePlayerMatcher;

final class PlayerProfileController
{
    private App $app;
    private PlayersRepository $players;
    private InventoryRepository $inventory;
    private PlayerDataRepository $playerData;
    private DbConfigRepository $configs;
    private AuditLogger $audit;

    public function __construct(App $app)
    {
        $this->app = $app;
        $this->players = new PlayersRepository();
        $this->inventory = new InventoryRepository();
        $this->playerData = new PlayerDataRepository();
        $this->configs = new DbConfigRepository();
        $this->audit = new AuditLogger();
    }

    /**
     * @param array<string, string> $params
     */
    public function show(Request $request, array $params): Response
    {
        if (!AuthSession::isLoggedIn()) {
            return Response::json(['ok' => false, 'error' => 'unauthenticated'], 401);
        }
        if (!Authorization::can('players.view')) {
            return Response::json(['ok' => false, 'error' => 'forbidden'], 403);
        }

        $license = isset($params['license']) ? trim((string)$params['license']) : '';
        if ($license === '') {
            return Response::json(['ok' => false, 'error' => 'validation_error'], 422);
        }

        try {
            $pdo = $this->app->db();
        } catch (\Throwable $e) {
            return Response::json(['ok' => false, 'error' => 'db_not_configured'], 500);
        }

        $serverId = $this->app->serverId();
        $cfg = $this->configs->get($pdo, $serverId);

        $framework = $this->resolveFramework($cfg);
        $playersCfg = isset($cfg['players']) && is_array($cfg['players']) ? $cfg['players'] : [];
        $player = $this->players->findProfile($pdo, $framework, $license, $playersCfg);

        if ($player === null) {
            return Response::json(['ok' => false, 'error' => 'not_found'], 404);
        }

        $inventoryCfg = isset($cfg['inventory']) && is_array($cfg['inventory']) ? $cfg['inventory'] : [];
        $inventoryName = $this->resolveInventoryName($pdo, $serverId, $inventoryCfg);
        $inventory = $this->inventory->listForPlayer($pdo, $inventoryName, $player, $inventoryCfg);

        $pelegCfg = isset($cfg['peleg']) && is_array($cfg['peleg']) ? $cfg['peleg'] : [];
        $pelegLicense = (string)($player['license'] ?? $license);
        if ($framework === 'vrp') {
            $presence = $this->playerData->listPresence($pdo, $pelegCfg);
            $summary = $this->resolveVrpPresenceForPlayer($player, $presence);
            if ($summary !== null && isset($summary['license']) && is_string($summary['license']) && trim($summary['license']) !== '') {
                $pelegLicense = trim($summary['license']);
                $player['license'] = $pelegLicense;
            }
        }

        $mayViewWarnings = Authorization::can('warnings.view');
        $playerData = $this->playerData->listForLicense($pdo, $pelegLicense, $pelegCfg, $mayViewWarnings);
        $pelegSummary = $this->fetchPelegSummary($pdo, $pelegLicense);
        if (!$mayViewWarnings && $pelegSummary !== null) {
            unset($pelegSummary['warnings']);
        }

        $online = $this->fetchOnline($player, $pelegSummary);

        try {
            $this->audit->log(
                $pdo,
                $serverId,
                AuthSession::adminId(),
                'players.profile',
                (string)($player['license'] ?? $license),
                isset($player['display_name']) && is_string($player['display_name']) ? $player['display_name'] : null,
                $request->ip(),
                ['framework' => $framework, 'inventory' => $inventory['system']]
            );
        } catch (\Throwable $e) {
        }

        return Response::json([
            'ok' => true,
            'framework' => $framework,
            'player' => $player,
            'inventory' => $inventory,
            'peleg' => $playerData,
            'peleg_summary' => $pelegSummary,
            'online' => $online,
        ]);
    }

    /**
     * @param array<string, mixed> $cfg
     */
    private function resolveFramework(array $cfg): string
    {
        $framework = $this->app->frameworkName();
        if (isset($cfg['framework']) && is_array($cfg['framework']) && isset($cfg['framework']['name']) && is_string($cfg['framework']['name'])) {
            $framework = trim($cfg['framework']['name']);
        }
        return FrameworkResolver::normalize($framework);
    }

    /**
     * @param array<string, mixed> $inventoryCfg
     */
    private function resolveInventoryName(\PDO $pdo, int $serverId, array $inventoryCfg): string
    {
        $name = '';
        if (isset($inventoryCfg['name']) && is_string($inventoryCfg['name'])) {
            $name = trim($inventoryCfg['name']);
        }

        if ($name === '' && Schema::tableExists($pdo, 'peleg_panel_servers')) {
            try {
                $stmt = $pdo->prepare('SELECT detected_inventory FROM peleg_panel_servers WHERE id = :id LIMIT 1');
                $stmt->execute([':id' => $serverId]);
                $row = $stmt->fetch();
                if (is_array($row) && isset($row['detected_inventory']) && is_string($row['detected_inventory'])) {
                    $name = trim($row['detected_inventory']);
                }
            } catch (\Throwable $e) {
                $name = '';
            }
        }

        return InventoryRepository::normalizeName($name);
    }

    /**
     * @param array<string, mixed> $player
     * @param array<string, mixed>|null $pelegSummary
     */
    private function fetchOnline(array $player, ?array $pelegSummary): ?array
    {
        return OnlinePlayerMatcher::buildOnlineItem($player, $pelegSummary);
    }

    /**
     * @param array<string, mixed> $player
     * @param array<string, array<string, mixed>> $presence
     * @return array<string, mixed>|null
     */
    private function resolveVrpPresenceForPlayer(array $player, array $presence): ?array
    {
        $license = isset($player['license']) && is_string($player['license']) ? trim($player['license']) : '';
        if ($license !== '' && isset($presence[$license]) && is_array($presence[$license])) {
            $summary = $presence[$license];
            $summary['license'] = $license;
            return $summary;
        }

        $userId = '';
        foreach (['citizenid', 'identifier'] as $key) {
            if (isset($player[$key]) && is_string($player[$key]) && trim($player[$key]) !== '') {
                $userId = trim($player[$key]);
                break;
            }
        }
        if ($userId === '') {
            return null;
        }

        foreach ($presence as $presenceLicense => $summary) {
            if (!is_string($presenceLicense) || !is_array($summary)) {
                continue;
            }
            if (!isset($summary['vrp_user_id']) || !is_string($summary['vrp_user_id'])) {
                continue;
            }
            if (trim($summary['vrp_user_id']) !== $userId) {
                continue;
            }
            $summary['license'] = $presenceLicense;
            return $summary;
        }

        return null;
    }

    /**
     * @return array<string, mixed>|null
     */
    private function fetchPelegSummary(\PDO $pdo, string $license): ?array
    {
        if ($license === '' || !Schema::tableExists($pdo, 'peleg_player_data')) {
            return null;
        }

        try {
            $stmt = $pdo->prepare('SELECT data FROM peleg_player_data WHERE license = :license LIMIT 1');
            $stmt->execute([':license' => $license]);
            $row = $stmt->fetch();
        } catch (\Throwable $e) {
            return null;
        }

        if (!is_array($row) || !isset($row['data']) || !is_string($row['data'])) {
            return null;
        }

        $decoded = json_decode($row['data'], true);
        if (!is_array($decoded)) {
            return null;
        }

        return [
            'trust_score' => $decoded['trust_score'] ?? null,
            'warnings' => isset($decoded['warnings']) && is_array($decoded['warnings']) ? $decoded['warnings'] : [],
            'admin_jail_history' => isset($decoded['adminJailHistory']) && is_array($decoded['adminJailHistory']) ? $decoded['adminJailHistory'] : [],
            'kick_history' => isset($decoded['kick_history']) && is_array($decoded['kick_history']) ? $decoded['kick_history'] : [],
            'identifiers' => isset($decoded['identifiers']) && is_array($decoded['identifiers']) ? $decoded['identifiers'] : null,
            'last_seen' => isset($decoded['last_seen']) && is_string($decoded['last_seen']) ? $decoded['last_seen'] : null,
            'playtime' => isset($decoded['playtime']) && is_numeric($decoded['playtime']) ? (int)$decoded['playtime'] : null,
            'created_at' => isset($decoded['created_at']) && is_string($decoded['created_at']) ? $decoded['created_at'] : null,
            'name' => isset($decoded['name']) && is_string($decoded['name']) ? $decoded['name'] : null,
        ];
    }
}



